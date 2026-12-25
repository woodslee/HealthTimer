//
//  FlipClockSettings.swift
//  HealthTimer
//

import AppKit
import SwiftUI

@MainActor
@Observable
final class FlipClockSettings {
    enum Scope: String {
        case clock = "flip"
        case counter = "count.appearance"
    }

    private let defaults: UserDefaults
    private let keys: Keys
    var customColors: Bool {
        didSet { defaults.set(customColors, forKey: keys.background + ".custom") }
    }

    var backgroundColor: Color {
        didSet { saveColor(backgroundColor, forKey: keys.background) }
    }
    var foregroundColor: Color {
        didSet { saveColor(foregroundColor, forKey: keys.foreground) }
    }
    var fontSize: CGFloat {
        didSet { defaults.set(Double(fontSize), forKey: keys.fontSize) }
    }

    private struct Keys {
        let background: String
        let foreground: String
        let fontSize: String

        init(scope: Scope) {
            background = "\(scope.rawValue).backgroundColor"
            foreground = "\(scope.rawValue).foregroundColor"
            fontSize = "\(scope.rawValue).fontSize"
        }
    }

    init(scope: Scope = .clock, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let keys = Keys(scope: scope)
        self.keys = keys
        customColors = defaults.object(forKey: keys.background + ".custom") as? Bool
            ?? (scope == .clock && (defaults.object(forKey: keys.background) != nil || defaults.object(forKey: keys.foreground) != nil))

        // 分组定时器首次使用独立设置时，继承旧版共用的外观。
        // 同时保存缺省值，防止以后再次从时钟设置中读取。
        if scope == .counter {
            let legacy = Keys(scope: .clock)
            let initialValues: [(String, String, Any)] = [
                (keys.background, legacy.background, [0.0, 0.0, 0.0, 1.0]),
                (keys.foreground, legacy.foreground, [0.92, 0.92, 0.92, 1.0]),
                (keys.fontSize, legacy.fontSize, 72.0),
            ]
            for (key, legacyKey, fallback) in initialValues where defaults.object(forKey: key) == nil {
                defaults.set(defaults.object(forKey: legacyKey) ?? fallback, forKey: key)
            }
        }

        backgroundColor = Self.loadColor(forKey: keys.background, defaults: defaults, default: .black)
        foregroundColor = Self.loadColor(forKey: keys.foreground, defaults: defaults, default: Color(white: 0.92))
        let size = defaults.double(forKey: keys.fontSize)
        fontSize = size.isFinite && size > 0 ? min(500, max(24, CGFloat(size))) : 410
    }

    private func saveColor(_ color: Color, forKey key: String) {
        guard let components = color.rgbaComponents else { return }
        defaults.set(
            [components.red, components.green, components.blue, components.alpha],
            forKey: key
        )
    }

    private static func loadColor(forKey key: String, defaults: UserDefaults, default defaultColor: Color) -> Color {
        guard let array = defaults.array(forKey: key) as? [Double],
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
