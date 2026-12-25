//
//  RestCountdownRingView.swift
//  HealthTimer
//

import SwiftUI

/// 健身 App 风格：空心圆环 + 中间倒计时数字，圆环随剩余时间缩短
struct RestCountdownRingView: View {
    let seconds: Int
    /// 剩余时间占比 0…1（1 = 刚开始，0 = 结束）
    let progress: Double
    let diameter: CGFloat
    let foregroundColor: Color
    let trackColor: Color

    var body: some View {
        let side = max(48, diameter)
        let lineWidth = max(6, side * 0.08)

        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(
                    foregroundColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
                )
                .rotationEffect(.degrees(-90))

            Text("\(seconds)")
                .font(.system(size: side * 0.28, weight: .medium, design: .rounded))
                .foregroundStyle(foregroundColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .frame(width: side * 0.82)
                .contentTransition(.numericText())
        }
        .frame(width: side, height: side)
    }
}

#Preview {
    RestCountdownRingView(
        seconds: 25,
        progress: 0.6,
        diameter: 200,
        foregroundColor: .white,
        trackColor: .white.opacity(0.2)
    )
    .frame(width: 280, height: 280)
    .background(.black)
}
