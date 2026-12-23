//
//  ExerciseReadout.swift
//  HealthTimer
//

import SwiftUI

extension FlipDisplaySettings {
    private func brightness(of color: Color) -> Double {
        guard let rgb = color.rgbaComponents else { return 0 }
        return 0.299 * rgb.red + 0.587 * rgb.green + 0.114 * rgb.blue
    }

    // 计数器在较小的字号设置下也要保证翻页数字便于远距离阅读。
    var counterDisplay: Self {
        var result = self
        result.fontSize = ClockLayout.fontSizeRange.upperBound * 0.7 + fontSize * 0.3
        if brightness(of: foregroundColor) < 0.5 {
            result.cardColor = Color(white: 0.94)
        }
        return result
    }

    var counterAccent: Color {
        brightness(of: backgroundColor) > 0.55 ? Color(red: 0, green: 0.36, blue: 0.31) : .mint
    }
}

extension TimeInterval {
    var secondsLabel: String {
        formatted(.number.precision(.fractionLength(0...1))) + " 秒"
    }
}

struct ExerciseReadout: View {
    let exercise: ExerciseTemplate
    let session: FlipCountSession
    let appearance: FlipDisplaySettings

    private var stage: ExerciseStage { exercise.stages[session.stageIndex] }

    var body: some View {
        let digits = session.displayString
        VStack(spacing: 14) {
            FlipNumberDisplayView(
                displayString: digits,
                settings: appearance.counterDisplay,
                digitCount: digits.count
            )
            .id(session.phase)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("第 \(session.currentRep) 次")

            stageTimeline
        }
        .foregroundStyle(appearance.foregroundColor)
        .background(appearance.backgroundColor)
    }

    private var stageTimeline: some View {
        VStack(spacing: 9) {
            StageProgressBar(stages: exercise.stages, index: session.stageIndex, progress: session.stageProgress,
                             tint: appearance.counterAccent)
                .frame(height: 9)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    ForEach(exercise.stages) { item in
                        if item.id != exercise.stages[0].id {
                            Image(systemName: "chevron.right").font(.caption2).opacity(0.6)
                        }
                        Text("\(item.name) \(item.seconds.secondsLabel)")
                            .fontWeight(item.id == stage.id ? .bold : .regular)
                            .foregroundStyle(item.id == stage.id ? appearance.counterAccent : appearance.foregroundColor.opacity(0.8))
                    }
                }
                .fixedSize()
                HStack(spacing: 10) {
                    Text("\(stage.name) \(stage.seconds.secondsLabel)")
                        .bold()
                        .foregroundStyle(appearance.counterAccent)
                        .help(stage.name)
                    Text("阶段 \(session.stageIndex + 1) / \(exercise.stages.count)")
                        .fixedSize()
                }
            }
            .font(.callout)
            .monospacedDigit()
            .lineLimit(1)
        }
    }
}

private struct StageProgressBar: View {
    let stages: [ExerciseStage]
    let index: Int
    let progress: Double
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let total = stages.reduce(0) { $0 + $1.seconds }
            let gap = min(5, size.width / CGFloat(stages.count) * 0.25)
            let usable = size.width - CGFloat(stages.count - 1) * gap
            var x: CGFloat = 0
            for (offset, stage) in stages.enumerated() {
                let width = usable * stage.seconds / total
                let track = CGRect(x: x, y: 0, width: width, height: size.height)
                let path = Capsule().path(in: track)
                context.fill(path, with: .color(tint.opacity(0.2)))
                let fill = offset < index ? 1 : offset == index ? progress : 0
                if fill > 0 {
                    context.drawLayer { layer in
                        layer.clip(to: Path(CGRect(x: x, y: 0, width: width * fill, height: size.height)))
                        layer.fill(path, with: .color(tint))
                    }
                }
                x += width + gap
            }
        }
        .accessibilityLabel("第 \(index + 1) 个阶段，\(stages[index].name)")
        .accessibilityValue(progress.formatted(.percent))
    }
}
