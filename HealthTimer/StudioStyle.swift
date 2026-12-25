import SwiftUI

extension StudioTheme {
    var colorScheme: ColorScheme? {
        switch self { case .light: .light; case .dark: .dark; case .system: nil }
    }
}

struct StudioPalette {
    let dark: Bool
    init(_ scheme: ColorScheme) { dark = scheme == .dark }

    var background: Color { dark ? Color(red: 0.044, green: 0.051, blue: 0.067) : Color(red: 0.952, green: 0.961, blue: 0.973) }
    var surface: Color { dark ? Color(red: 0.126, green: 0.137, blue: 0.16) : .white }
    var foreground: Color { dark ? Color(white: 0.976) : Color(red: 0.09, green: 0.13, blue: 0.17) }
    var accent: Color { dark ? Color(red: 0.28, green: 0.92, blue: 0.77) : Color(red: 0, green: 0.48, blue: 0.40) }
    var rest: Color { dark ? Color(red: 0.71, green: 0.62, blue: 1) : Color(red: 0.42, green: 0.31, blue: 0.74) }
    var buttonText: Color { dark ? .black : .white }

    @MainActor
    func display(_ settings: FlipCountSettings, clock: Bool = false) -> FlipDisplaySettings {
        let source = clock ? settings.clock : settings.appearance
        var result = FlipDisplaySettings(from: source)
        if !(clock ? source.customColors : settings.options.customColors) {
            result.backgroundColor = background
            result.foregroundColor = foreground
            result.cardColor = surface
        }
        if !clock { result.fontSize = 365 + source.fontSize * 0.27 }
        result.animate = settings.options.flip
        return result
    }
}

struct ThemeButton: View {
    let options: StudioOptions
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        StudioButton(dark ? "切换到浅色" : "切换到深色", symbol: dark ? "sun.max" : "moon") {
            options.theme = dark ? .light : .dark
        }
    }
}

struct StudioButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @State private var hovering = false

    init(_ title: String, symbol: String, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 32, height: 32)
                .background(.primary.opacity(hovering ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}

struct StudioSettingsView: View {
    let settings: FlipCountSettings
    var onEdit: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        @Bindable var options = settings.options
        @Bindable var display = settings.appearance
        VStack(spacing: 0) {
            HStack {
                Text("训练设置").font(.title2.bold())
                Spacer()
                Button("完成") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            Form {
                if let onEdit {
                    Button("编辑当前动作…", systemImage: "slider.horizontal.3") { onEdit() }
                }
                Section("外观") {
                    Picker("外观模式", selection: $options.theme) {
                        ForEach(StudioTheme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Picker("默认窗口", selection: $options.layout) {
                        ForEach(StudioLayout.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Slider(value: $display.fontSize, in: ClockLayout.fontSizeRange, step: 1) { Text("数字大小") }
                    Toggle("自定义训练配色", isOn: $options.customColors)
                    if options.customColors {
                        ColorPicker("背景", selection: $display.backgroundColor, supportsOpacity: false)
                        ColorPicker("数字与文字", selection: $display.foregroundColor, supportsOpacity: false)
                    }
                }
                Section("节奏提示") {
                    Toggle("数字翻页动画", isOn: $options.flip)
                    Toggle("动作阶段切换时轻闪", isOn: $options.pulse)
                    Toggle("播放系统提示音", isOn: $options.sound)
                    Toggle("翻页时钟常亮", isOn: $options.keepClockAwake)
                }
                Text("空格键 暂停或继续　→ 跳过准备或休息　↑ 休息加 15 秒").font(.callout).foregroundStyle(.secondary)
            }
            .formStyle(.grouped)
        }
        .frame(width: 500, height: 570)
        .tint(StudioPalette(scheme).accent)
        .preferredColorScheme(settings.options.theme.colorScheme)
    }
}
