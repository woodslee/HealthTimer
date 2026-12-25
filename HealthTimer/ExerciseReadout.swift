import SwiftUI

struct ExerciseReadout: View {
    let exercise: ExerciseTemplate
    let session: FlipCountSession
    let appearance: FlipDisplaySettings
    let accent: Color
    let compact: Bool

    var body: some View {
        VStack(spacing: compact ? 7 : 15) {
            if exercise.isTimed {
                TimedDigits(session: session, exercise: exercise, appearance: appearance)
                Text(exercise.stages[0].name + " · " + exercise.repDuration.lengthText)
                    .font(.system(size: compact ? 13 : 17, weight: .semibold))
                    .lineLimit(1)
                ActiveProgress(exercise: exercise, session: session, accent: accent, compact: compact)
                    .frame(height: compact ? 7 : 11)
            } else {
                FlipNumberDisplayView(displayString: session.displayString, settings: appearance, digitCount: 3)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("第 \(session.currentRep) 次")
                RepetitionProgress(current: session.currentRep, total: exercise.repsPerSet, accent: accent, compact: compact)
                ActiveProgress(exercise: exercise, session: session, accent: accent, compact: compact)
                    .padding(.top, compact ? 2 : 10)
            }
        }
        .padding(.bottom, compact ? 10 : 22)
    }
}

// 连续的时间更新只影响进度条，次数与翻页牌面按需刷新。
private struct ActiveProgress: View {
    let exercise: ExerciseTemplate
    let session: FlipCountSession
    let accent: Color
    let compact: Bool

    var body: some View {
        if exercise.isTimed {
            FillTrack(fraction: session.stageProgress, color: accent)
        } else {
            StageTimeline(stages: exercise.stages, index: session.stageIndex, progress: session.stageProgress,
                          accent: accent, compact: compact)
        }
    }
}

private struct TimedDigits: View {
    let session: FlipCountSession
    let exercise: ExerciseTemplate
    let appearance: FlipDisplaySettings

    var body: some View {
        let seconds = session.phase == .idle ? exercise.repDuration : session.remaining
        FlipNumberDisplayView(displayString: seconds.clockText, settings: appearance, digitCount: 4, colonCount: 1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("剩余 \(Int(ceil(seconds))) 秒")
    }
}

struct FillTrack: View {
    let fraction: Double
    let color: Color
    var trackOpacity = 0.14

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(color.opacity(trackOpacity))
                .overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: geo.size.width * min(1, max(0, fraction)))
                }
        }
    }
}

private struct RepetitionProgress: View {
    let current: Int
    let total: Int
    let accent: Color
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 10 : 16) {
            if total <= (compact ? 12 : 16) {
                HStack(spacing: compact ? 6 : 9) {
                    ForEach(1...total, id: \.self) { number in
                        let size: CGFloat = compact ? 7 : 9
                        if number == current {
                            Circle().stroke(accent, lineWidth: 2).frame(width: size + 1, height: size + 1)
                        } else {
                            Circle().fill(number < current ? accent : Color.primary.opacity(0.2))
                                .frame(width: size, height: size)
                        }
                    }
                }
            } else {
                FillTrack(fraction: Double(current) / Double(total), color: accent)
                    .frame(maxWidth: 225, maxHeight: 6)
            }
            Text("\(current) / \(total) 次").fixedSize()
                .font(.system(size: compact ? 12 : 15, weight: .medium)).monospacedDigit()
        }
        .frame(height: compact ? 16 : 22)
    }
}

// 阶段只呈现名称和设定时长。短阶段没有独立的数字倒计时。
struct StageTimeline: View {
    let stages: [ExerciseStage]
    let index: Int
    let progress: Double
    let accent: Color
    var compact = false

    var body: some View {
        GeometryReader { geo in
            let gap = min(compact ? 5.0 : 7.0, geo.size.width / CGFloat(stages.count * 4))
            let width = geo.size.width - gap * CGFloat(stages.count - 1)
            let total = stages.reduce(0.0) { $0 + $1.seconds }
            let widths = stages.map { width * $0.seconds / total }
            let narrow = zip(stages, widths).contains { item, space in
                space < CGFloat(item.name.count + 3) * (compact ? 12 : 14)
            }
            VStack(spacing: compact ? 6 : 10) {
                HStack(spacing: gap) {
                    ForEach(stages.indices, id: \.self) { i in
                        FillTrack(fraction: i < index ? 1 : (i == index ? progress : 0),
                                  color: i <= index ? accent : .primary,
                                  trackOpacity: i == index ? 0.27 : 0.15)
                            .frame(width: widths[i])
                    }
                }
                .frame(height: compact ? 7 : 12)
                HStack(spacing: gap) {
                    if narrow {
                        if stages.indices.contains(index) { label(index) }
                        Spacer()
                        Text("阶段 \(index + 1) / \(stages.count)").opacity(0.7).fixedSize()
                    } else {
                        ForEach(stages.indices, id: \.self) { i in label(i).frame(width: widths[i]) }
                    }
                }
                .font(.system(size: compact ? 12 : 15, weight: .medium))
                .lineLimit(1)
            }
        }
        .frame(height: compact ? 30 : 43)
    }

    private func label(_ i: Int) -> some View {
        let stage = stages[i]
        return Text(stage.name + " " + stage.seconds.lengthText)
            .foregroundStyle(i == index ? accent : .primary.opacity(0.68))
            .fontWeight(i == index ? .bold : .medium)
            .minimumScaleFactor(0.82)
    }
}

struct BreakReadout: View {
    let session: FlipCountSession
    let accent: Color
    let compact: Bool

    private var title: String {
        guard session.phase != .transitioning, let exercise = session.exercise, let set = session.upcomingSet else {
            return "切换动作"
        }
        let unit = exercise.mode == .interval ? "轮" : "组"
        return "准备第\(set)/\(exercise.totalSets)\(unit)"
    }

    var body: some View {
        VStack(spacing: compact ? 9 : 18) {
            Text(title)
                .font(.system(size: compact ? 14 : 21, weight: .semibold))
                .monospacedDigit()
            GeometryReader { geo in
                RestCountdownRingView(seconds: Int(ceil(session.remaining)), progress: session.countdownProgress,
                                      diameter: min(geo.size.width, geo.size.height) * 0.90,
                                      foregroundColor: accent, trackColor: accent.opacity(0.15))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if session.phase == .transitioning, let next = session.upcomingExercise, let set = session.upcomingSet {
                let target = next.isTimed ? next.repDuration.lengthText : "\(next.repsPerSet) 次"
                Text("接下来　\(next.name) · 第 \(set) \(next.mode == .interval ? "轮" : "组") · \(target)")
                    .font(.system(size: compact ? 13 : 16, weight: .medium))
                    .lineLimit(1)
            }
        }
        .padding(.vertical, compact ? 8 : 22)
    }
}
