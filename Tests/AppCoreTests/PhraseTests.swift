// SPDX-License-Identifier: GPL-3.0-or-later

import Model
import Testing
@testable import AppCore

@Suite struct PhraseTests {
    @Test func chainsReadLikeSpeech() {
        let b = Binding(gesture: .swipe(fingers: 5, direction: .down), after: .swipe(fingers: 5, direction: .right), action: .nextWindow)
        #expect(b.gestureDescription == "Swipe right with 5 fingers, then down")
    }

    @Test func placeAndKeysFollow() {
        let b = Binding(gesture: .swipe(fingers: 2, direction: .up), modifiers: [.command, .shift], place: .titleBar, action: .nextWindow)
        #expect(b.gestureDescription == "Swipe up with 2 fingers, on a title bar, holding ⇧⌘")
    }

    @Test func holdThenSwipeNamesBothSteps() {
        let b = Binding(gesture: .swipe(fingers: 3, direction: .left), after: .hold(fingers: 3), action: .nextWindow)
        #expect(b.gestureDescription == "Rest 3 fingers without moving, then left")
    }

    @Test(arguments: GestureDraft.allGestures) func everyGestureHasALowercasePhrase(_ g: Gesture) {
        #expect(!g.phrase.isEmpty)
        #expect(g.phrase.first?.isLowercase == true)
        #expect(!g.phrase.contains("1 fingers"))
    }
}
