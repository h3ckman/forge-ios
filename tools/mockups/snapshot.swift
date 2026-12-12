// SPDX-License-Identifier: AGPL-3.0-only
// Renders mockup frames with WebKit, as Safari would, for tools/mockups/render.py.
//
//   swift tools/mockups/snapshot.swift <scale> <width> <height> <frame.html> <out.png> [...]
//
// Takes groups of four arguments after the scale. Each frame loads from disk with read access
// to its round folder (two levels up), so `../assets/` images load; nothing reaches the network.
import AppKit
import WebKit

final class Snapshotter: NSObject, WKNavigationDelegate {
    private var jobs: [(width: CGFloat, height: CGFloat, page: URL, out: URL)]
    private let scale: CGFloat
    private var view: WKWebView?
    private var failed = false

    init(scale: CGFloat, jobs: [(CGFloat, CGFloat, URL, URL)]) {
        self.scale = scale
        self.jobs = jobs.map { (width: $0.0, height: $0.1, page: $0.2, out: $0.3) }
    }

    func next() {
        guard let job = jobs.first else { exit(failed ? 1 : 0) }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: NSRect(x: 0, y: 0, width: job.width, height: job.height), configuration: config)
        view.navigationDelegate = self
        self.view = view
        let root = job.page.deletingLastPathComponent().deletingLastPathComponent()
        view.loadFileURL(job.page, allowingReadAccessTo: root)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // Give images and layout a moment after the load event.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.capture() }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }

    private func fail(_ error: Error) {
        FileHandle.standardError.write("snapshot: \(jobs.first!.page.path): \(error.localizedDescription)\n".data(using: .utf8)!)
        failed = true
        jobs.removeFirst()
        next()
    }

    private func capture() {
        let job = jobs.removeFirst()
        let config = WKSnapshotConfiguration()
        // The snapshot comes back at the screen's backing scale; ask for points that give `scale`.
        let backing = NSScreen.main?.backingScaleFactor ?? 2
        config.snapshotWidth = NSNumber(value: Double(job.width * scale / backing))
        view?.takeSnapshot(with: config) { image, error in
            if let image, let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: job.out)
            } else {
                FileHandle.standardError.write("snapshot: \(job.page.path): \(error?.localizedDescription ?? "no image")\n".data(using: .utf8)!)
                self.failed = true
            }
            self.next()
        }
    }
}

let args = Array(CommandLine.arguments.dropFirst())
guard let scale = args.first.flatMap(Double.init), (args.count - 1) % 4 == 0, args.count > 1 else {
    FileHandle.standardError.write("usage: snapshot.swift <scale> <width> <height> <frame.html> <out.png> [...]\n".data(using: .utf8)!)
    exit(2)
}
var jobs: [(CGFloat, CGFloat, URL, URL)] = []
for i in stride(from: 1, to: args.count, by: 4) {
    jobs.append((CGFloat(Double(args[i])!), CGFloat(Double(args[i + 1])!),
                 URL(fileURLWithPath: args[i + 2]), URL(fileURLWithPath: args[i + 3])))
}
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let snapshotter = Snapshotter(scale: CGFloat(scale), jobs: jobs)
DispatchQueue.main.async { snapshotter.next() }
app.run()
