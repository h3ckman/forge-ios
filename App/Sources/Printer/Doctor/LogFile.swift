// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UniformTypeIdentifiers
import ForgeUI
import PrinterDoctor
import PrinterKit

/// The lines read, as a `.log` file for the share sheet. Written only when shared.
struct LogFile: Transferable {
    let document: LogDocument

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .log) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.document.name)
            try await write(file.document, to: url)
            return SentTransferredFile(url)
        }
    }

    @concurrent
    private static func write(_ document: LogDocument, to url: URL) async throws {
        var data = Data()
        data.reserveCapacity(document.lines.reduce(0) { $0 + $1.utf8.count + 1 })
        for line in document.lines {
            data.append(contentsOf: line.utf8)
            data.append(0x0A)
        }
        try data.write(to: url, options: .atomic)
    }
}
