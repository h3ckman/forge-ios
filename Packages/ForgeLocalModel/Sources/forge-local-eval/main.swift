// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import ForgeLocalModel
import Foundation

// Runs a feature's eval set on a GGUF model file with llama.cpp (Metal) on this Mac, the
// same runtime and grammar the app uses, and writes the report with the model's speed and
// memory: how Forge's on-device model is picked and checked (forge D-51).
//
//   swift run -c release forge-local-eval --model-file <path.gguf> --name "Qwen3.5 2B" \
//       [--assistant-prefix '<think>\n\n</think>\n\n'] [--system-suffix /no_think] \
//       [--context 4096] [--feature create.fill-template] [--out <dir>]
//   swift run -c release forge-local-eval --forge-model <path.gguf>   (the shipped model's settings)

let usage = """
usage: forge-local-eval (--model-file <gguf> --name <name> | --forge-model <gguf>) [--assistant-prefix <text>] [--system-suffix <text>] [--context <tokens>] [--feature <id>] [--out <dir>]
"""

var options: [String: String] = [:]
var arguments = CommandLine.arguments.dropFirst()
while let flag = arguments.popFirst() {
    guard flag.hasPrefix("--"), let value = arguments.popFirst() else { print(usage); exit(2) }
    options[String(flag.dropFirst(2))] = value.replacingOccurrences(of: "\\n", with: "\n")
}

let file: URL
var model: LocalModel
if let path = options["forge-model"] {
    file = URL(fileURLWithPath: path)
    model = LocalModel.forge
} else if let path = options["model-file"], let name = options["name"] {
    file = URL(fileURLWithPath: path)
    model = LocalModel(id: "eval", name: name, author: "", licence: "", source: file, fileName: file.lastPathComponent,
                       byteCount: 0, sha256: "", download: file, assetPackID: "", contextTokens: 4096, footprintBytes: 0,
                       prompt: .init(assistantPrefix: options["assistant-prefix"] ?? "", systemSuffix: options["system-suffix"] ?? ""))
} else {
    print(usage)
    exit(2)
}
if let context = options["context"].flatMap(Int.init) { model.contextTokens = context }

let featureID = options["feature"] ?? FillTemplateFeature.id
let feature: any EvalFeature
do {
    switch featureID {
    case FillTemplateFeature.id: feature = try FillTemplateFeature.bundled()
    case CSGProgramFeature.id: feature = try CSGProgramFeature.bundled()
    default: print("No eval set for \(featureID)."); exit(2)
    }
} catch {
    print("Error: \(error)")
    exit(1)
}

/// Records the runtime's timings after every reply.
final class StatsLog: @unchecked Sendable {
    private let lock = NSLock()
    private var runs: [LocalRunStats] = []
    private var peak: Int64 = 0
    func add(_ stats: LocalRunStats) { lock.withLock { runs.append(stats); peak = max(peak, MemoryBudget.footprint()) } }
    var all: [LocalRunStats] { lock.withLock { runs } }
    var peakFootprint: Int64 { lock.withLock { peak } }
}

/// The runtime with its timings recorded.
struct Timed: ConstrainedTextModel {
    let runtime: LlamaRuntime
    let log: StatsLog
    func complete(_ messages: [ChatMessage], grammar: GBNF, maxTokens: Int, onText: @Sendable (String) -> Void) async throws -> String {
        let text = try await runtime.complete(messages, grammar: grammar, maxTokens: maxTokens, onText: onText)
        log.add(await runtime.lastRun)
        return text
    }
}

let log = StatsLog()
let before = MemoryBudget.footprint()
let residentBefore = MemoryBudget.peakResident()
let loadStart = Date()
let runtime: LlamaRuntime
do {
    runtime = try LlamaRuntime(model: model, file: file)
} catch {
    print("Error loading \(file.path): \(error)")
    exit(1)
}
let loadSeconds = Date().timeIntervalSince(loadStart)
let afterLoad = MemoryBudget.footprint()
let timed = Timed(runtime: runtime, log: log)
let host = LocalModelHost(model: model, budget: MemoryBudget(available: { nil }), locate: { file }, load: { _, _ in timed })
let provider = LlamaProvider(host: host)

do {
    let evals = try ForgeAIContent.evalSet(featureID)
    print("Running \(evals.cases.count) cases of \(featureID) on \(model.name)…")
    let report = await EvalRunner.run(evals, feature: feature, provider: provider)
    let runs = log.all
    let prompt = runs.reduce(0) { $0 + $1.promptTokens - $1.reusedTokens }, promptSeconds = runs.reduce(0) { $0 + $1.promptSeconds }
    let generated = runs.reduce(0) { $0 + $1.generatedTokens }, generateSeconds = runs.reduce(0) { $0 + $1.generateSeconds }
    let mb = { (bytes: Int64) in String(format: "%.0f MB", Double(bytes) / 1_048_576) }
    let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
    let measurements = [
        "- Model file: `\(file.lastPathComponent)` (\(mb(size)))",
        "- Runtime: llama.cpp, Metal, context \(model.contextTokens), greedy, grammar-constrained",
        "- Load: \(String(format: "%.1f", loadSeconds)) s; footprint \(mb(afterLoad - before)) after load, peak \(mb(max(log.peakFootprint, afterLoad) - before)) above the process baseline; peak resident \(mb(MemoryBudget.peakResident() - residentBefore)) (mapped weights included)",
        "- Prompt: \(prompt) tokens decoded at \(String(format: "%.0f", promptSeconds > 0 ? Double(prompt) / promptSeconds : 0)) tok/s (\(runs.reduce(0) { $0 + $1.reusedTokens }) reused from the context)",
        "- Generation: \(generated) tokens at \(String(format: "%.1f", generateSeconds > 0 ? Double(generated) / generateSeconds : 0)) tok/s over \(runs.count) replies",
    ]
    let out = URL(fileURLWithPath: options["out"] ?? FileManager.default.currentDirectoryPath, isDirectory: true)
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    let day = ISO8601DateFormatter.string(from: report.date, timeZone: .gmt, formatOptions: [.withFullDate])
    let slug = model.name.lowercased().replacingOccurrences(of: " ", with: "-")
    let base = "\(featureID)-\(slug)-\(day)"
    var markdown = report.markdown()
    if let range = markdown.range(of: "\n\n| Case") {
        markdown.insert(contentsOf: "\n" + measurements.joined(separator: "\n"), at: range.lowerBound)
    }
    try Data(markdown.utf8).write(to: out.appendingPathComponent(base + ".md"))
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    try encoder.encode(report).write(to: out.appendingPathComponent(base + ".json"))
    if let unavailable = report.unavailable {
        print("Not run: \(unavailable)")
        exit(1)
    }
    print("Passed \(report.passedCount) of \(report.cases.count).")
    measurements.forEach { print($0) }
    print("Report: \(out.appendingPathComponent(base + ".md").path)")
    // Skip C++ static destructors: ggml's Metal device asserts if torn down with a model still open.
    fflush(stdout)
    _exit(0)
} catch {
    print("Error: \(error)")
    exit(1)
}
