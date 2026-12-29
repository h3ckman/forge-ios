// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// *This plate may need too much memory* when the slicer's estimate is over what the app may use.
/// The estimate can be too high, so the person can slice anyway: the plate is saved first, since iOS
/// closes an app that runs out.
struct PlateMemoryPrompt: ViewModifier {
    @Binding var warning: MemoryWarning?
    let sliceAnyway: () -> Void

    func body(content: Content) -> some View {
        content.alert(LocalizedStringResource("This plate may need too much memory", table: "Plate",
                                              comment: "Plate: the slicer's memory estimate is over the limit, title"),
                      item: $warning) { _ in
            Button(action: sliceAnyway) {
                Text("Slice Anyway", tableName: "Plate", comment: "Plate: slices although the memory may not be enough")
            }
            Button(role: .cancel) {}
        } message: { warning in
            Text(Self.words(for: warning))
        }
    }

    static func words(for warning: MemoryWarning) -> String {
        let needed = warning.needed.formatted(.byteCount(style: .memory))
        let available = warning.available.formatted(.byteCount(style: .memory))
        return String(localized: "Slicing it may take \(needed), and Thingforge can use \(available). If that isn't enough, the slice stops or Thingforge closes. Slice Anyway saves the plate first, under Continue in Library.",
                      table: "Plate", comment: "Plate: the slicer's memory estimate is over the limit; two amounts, such as 2.5 GB")
    }
}
