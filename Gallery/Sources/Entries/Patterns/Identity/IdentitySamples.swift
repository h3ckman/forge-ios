// SPDX-License-Identifier: AGPL-3.0-only
import ForgeUI
import SwiftUI

extension Samples {
    /// Each sample printer's personal touch, as its owner might have picked it: the workshop's
    /// two machines in warm colors with hardware art, the studio's in blue infill, the desk
    /// printer with a map for the tabletop minis it prints, and the garage printer left plain.
    static func touch(for printer: Printer) -> PersonalTouch {
        switch printer.id {
        case "ender": PersonalTouch(color: .orange, symbol: "hammer.fill", art: ArtRecipe(motif: .bedSlinger, seed: 7, color: .orange))
        case "voron": PersonalTouch(color: .red, symbol: "bolt.fill", art: ArtRecipe(motif: .frame, seed: 24, color: .red))
        case "prusa": PersonalTouch(color: .blue, symbol: "cube.fill", art: ArtRecipe(motif: .gyroid, seed: 3, color: .blue))
        case "bambu": PersonalTouch(color: .purple, symbol: "die.face.5.fill", art: ArtRecipe(motif: .hexMap, seed: 11, color: .purple))
        case "garage": PersonalTouch(color: .graphite, symbol: "wrench.and.screwdriver.fill", hero: .color)
        default: .suggested(for: printer.name)
        }
    }

    /// Names people give printers, for showing that a look follows a name.
    static let printerNames = [
        "Ender 3 Pro", "Workshop Voron", "Studio MK4", "Desk P1S", "Garage i3", "Big Bertha", "The Mini", "Kitchen Prusa",
        "Dragon Forge", "Night Shift", "Resin Corner", "Lab Bot",
    ]

    /// The sample account: made up, with no real person's details.
    enum Account {
        static let name = "Avery Printwell"
        static let email = "avery@example.com"
        static let initials = "AP"
        static let color = IdentityColor.indigo
        static let lastSynced = "2026-12-15"
    }

    /// The catalog sites people can sign in to (forge D-59), by name only: no logos, no colors.
    struct CatalogSite: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let detail: String
        let username: String
    }

    static let catalogSites: [CatalogSite] = [
        CatalogSite(id: "printables", name: "Printables", detail: "Likes, collections and your own uploads",
                    username: "avery.prints"),
        CatalogSite(id: "thingiverse", name: "Thingiverse", detail: "Likes, collections and makes",
                    username: "averyp"),
        CatalogSite(id: "makerworld", name: "MakerWorld", detail: "Boosts, collections and print profiles",
                    username: "avery_makes"),
    ]
}

extension Samples.Printer {
    /// The printer's state as the kit's badge names it.
    var badgeState: PrinterStateBadge.State { PrinterStateBadge.State(rawValue: state.rawValue) ?? .idle }
}

/// A sample picture standing in for the person's own photo of their printer: a still from our
/// drawn camera feed, so no one's real photo is ever shown.
struct SamplePhoto: View {
    var body: some View {
        PrintFeed(subject: .vase, lighting: .warm, moment: PrintFeed.stillMoment, showsTimestamp: false)
    }

    /// The still as an `Image`, for kit views that take the person's photo.
    @MainActor static func image(size: CGSize = CGSize(width: 640, height: 400)) -> Image? {
        let renderer = ImageRenderer(content: SamplePhoto().frame(width: size.width, height: size.height))
        renderer.scale = 2
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// The sample account's avatar photo: our own generated art, never a person's face.
enum SampleAvatar {
    @MainActor static func image() -> Image? {
        let art = GeneratedArt(ArtRecipe(motif: .truchet, seed: 5, color: Samples.Account.color))
        let renderer = ImageRenderer(content: art.frame(width: 176, height: 176))
        renderer.scale = 2
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}
