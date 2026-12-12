// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Testing

/// Without this key iOS caps iPhone apps at 60 Hz on ProMotion displays, the plate and the
/// G-code preview included (h3ckman/forge-ios#76).
@Test func promotionFrameRatesAllowed() {
    #expect(Bundle.main.object(forInfoDictionaryKey: "CADisableMinimumFrameDurationOnPhone") as? Bool == true)
}

/// Export compliance: the app uses only encryption exempt under Category 5 Part 2 (HTTPS
/// through URLSession, Apple's hashing and the Keychain), so uploads skip the question.
@Test func declaresOnlyExemptEncryption() {
    #expect(Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool == false)
}
