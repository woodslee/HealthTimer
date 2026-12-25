//
//  ColorOnlySettingsView.swift
//  HealthTimer
//

import SwiftUI

struct ColorOnlySettingsView: View {
    @Bindable var settings: FlipClockSettings
    let studio: FlipCountSettings
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("外观设置")
                .font(.headline)

            Toggle("自定义时钟配色", isOn: $settings.customColors)
            if settings.customColors {
                ColorPicker("窗口背景色", selection: $settings.backgroundColor, supportsOpacity: true)
                ColorPicker("翻页数字颜色", selection: $settings.foregroundColor, supportsOpacity: true)
            }

            HStack {
                Text("字号")
                Slider(value: $settings.fontSize, in: ClockLayout.fontSizeRange, step: 1)
                Text("\(Int(settings.fontSize))")
                    .monospacedDigit()
                    .frame(width: 40, alignment: .trailing)
            }

            Text("最大字号下，时钟两侧仍会保留空白。")
                .font(.caption)
                .foregroundStyle(.secondary)

            FlipClockView(
                timeString: "12:34:56",
                settings: StudioPalette(scheme).display(studio, clock: true)
            )
            .frame(height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack {
                Spacer()
                Button("完成") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
