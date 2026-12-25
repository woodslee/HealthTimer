import SwiftUI

struct PlanEditor: View {
    let settings: FlipCountSettings
    @State private var draft: TrainingPlan
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    init(settings: FlipCountSettings, plan: TrainingPlan) {
        self.settings = settings
        _draft = State(initialValue: plan)
    }

    private var available: [ExerciseTemplate] { settings.exercises.filter { !draft.exerciseIDs.contains($0.id) } }
    private var duplicate: Bool {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return settings.plans.contains { $0.id != draft.id && $0.name == name }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(settings.plans.contains { $0.id == draft.id } ? "编辑计划" : "新建计划").font(.title2.bold())
            TextField("计划名称", text: $draft.name).controlSize(.large)
            HStack {
                Text("训练顺序").font(.headline)
                Spacer()
                Menu("添加动作") {
                    ForEach(available) { item in
                        Button(item.name) { draft.exerciseIDs.append(item.id) }
                    }
                }
                .disabled(available.isEmpty).fixedSize()
            }
            ScrollView {
                if draft.exerciseIDs.isEmpty {
                    ContentUnavailableView(settings.exercises.isEmpty ? "请先创建动作" : "添加要练习的动作",
                                           systemImage: "list.number").padding(.top, 48)
                }
                ForEach(Array(draft.exerciseIDs.enumerated()), id: \.element) { index, id in
                    if let item = settings.exercise(id: id) {
                        HStack(spacing: 10) {
                            Text("\(index + 1)").monospacedDigit().foregroundStyle(.secondary)
                            Image(systemName: item.icon.rawValue).foregroundStyle(item.icon.tint)
                            Text(item.name).lineLimit(1)
                            Spacer()
                            Text(item.summary).foregroundStyle(.secondary)
                            Button("上移", systemImage: "arrow.up") { draft.exerciseIDs.swapAt(index, index - 1) }
                                .disabled(index == 0)
                            Button("下移", systemImage: "arrow.down") { draft.exerciseIDs.swapAt(index, index + 1) }
                                .disabled(index == draft.exerciseIDs.count - 1)
                            Button("移除", systemImage: "minus.circle") { draft.exerciseIDs.remove(at: index) }
                        }
                        .labelStyle(.iconOnly)
                        .padding(10).background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .frame(height: 210)
            HStack {
                Text("动作间休息")
                TextField("秒", value: $draft.gap, format: .number.grouping(.never)).frame(width: 60)
                Stepper("秒", value: $draft.gap, in: 0...999).labelsHidden()
                Text("秒")
                Spacer()
                if let plan = draft.workout(in: settings.exercises) {
                    Text("预计 \(plan.duration.clockText)").monospacedDigit().fontWeight(.medium)
                }
            }
            if duplicate { Text("已有同名计划，请换一个名称。").foregroundStyle(.red) }
            else if !(0...999).contains(draft.gap) { Text("动作间休息需为 0–999 秒。").foregroundStyle(.red) }
            else { Text("仅在第一个动作前准备一次。修改将在下次开始时生效。").foregroundStyle(.secondary) }
            Divider()
            HStack {
                Spacer()
                Button("取消", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存计划") { if settings.savePlan(draft) { dismiss() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.isValid(in: settings.exercises) || duplicate)
            }
        }
        .tint(StudioPalette(scheme).accent)
        .padding(24)
        .frame(width: 520)
    }
}
