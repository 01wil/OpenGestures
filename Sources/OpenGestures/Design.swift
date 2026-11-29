// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// Every spacing, size and duration the views use.
enum Design {
    static let spacing: CGFloat = 8
    static let paneWidth: CGFloat = 520
    static let gesturesPaneHeight: CGFloat = 440
    static let glyphWidth: CGFloat = 20
    static let chipPadding: CGFloat = 4
    static let chipRadius: CGFloat = 4
    static let scriptHeight: CGFloat = 80
    static let editorHeight: CGFloat = 560
    static let appIcon: CGFloat = 16
    static let aboutIcon: CGFloat = 64
    static let onboardingSize = CGSize(width: 520, height: 460)
    static let stateChange = Animation.easeInOut(duration: 0.2)

    static let drawingRow = CGSize(width: 44, height: 30)
    static let drawingMenu = CGSize(width: 28, height: 19)
    static let drawingStage = CGSize(width: 300, height: 190)
    static let radiusSmall: CGFloat = 5
    static let radiusLarge: CGFloat = 16
    static let sidebarWidth: CGFloat = 240
    static let windowSize = CGSize(width: 820, height: 640)
    static let windowMinSize = CGSize(width: 640, height: 440)
    static let sheetWidth: CGFloat = 560
    static let tokenPadding = EdgeInsets(top: 2, leading: 7, bottom: 2, trailing: 7)
    static let feedbackIn = 0.12
    static let feedbackHold = 0.9
    static let feedbackOut = 0.2
}

/// The macOS 27 SDK declares `@State` as a macro whose plugin ships only with Xcode; the property wrapper
/// type is unchanged, so reaching it through an alias builds with the Command Line Tools.
typealias ViewState = SwiftUI.State

extension View {
    /// Content fades under the toolbar instead of meeting a hard line.
    @ViewBuilder func softScrollEdges() -> some View {
        if #available(macOS 26, *) { scrollEdgeEffectStyle(.soft, for: .top) } else { self }
    }
}
