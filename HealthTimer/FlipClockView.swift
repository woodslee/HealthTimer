//
//  FlipClockView.swift
//  HealthTimer
//

import SwiftUI

struct FlipClockView: View {
    let timeString: String
    let settings: FlipDisplaySettings

    var body: some View {
        FlipNumberDisplayView(displayString: timeString, settings: settings, layout: .clock)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeString)
    }
}
