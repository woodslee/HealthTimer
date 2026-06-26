//
//  FlipCountSettingsView.swift
//  HealthTimer
//

import SwiftUI

struct FlipCountSettingsView: View {
    @Bindable var settings: FlipCountSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("计数器设置")
                .font(.headline)

            Stepper("每组动作数：\(settings.repsPerSet)", value: $settings.repsPerSet, in: 1...999)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("计数间隔")
                    Spacer()
                    Text(String(format: "%.1f 秒", settings.countInterval))
                        .monospacedDigit()
                }
                Slider(
                    value: $settings.countInterval,
                    in: FlipCountSettings.countIntervalRange,
                    step: FlipCountSettings.countIntervalStep
                )
                Text("0.5 秒、1 秒、1.5 秒 …")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Stepper("休息秒数：\(settings.restSeconds)", value: $settings.restSeconds, in: 1...999)

            Stepper("组数：\(settings.totalSets)", value: $settings.totalSets, in: 1...99)

            Divider()

            Text("外观")
                .font(.subheadline.weight(.medium))

            ColorPicker("背景色", selection: $settings.appearance.backgroundColor, supportsOpacity: true)
            ColorPicker("数字颜色", selection: $settings.appearance.foregroundColor, supportsOpacity: true)

            HStack {
                Text("字号")
                Slider(value: $settings.appearance.fontSize, in: ClockLayout.fontSizeRange, step: 1)
                Text("\(Int(settings.appearance.fontSize))")
                    .monospacedDigit()
                    .frame(width: 40, alignment: .trailing)
            }

            FlipNumberDisplayView(
                displayString: "012",
                settings: settings.appearance,
                digitCount: 3,
                colonCount: 0
            )
            .frame(height: 100)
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
