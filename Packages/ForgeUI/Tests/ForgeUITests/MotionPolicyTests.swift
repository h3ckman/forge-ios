// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import Testing
@testable import ForgeUI

@Test func reducedMotionFadesInsteadOfSnapping() {
    #expect(MotionPolicy(reduced: true).resolve(.forge()) != nil)
    #expect(MotionPolicy(speed: 0, reduced: true).resolve(.forge()) == nil)
    #expect(MotionPolicy(speed: 0).resolve(.forge()) == nil)
}

@Test func reducedMotionLandsMovementAtOnce() {
    #expect(MotionPolicy(reduced: true).resolveMovement(.forge()) == nil)
    #expect(MotionPolicy().resolveMovement(.forge()) != nil)
}

@Test func thePolicySetAtTheRootIsTheOneRead() {
    var environment = EnvironmentValues()
    environment.forgeMotion = MotionPolicy(speed: 2, reduced: true)
    #expect(environment.forgeMotion == MotionPolicy(speed: 2, reduced: true))
}
