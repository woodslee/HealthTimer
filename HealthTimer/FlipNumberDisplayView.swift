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
    let elements: [String]
    let settings: FlipDisplaySettings
    let layout: ClockLayout

    init(displayString: String, settings: FlipDisplaySettings, layout: ClockLayout = .training) {
        self.elements = layout.elements(for: displayString)
        self.settings = settings
        self.layout = layout
    }

    var body: some View {
        GeometryReader { geometry in
            let colonCount = elements.filter { $0 == ":" }.count
            let height = layout.cardHeight(
                in: geometry.size,
                fontSize: settings.fontSize,
                cardCount: elements.count - colonCount,
                colonCount: colonCount
            )

            HStack(spacing: height * ClockLayout.spacingRatio) {
                ForEach(elements.indices, id: \.self) { index in
                    if elements[index] == ":" {
                        FlipColonView(foreground: settings.foregroundColor)
                            .frame(width: height * ClockLayout.colonAspect, height: height)
                    } else {
                        FlipDigitView(
                            digits: elements[index],
                            foreground: settings.foregroundColor,
                            cardColor: settings.cardColor,
                            animatesFlip: settings.animate,
                            animateLastDigit: layout != .clock || index != elements.count - 1
                        )
                        .frame(width: height * layout.cardAspect, height: height)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(settings.backgroundColor)
    }
}
