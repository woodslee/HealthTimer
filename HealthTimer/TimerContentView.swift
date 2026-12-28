//
//  TimerContentView.swift
//  HealthTimer
//

import SwiftUI

struct TimerContentView: View {
    let settings: FlipCountSettings
    @Environment(\.colorScheme) private var scheme
    @State private var showSettings = false

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            FlipClockView(
                timeString: Self.timeFormatter.string(from: context.date),
                settings: StudioPalette(scheme).display(settings, clock: true)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                showSettings = true
            }
        }
        .frame(minWidth: 320, minHeight: 135)
        .background(ChildWindowPlacement(settings: settings, workoutID: nil))
        .overlay(alignment: .topTrailing) {
            StudioButton("时钟设置", symbol: "gearshape") { showSettings = true }
                .foregroundStyle(StudioPalette(scheme).display(settings, clock: true).foregroundColor.opacity(0.7))
                .padding(3)
        }
        .sheet(isPresented: $showSettings) {
            ColorOnlySettingsView(settings: settings.clock, studio: settings)
        }
        .preventIdleSleep(while: settings.options.keepClockAwake)
    }
}

#Preview {
    TimerContentView(settings: FlipCountSettings())
        .frame(width: 560, height: 240)
}
