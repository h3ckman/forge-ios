// SPDX-License-Identifier: AGPL-3.0-only
// Lays rendered frames out in rows with their titles, as one JPEG, for tools/mockups/render.py.
//
//   swift tools/mockups/contact_sheet.swift <out.jpg> <title> <frame height> <per row> <frame title> <frame.png> [...]
import AppKit

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 6, (args.count - 4) % 2 == 0, let cell = Double(args[2]), let perRow = Int(args[3]) else {
    FileHandle.standardError.write("usage: contact_sheet.swift <out.jpg> <title> <frame height> <per row> <title> <png> [...]\n".data(using: .utf8)!)
    exit(2)
}
let height = CGFloat(cell)
let frames: [(String, NSImage)] = stride(from: 4, to: args.count, by: 2).compactMap { i in
    guard let image = NSImage(contentsOfFile: args[i + 1]) else {
        FileHandle.standardError.write("contact_sheet: can't read \(args[i + 1])\n".data(using: .utf8)!)
        exit(1)
    }
    return (args[i], image)
}

let margin: CGFloat = 32, gap: CGFloat = 24, label: CGFloat = 26, heading: CGFloat = 44
let widths = frames.map { $0.1.size.width * height / $0.1.size.height }
var rows: [[Int]] = []
for i in frames.indices { if i % perRow == 0 { rows.append([]) }; rows[rows.count - 1].append(i) }
let rowWidths = rows.map { row in row.map { widths[$0] }.reduce(0, +) + gap * CGFloat(row.count - 1) }
let width = (rowWidths.max() ?? 0) + margin * 2
let total = margin * 2 + heading + CGFloat(rows.count) * (label + height) + gap * CGFloat(rows.count - 1)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width), pixelsHigh: Int(total), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(red: 0.96, green: 0.957, blue: 0.937, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: width, height: total).fill()
let headingStyle: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 22, weight: .semibold), .foregroundColor: NSColor.black]
let labelStyle: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.darkGray]
(args[1] as NSString).draw(at: NSPoint(x: margin, y: total - margin - 28), withAttributes: headingStyle)
var top = total - margin - heading
for row in rows {
    var x = margin
    for i in row {
        (frames[i].0 as NSString).draw(at: NSPoint(x: x, y: top - 20), withAttributes: labelStyle)
        frames[i].1.draw(in: NSRect(x: x, y: top - label - height, width: widths[i], height: height))
        x += widths[i] + gap
    }
    top -= label + height + gap
}
NSGraphicsContext.restoreGraphicsState()
guard let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) else { exit(1) }
try! jpeg.write(to: URL(fileURLWithPath: args[0]))
