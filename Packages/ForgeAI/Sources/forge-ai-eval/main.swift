// SPDX-License-Identifier: MPL-2.0
import ForgeAI
import ForgeAIApple
import Foundation

// Runs a feature's eval set against a provider and writes a report, like the slicer
// conformance kit:
//
//   ANTHROPIC_API_KEY=… swift run forge-ai-eval --provider claude --out ../../docs/reports/ai
//   swift run forge-ai-eval --provider on-device            (a Mac with Apple Intelligence)
//
// The Claude key comes from the environment for this run only: it's never written anywhere.
// Each Claude run makes one or more paid requests per case, on the key owner's account.

let usage = """
usage: forge-ai-eval --provider claude|on-device [--model <id>] [--feature create.fill-template] [--out <dir>]
"""

var options: [String: String] = [:]
var arguments = CommandLine.arguments.dropFirst()
while let flag = arguments.popFirst() {
    guard flag.hasPrefix("--"), let value = arguments.popFirst() else { print(usage); exit(2) }
    options[String(flag.dropFirst(2))] = value
}

let featureID = options["feature"] ?? FillTemplateFeature.id
guard featureID == FillTemplateFeature.id else {
    print("Only \(FillTemplateFeature.id) has an eval set so far.")
    exit(2)
}

let provider: any AIProvider
switch options["provider"] {
case "claude":
    guard let key = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !key.isEmpty else {
        print("Set ANTHROPIC_API_KEY for this run.")
        exit(2)
    }
    provider = AnthropicProvider(model: options["model"] ?? AnthropicProvider.defaultModel,
                                 keys: MemoryKeyStore([AnthropicProvider.providerID: key]))
case "on-device":
    guard #available(macOS 27.0, *) else {
        print("The on-device provider needs macOS 27 or later.")
        exit(2)
    }
    provider = OnDeviceProvider()
default:
    print(usage)
    exit(2)
}

do {
    let feature = try FillTemplateFeature.bundled()
    let evals = try ForgeAIContent.evalSet(featureID)
    print("Running \(evals.cases.count) cases of \(featureID) on \(provider.label.name)…")
    let report = await EvalRunner.run(evals, feature: feature, provider: provider)
    let out = URL(fileURLWithPath: options["out"] ?? FileManager.default.currentDirectoryPath, isDirectory: true)
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    let day = ISO8601DateFormatter.string(from: report.date, timeZone: .gmt, formatOptions: [.withFullDate])
    let base = "\(featureID)-\(provider.label.model ?? provider.label.id)-\(day)"
    try Data(report.markdown().utf8).write(to: out.appendingPathComponent(base + ".md"))
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    try encoder.encode(report).write(to: out.appendingPathComponent(base + ".json"))
    if let unavailable = report.unavailable {
        print("Not run: \(unavailable)")
        exit(1)
    }
    print("Passed \(report.passedCount) of \(report.cases.count). Report: \(out.appendingPathComponent(base + ".md").path)")
} catch {
    print("Error: \(error)")
    exit(1)
}
