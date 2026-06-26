//
//  FlipClockSettings.swift
//  HealthTimer
//

import AppKit
import SwiftUI

@MainActor
@Observable
final class FlipClockSettings {
    var backgroundColor: Color {
        didSet { saveColor(backgroundColor, forKey: Keys.background) }
    }
    var foregroundColor: Color {
        didSet { saveColor(foregroundColor, forKey: Keys.foreground) }
    }
    var fontSize: CGFloat {
        didSet { UserDefaults.standard.set(Double(fontSize), forKey: Keys.fontSize) }
    }

    private enum Keys {
        static let background = "flip.backgroundColor"
        static let foreground = "flip.foregroundColor"
        static let fontSize = "flip.fontSize"
    }

    init() {
        backgroundColor = Self.loadColor(forKey: Keys.background, default: .black)
        foregroundColor = Self.loadColor(forKey: Keys.foreground, default: Color(white: 0.92))
        let size = UserDefaults.standard.double(forKey: Keys.fontSize)
        fontSize = size > 0 ? CGFloat(size) : 72
    }

    private func saveColor(_ color: Color, forKey key: String) {
        guard let components = color.rgbaComponents else { return }
        UserDefaults.standard.set(
            [components.red, components.green, components.blue, components.alpha],
            forKey: key
        )
    }

    private static func loadColor(forKey key: String, default defaultColor: Color) -> Color {
        guard let array = UserDefaults.standard.array(forKey: key) as? [Double],
              array.count == 4
        else { return defaultColor }
        return Color(red: array[0], green: array[1], blue: array[2], opacity: array[3])
    }
}

extension Color {
    var rgbaComponents: (red: Double, green: Double, blue: Double, alpha: Double)? {
        guard let nsColor = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        nsColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (Double(red), Double(green), Double(blue), Double(alpha))
    }
}
