// SPDX-License-Identifier: AGPL-3.0-only
import GCodeKit
import PrinterKit
import SwiftUI

/// Sample plates for the previews: the stand-in slicer, test cubes, and a few layers of G-code.
@MainActor
private enum PlateSample {
    static func plate(objects: Int = 2, slicing: Bool = false, sliced: Bool = false) -> WorkspaceModel {
        let model = WorkspaceModel(title: "Brackets", slicers: [StandInSlicer(stageDelay: slicing ? .seconds(600) : .zero)],
                                   checker: nil, activity: SliceActivity(isEnabled: false))
        for _ in 0..<objects { model.addTestCube() }
        if slicing || sliced {
            Task {
                await model.loadProfiles()
                model.startSlice()
            }
        }
        return model
    }

    /// A plate that either of two slicers can slice, the second one a beta.
    static func twoSlicers() -> WorkspaceModel {
        let other = StandInSlicer(id: "sample-beta", name: "Sample Slicer", isPrerelease: true, stageDelay: .zero)
        let model = WorkspaceModel(title: "Brackets", slicers: [StandInSlicer(stageDelay: .zero), other],
                                   checker: nil, activity: SliceActivity(isEnabled: false))
        model.addTestCube()
        return model
    }

    #if DEBUG
    /// A plate for a saved printer that the slicer doesn't know.
    static func unknownPrinter() -> WorkspaceModel {
        let model = WorkspaceModel(title: "Brackets", slicers: [StandInSlicer(stageDelay: .zero)], printer: .previewUnknown,
                                   printers: PrinterLibrary(records: [.previewUnknown]), checker: nil, activity: SliceActivity(isEnabled: false))
        model.addTestCube()
        return model
    }
    #endif

    static func editor(_ model: WorkspaceModel, inspectorShown: Bool = false) -> some View {
        PlateEditorView(session: WorkspaceSession(model: model), keptPlates: .shared, libraryFolder: nil, drawsCanvas: false,
                        inspectorShown: inspectorShown)
            .environment(ProblemReports.shared)
    }

    /// Three layers of a 20 mm square, with a tool change on the last.
    static let document: GCodeDocument = {
        var lines = ["G28", "G90", "M83"]
        for layer in 1...3 {
            let z = Double(layer) * 0.2
            lines.append(";LAYER_CHANGE")
            lines.append("G1 Z\(z) F600")
            if layer == 3 { lines.append("T1") }
            lines += ["G1 X10 Y10 F3000", "G1 X30 Y10 E1 F1200", "G1 X30 Y30 E1", "G1 X10 Y30 E1", "G1 X10 Y10 E1"]
        }
        return GCodeDocument(string: lines.joined(separator: "\n"))
    }()

    static let file = OpenedGCode(url: URL(filePath: "/tmp/Brackets_0.20mm.gcode"))
}

#Preview("Plate, phone") { PlateSample.editor(PlateSample.plate()) }

#Preview("Plate, phone, inspector") { PlateSample.editor(PlateSample.plate(), inspectorShown: true) }

#Preview("Plate, phone on its side", traits: .landscapeLeft) { PlateSample.editor(PlateSample.plate()) }

#Preview("Plate, iPad", traits: .fixedLayout(width: 1180, height: 820)) { PlateSample.editor(PlateSample.plate()) }

#Preview("Plate, iPad mini", traits: .fixedLayout(width: 744, height: 1133)) { PlateSample.editor(PlateSample.plate()) }

#Preview("Empty plate") { PlateSample.editor(PlateSample.plate(objects: 0)) }

#if DEBUG
#Preview("Which printer?") { PlateSample.editor(PlateSample.unknownPrinter()) }

#Preview("Which printer?, inspector, AX5") {
    PlateSample.editor(PlateSample.unknownPrinter(), inspectorShown: true)
        .environment(\.dynamicTypeSize, .accessibility5)
}
#endif

#Preview("Two slicers, inspector") { PlateSample.editor(PlateSample.twoSlicers(), inspectorShown: true) }

#Preview("Two slicers, iPad", traits: .fixedLayout(width: 1180, height: 820)) {
    PlateSample.editor(PlateSample.twoSlicers(), inspectorShown: true)
}

#Preview("Two slicers, inspector, AX5") {
    PlateSample.editor(PlateSample.twoSlicers(), inspectorShown: true)
        .environment(\.dynamicTypeSize, .accessibility5)
}

#Preview("Too much memory?") {
    @Previewable @State var warning: MemoryWarning? = MemoryWarning(needed: 5_800_000_000, available: 3_200_000_000)
    Color.clear.modifier(PlateMemoryPrompt(warning: $warning) {})
}

#Preview("Changed with the slicer") {
    Form {
        PlateSlicerChangeView(change: SlicerChange(slicer: "Sample Slicer", replacements: [
            .init(kind: .process, from: "0.20 mm Standard", to: "0.20 mm Normal"),
            .init(kind: .filament, from: "Silk PLA", to: nil),
        ], droppedSettings: ["Fuzzy Skin"]))
    }
}

#Preview("Slicing") { PlateSample.editor(PlateSample.plate(slicing: true)) }

#Preview("Sliced") { PlateSample.editor(PlateSample.plate(sliced: true), inspectorShown: true) }

#Preview("Plate, AX5") {
    PlateSample.editor(PlateSample.plate(), inspectorShown: true)
        .environment(\.dynamicTypeSize, .accessibility5)
}

#Preview("Preview, reading") {
    PlatePreviewView(model: PlateSample.plate(sliced: true), drawsCanvas: false)
}

#Preview("Scrubber") {
    @Previewable @State var layers = 0...2
    @Previewable @State var move: Int?
    @Previewable @State var moves = false
    GCodeLayerControlsView(document: PlateSample.document, layers: $layers, move: $move, showsMoves: $moves)
        .padding()
        .background(ForgeGCodePalette.canvasBackground)
}

#Preview("G-code viewer, loaded") {
    GCodeViewerView(file: PlateSample.file, printers: PrinterLibrary(records: []), initialState: .loaded(PlateSample.document))
}

#Preview("G-code viewer, failed") {
    GCodeViewerView(file: PlateSample.file, printers: PrinterLibrary(records: []),
                    initialState: .failed("The file isn't G-code."))
}

#Preview("G-code viewer, AX5") {
    GCodeViewerView(file: PlateSample.file, printers: PrinterLibrary(records: []), initialState: .loaded(PlateSample.document))
        .environment(\.dynamicTypeSize, .accessibility5)
}

#Preview("Key") {
    GCodeColorKeyView(coloring: .feature, palette: ForgeGCodePalette.dark, filamentColors: [], showsTravelMoves: true)
}
