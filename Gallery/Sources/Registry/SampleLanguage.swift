// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI

/// The Environment sheet's Language switch. It changes the Gallery's sample words only, never
/// its own chrome, so layouts can be judged with longer, accented or right-to-left text.
enum SampleLanguage: String, CaseIterable, Identifiable, Sendable {
    case english, long, pseudo, arabic
    var id: String { rawValue }

    var name: LocalizedStringResource {
        switch self {
        case .english: "English"
        case .long: "Long (German length)"
        case .pseudo: "Pseudo"
        case .arabic: "Arabic"
        }
    }

    var shortName: LocalizedStringResource {
        switch self {
        case .english: "EN"
        case .long: "Long"
        case .pseudo: "Pseudo"
        case .arabic: "AR"
        }
    }

    var isRightToLeft: Bool { self == .arabic }

    func transform(_ text: String) -> String {
        switch self {
        case .english: text
        case .long: Self.germanWords[text] ?? Self.lengthen(text)
        case .pseudo: Self.pseudo(text)
        case .arabic: Self.arabicWords[text] ?? Self.arabicFallback(text)
        }
    }

    /// Roughly 40 % longer, the way German runs: compound words, then padding.
    private static func lengthen(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let extra = max(4, text.count * 2 / 5)
        return text + " " + String("Zusatzbeschreibungstext".prefix(extra))
    }

    /// Accented, bracketed and about a third longer, so clipped and hard-coded text both show.
    private static func pseudo(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        let map: [Character: Character] = [
            "a": "à", "e": "é", "i": "î", "o": "ö", "u": "ü", "c": "ç", "n": "ñ", "s": "š", "y": "ý", "z": "ž",
            "A": "Å", "E": "É", "I": "Î", "O": "Ø", "U": "Û", "C": "Ç", "N": "Ñ", "S": "Š", "Y": "Ý", "Z": "Ž",
        ]
        let accented = String(text.map { map[$0] ?? $0 })
        return "[" + accented + " " + String(repeating: "~", count: max(2, text.count / 3)) + "]"
    }

    /// Words with no translation keep their digits and gain an Arabic phrase, so they still
    /// read right to left.
    private static func arabicFallback(_ text: String) -> String {
        let digits = text.filter(\.isNumber)
        return digits.isEmpty ? "نص تجريبي" : "نص تجريبي \(digits)"
    }

    /// Sample words in German, for the ones the Gallery uses most.
    private static let germanWords: [String: String] = [
        "Printer": "Drucker", "Printers": "Drucker", "Printing": "Druckt gerade", "Paused": "Angehalten",
        "Done": "Fertig", "Cancel": "Abbrechen", "Save": "Sichern", "Delete": "Löschen", "Share": "Teilen",
        "Settings": "Einstellungen", "Library": "Bibliothek", "Discover": "Entdecken", "Create": "Erstellen",
        "Search": "Suchen", "Models": "Modelle", "Prints": "Druckaufträge", "Captures": "Aufnahmen",
        "Filament": "Filament", "Nozzle": "Düsentemperatur", "Bed": "Druckbetttemperatur", "Speed": "Geschwindigkeit",
        "Fan": "Bauteillüfter", "Pause": "Pausieren", "Resume": "Fortsetzen", "Stop": "Abbrechen",
        "Add Printer": "Drucker hinzufügen", "Open on the Plate": "Auf der Druckplatte öffnen",
        "Add to Library": "Zur Bibliothek hinzufügen", "Time left": "Verbleibende Zeit",
        "Ender 3 Pro": "Ender 3 Pro (Werkstatt)", "tower.3mf": "turm-kalibrierung.3mf",
        "Benchy": "Kalibrierungsschiff", "Calibration cube": "Kalibrierungswürfel",
        "Not Now": "Jetzt nicht", "Continue": "Fortfahren", "Retry": "Erneut versuchen",
        "Show tips": "Tipps anzeigen", "Wi-Fi": "WLAN", "Notifications": "Mitteilungen",
        "Layer height": "Schichthöhe", "Infill": "Fülldichte", "Supports": "Stützstrukturen",
        "Temperature": "Temperatur", "Material": "Material", "Color": "Farbe", "Name": "Name",
    ]

    /// Sample words in Arabic, for the ones the Gallery uses most.
    private static let arabicWords: [String: String] = [
        "Printer": "الطابعة", "Printers": "الطابعات", "Printing": "جارٍ الطباعة", "Paused": "متوقفة مؤقتًا",
        "Done": "تم", "Cancel": "إلغاء", "Save": "حفظ", "Delete": "حذف", "Share": "مشاركة",
        "Settings": "الإعدادات", "Library": "المكتبة", "Discover": "اكتشف", "Create": "إنشاء",
        "Search": "بحث", "Models": "النماذج", "Prints": "المطبوعات", "Captures": "اللقطات",
        "Filament": "الخيط", "Nozzle": "الفوهة", "Bed": "السرير", "Speed": "السرعة", "Fan": "المروحة",
        "Pause": "إيقاف مؤقت", "Resume": "استئناف", "Stop": "إيقاف", "Add Printer": "إضافة طابعة",
        "Time left": "الوقت المتبقي", "Not Now": "ليس الآن", "Continue": "متابعة", "Retry": "إعادة المحاولة",
        "Temperature": "درجة الحرارة", "Material": "المادة", "Color": "اللون", "Name": "الاسم",
        "Wi-Fi": "Wi-Fi", "Notifications": "الإشعارات", "Layer height": "ارتفاع الطبقة",
    ]
}
