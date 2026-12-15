// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Testing
@testable import Localization

@Suite struct LocalizationTests {
    @Test func chineseTranslationIsFound() {
        #expect(L10n.string("Previous window", language: .simplifiedChinese) == "上一个窗口")
        #expect(L10n.string("Previous window", language: .english) == "Previous window")
    }

    @Test func formatsTranslateTheirPlaceholders() {
        let swipe = String(format: L10n.string("%d-finger swipe %@", language: .simplifiedChinese),
                           4, L10n.string("left", language: .simplifiedChinese))
        #expect(swipe == "4 指左滑")
        let playback = String(format: L10n.string("%@ in %@", language: .simplifiedChinese), "下一首", "音乐")
        #expect(playback == "在 音乐 中下一首")
    }

    @Test func systemLanguageFallsBackToEnglish() {
        #expect(L10n.systemLanguage == "zh-Hans" || L10n.systemLanguage == "en")
    }
}
