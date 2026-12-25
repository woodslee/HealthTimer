import SwiftUI

struct TrainingSummaryView: View {
    let settings: FlipCountSettings
    let session: FlipCountSession
    let compact: Bool
    @State private var amounts: [String]
    @State private var saveFailed = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    init(settings: FlipCountSettings, session: FlipCountSession, compact: Bool) {
        self.settings = settings
        self.session = session
        self.compact = compact
        _amounts = State(initialValue: session.completed.map(String.init))
    }

    private var counts: [Int] { amounts.map { Int($0) ?? -1 } }
    private var valid: Bool { counts.allSatisfy { (0...99999).contains($0) } && counts.contains { $0 > 0 } }

    var body: some View {
        if let workout = session.workout {
            VStack(spacing: compact ? 9 : 18) {
                Label("训练结束", systemImage: "checkmark.circle.fill")
                    .font(.system(size: compact ? 20 : 28, weight: .bold))
                    .foregroundStyle(StudioPalette(scheme).accent)
                Text("用时 \(session.elapsed.clockText)  ·  确认实际完成量后保存")
                    .foregroundStyle(.secondary)
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                            HStack {
                                Image(systemName: exercise.icon.rawValue).foregroundStyle(exercise.icon.tint)
                                Text(exercise.name).lineLimit(1)
                                Spacer()
                                if amounts.indices.contains(index) {
                                    TextField("完成量", text: $amounts[index]).frame(width: 70)
                                        .multilineTextAlignment(.trailing)
                                        .accessibilityLabel(exercise.name + "实际完成量")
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
                    Button("关闭窗口") { dismiss() }
                        .help("暂不保存，可从训练中心重新确认")
                    Button("保存记录") {
                        if settings.journal.record(session, counts: counts) {
                            dismiss()
                        } else {
                            saveFailed = true
                        }
                    }
                    .disabled(!valid || session.recorded)
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(compact ? .regular : .large)
                .tint(StudioPalette(scheme).accent)
                .alert("未能保存训练记录", isPresented: $saveFailed) {
                    Button("好") {}
                } message: { Text("请检查完成量后重试。") }
            }
            .frame(maxWidth: 420, maxHeight: .infinity)
            .padding(compact ? 12 : 24)
        }
    }
}
