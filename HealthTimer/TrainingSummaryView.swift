import SwiftUI

struct TrainingSummaryView: View {
    let settings: FlipCountSettings
    let session: FlipCountSession
    let compact: Bool
    let replay: () -> Void
    @State private var amounts: [String]
    @State private var confirmReplay = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openWindow) private var openWindow

    init(settings: FlipCountSettings, session: FlipCountSession, compact: Bool, replay: @escaping () -> Void) {
        self.settings = settings
        self.session = session
        self.compact = compact
        self.replay = replay
        _amounts = State(initialValue: session.completed.map(String.init))
    }

    private var counts: [Int] { amounts.map { Int($0) ?? -1 } }
    private var valid: Bool { counts.allSatisfy { (0...99999).contains($0) } && counts.contains { $0 > 0 } }

    var body: some View {
        if let workout = session.workout {
            VStack(spacing: compact ? 9 : 18) {
                Label(session.recorded ? "已保存训练" : "训练结束", systemImage: "checkmark.circle.fill")
                    .font(.system(size: compact ? 20 : 28, weight: .bold))
                    .foregroundStyle(StudioPalette(scheme).accent)
                Text("用时 \(session.elapsed.clockText)  ·  " + (session.recorded ? "实际完成" : "确认实际完成量后保存"))
                    .foregroundStyle(.secondary)
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                            HStack {
                                Image(systemName: exercise.icon.rawValue).foregroundStyle(exercise.icon.tint)
                                Text(exercise.name).lineLimit(1)
                                Spacer()
                                if amounts.indices.contains(index) {
                                    if session.recorded { Text(amounts[index]) }
                                    else {
                                        TextField("完成量", text: $amounts[index]).frame(width: 70)
                                            .multilineTextAlignment(.trailing)
                                            .accessibilityLabel(exercise.name + "实际完成量")
                                    }
                                }
                                Text(exercise.isTimed ? (exercise.mode == .interval ? "轮" : "组") : "次")
                            }
                            .padding(12).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: min(185, CGFloat(workout.exercises.count) * 60))
                if !valid { Text("请填写 0–99999 的整数，至少完成一项才能保存。").font(.caption) }
                HStack(spacing: 12) {
                    Button("再练一次") {
                        if session.recorded { replay() }
                        else { confirmReplay = true }
                    }
                    .confirmationDialog("放弃本轮记录并重新开始？", isPresented: $confirmReplay) {
                        Button("放弃并重练", role: .destructive, action: replay)
                    } message: { Text("本轮完成量尚未保存。可以先保存记录，再开始下一轮。") }
                    if session.recorded {
                        Button("查看记录") {
                            settings.centerSection = .history
                            openWindow(id: "launcher")
                        }.buttonStyle(.borderedProminent)
                    } else {
                        Button("保存记录") { settings.journal.record(session, counts: counts) }
                            .disabled(!valid).buttonStyle(.borderedProminent)
                    }
                }
                .controlSize(compact ? .regular : .large)
                .tint(StudioPalette(scheme).accent)
            }
            .frame(maxWidth: 420, maxHeight: .infinity)
            .padding(compact ? 12 : 24)
        }
    }
}
