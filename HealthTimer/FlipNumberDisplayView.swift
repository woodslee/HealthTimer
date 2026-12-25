//
//  FlipNumberDisplayView.swift
//  HealthTimer
//

import SwiftUI

struct FlipDisplaySettings {
    var backgroundColor: Color
    var foregroundColor: Color
    var fontSize: CGFloat
    var cardColor = Color(white: 0.14)
    var animate = true

    init(from settings: FlipClockSettings) {
        backgroundColor = settings.backgroundColor
        foregroundColor = settings.foregroundColor
        fontSize = settings.fontSize
        if let rgb = foregroundColor.rgbaComponents, rgb.red + rgb.green + rgb.blue < 1.5 { cardColor = .white }
    }
}

struct FlipNumberDisplayView: View {
    let displayString: String
    let settings: FlipDisplaySettings
    var digitCount: Int
    var colonCount: Int
    /// 时钟可以单独关闭秒个位的翻页动画。
    var animateLastDigit: Bool

    private var lastDigitIndex: Int? {
        guard !animateLastDigit else { return nil }
        return Array(displayString.enumerated())
            .compactMap { index, char in char.isNumber ? index : nil }
            .last
    }

    init(
        displayString: String,
        settings: FlipClockSettings,
        digitCount: Int = 6,
        colonCount: Int = 2,
        animateLastDigit: Bool = false
    ) {
        self.displayString = displayString
        self.settings = FlipDisplaySettings(from: settings)
        self.digitCount = digitCount
        self.colonCount = colonCount
        self.animateLastDigit = animateLastDigit
    }

    init(
        displayString: String,
        settings: FlipDisplaySettings,
        digitCount: Int,
        colonCount: Int = 0,
        animateLastDigit: Bool = true
    ) {
        self.displayString = displayString
        self.settings = settings
        self.digitCount = digitCount
        self.colonCount = colonCount
        self.animateLastDigit = animateLastDigit
    }

    var body: some View {
        GeometryReader { geometry in
            let digitHeight = ClockLayout.flipDigitHeight(
                in: geometry.size,
                fontSize: settings.fontSize,
                digitCount: digitCount,
                colonCount: colonCount
            )
            let spacing = digitHeight * 0.075

            HStack(spacing: spacing) {
                ForEach(Array(displayString.enumerated()), id: \.offset) { index, char in
                    if char == ":" {
                        FlipColonView(foreground: settings.foregroundColor)
                            .frame(width: digitHeight * 0.1, height: digitHeight)
                    } else {
                        FlipDigitView(
                            character: char,
                            foreground: settings.foregroundColor,
                            cardColor: settings.cardColor,
                            animatesFlip: settings.animate && (animateLastDigit || index != lastDigitIndex)
                        )
                        .frame(width: digitHeight * 0.72, height: digitHeight)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(settings.backgroundColor)
    }
}
