//
//  TimerContentView.swift
//  HealthTimer
//

import SwiftUI

struct TimerContentView: View {
    @State private var settings = FlipClockSettings()
    @State private var showSettings = false

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            FlipClockView(
                timeString: Self.timeFormatter.string(from: context.date),
                settings: settings
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                showSettings = true
            }
        }
        .sheet(isPresented: $showSettings) {
            ColorOnlySettingsView(settings: settings)
        }
        .preventIdleSleepWhilePresented()
    }
}

#Preview {
    TimerContentView()
        .frame(width: 560, height: 240)
}
