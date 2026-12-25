//
//  FlipClockView.swift
//  HealthTimer
//

import SwiftUI

struct FlipClockView: View {
    let timeString: String
    let settings: FlipDisplaySettings

    var body: some View {
        FlipNumberDisplayView(
            displayString: timeString,
            settings: settings,
            digitCount: 6,
            colonCount: 2,
            animateLastDigit: false,
            layout: .clock
        )
    }
}
