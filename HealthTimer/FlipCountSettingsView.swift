//
//  FlipCountSettingsView.swift
//  HealthTimer
//

import SwiftUI

struct FlipCountSettingsView: View {
    let settings: FlipCountSettings
    let original: ExerciseTemplate
    let creating: Bool
    let trainingActive: Bool
    let onTrainingSaved: () -> Void
    @State private var draft: ExerciseTemplate
    @State private var choosingIdentity: Bool
    @State private var showingIconPicker = false
    @State private var confirmSave = false
    @State private var repetitions: ExerciseTemplate?
    @State private var timed: ExerciseStage?
    @State private var preview = FlipCountSession()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    init(settings: FlipCountSettings, exercise: ExerciseTemplate, creating: Bool = false,
         trainingActive: Bool = false, onTrainingSaved: @escaping () -> Void) {
        self.settings = settings
        original = exercise
        self.creating = creating
        self.trainingActive = trainingActive
        self.onTrainingSaved = onTrainingSaved
        _draft = State(initialValue: exercise)
        _choosingIdentity = State(initialValue: creating)
    }

    private var trainingChanged: Bool {
        !draft.sameTiming(as: original)
    }

    private var validationMessage: String? {
        if !creating && settings.exercise(id: original.id) != original {
            return "该动作已在其他窗口更改，请取消后重新打开。"
        }
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return "请填写动作名称" }
        if settings.nameInUse(name, excluding: draft.id) { return "已有同名动作，请换一个名称" }
        if choosingIdentity { return nil }
        if !draft.stages.allSatisfy(\.isValid) { return "请填写阶段名称，时长需为 0.5–999 秒，按 0.5 秒递增" }
        if !draft.isValid { return "次数为 1–999，组数为 1–99，准备与休息为 0–999 秒" }
        return nil
    }

    var body: some View {
        VStack(spacing: 16) {
            if choosingIdentity {
                identityEditor
            } else {
                exerciseEditor
            }

            if let message = validationMessage, !choosingIdentity || !draft.name.isEmpty {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            Divider()
            HStack {
                if creating && !choosingIdentity {
                    Button("上一步") {
                        choosingIdentity = true
                    }
                }
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(choosingIdentity ? "下一步" : creating ? "保存并打开" : "保存") {
                    if choosingIdentity { choosingIdentity = false }
                    else if trainingActive && trainingChanged { confirmSave = true }
                    else { save() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(validationMessage != nil)
                .confirmationDialog("保存修改并重置本轮训练？", isPresented: $confirmSave) {
                    Button("保存并重置", role: .destructive, action: save)
                } message: { Text("训练节奏已更改，保存后将从第 1 组重新开始。") }
            }
        }
        .padding(22)
        .frame(width: 526)
        .tint(StudioPalette(scheme).accent)
        .preferredColorScheme(settings.options.theme.colorScheme)
        .onChange(of: draft) { _, _ in preview.reset() }
        .onDisappear { preview.reset() }
    }

    private var identityEditor: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("添加动作").font(.title2.weight(.semibold))
            HStack(spacing: 14) {
                Image(systemName: draft.icon.rawValue)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(draft.icon.tint)
                    .frame(width: 68, height: 68)
                    .background(draft.icon.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 6) {
                    Text("动作名称").font(.headline)
                    TextField("例如硬拉", text: $draft.name).controlSize(.large)
                }
            }
            Divider()
            Text("动作图标").font(.headline)
            ExerciseIconPicker(selection: $draft.icon)
        }
    }

    private var exerciseEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    showingIconPicker = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: draft.icon.rawValue).foregroundStyle(draft.icon.tint)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                }
                .help("更换功能图标")
                .accessibilityLabel("更换功能图标，当前为\(draft.icon.title)")
                .popover(isPresented: $showingIconPicker) {
                    ExerciseIconPicker(selection: $draft.icon)
                        .frame(width: 350)
                        .padding(16)
                }
                TextField("动作名称", text: $draft.name).frame(width: 150)
                Spacer()
                if draft.isValid {
                    Text("预计用时 \(draft.totalDuration.clockText)")
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Picker("训练方式", selection: Binding(get: { draft.mode }, set: changeMode)) {
                ForEach(ExerciseMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented)
            Divider()
            if draft.isTimed {
                HStack {
                    Text(draft.mode == .interval ? "每轮训练" : "每组保持")
                    Spacer()
                    ForEach([20, 30, 45, 60], id: \.self) { value in
                        Button("\(value)") { draft.stages[0].seconds = Double(value) }
                    }
                    TextField("时长", value: $draft.stages[0].seconds, format: .number.grouping(.never))
                        .multilineTextAlignment(.trailing).frame(width: 56)
                    Stepper("时长", value: $draft.stages[0].seconds, in: ExerciseStage.durationRange, step: ExerciseStage.step)
                        .labelsHidden()
                    Text("秒")
                }
            } else {
                stagesEditor
                HStack {
                    Text("每组次数")
                    Spacer()
                    ForEach([8, 10, 12, 15], id: \.self) { value in
                        Button("\(value)") { draft.repsPerSet = value }
                    }
                    parameter("", value: $draft.repsPerSet, range: 1...999).frame(width: 84)
                    Text("次")
                }
            }
            HStack {
                Text(draft.mode == .interval ? "总轮数" : "总组数")
                Spacer()
                ForEach([1, 3, 4, 5], id: \.self) { value in
                    Button("\(value)") { draft.totalSets = value }
                }
                parameter("", value: $draft.totalSets, range: 1...99).frame(width: 84)
                Text(draft.mode == .interval ? "轮" : "组")
            }
            timeRow("准备", value: $draft.preparationSeconds, choices: [0, 3, 5, 10])
            timeRow(draft.mode == .interval ? "轮间休息" : "组间休息", value: $draft.restSeconds, choices: [0, 15, 30, 60])
            if trainingActive && trainingChanged {
                Text("保存动作修改后，本轮训练将重置。").foregroundStyle(.secondary)
            } else if settings.sessions[draft.id]?.isActive == true && trainingChanged {
                Text("正在训练的窗口会保留原节奏，新参数下次开始时生效。").foregroundStyle(.secondary)
            } else {
                Text("阶段时长以 0.5 秒为单位。准备或休息设为 0 秒可跳过。")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private func stageRow(_ stage: Binding<ExerciseStage>, index: Int) -> some View {
        HStack(spacing: 8) {
            Text("\(index + 1)").monospacedDigit().foregroundStyle(.secondary).frame(minWidth: 16)
            TextField("阶段名称", text: stage.name)
            TextField("秒", value: stage.seconds, format: .number.grouping(.never))
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 58)
                .accessibilityLabel("阶段 \(index + 1) 的秒数")
            Stepper("时长", value: stage.seconds, in: ExerciseStage.durationRange, step: ExerciseStage.step)
                .labelsHidden()
            Text("秒").foregroundStyle(.secondary)
            Button("上移", systemImage: "arrow.up") { draft.stages.swapAt(index, index - 1) }
                .disabled(index == 0)
                .help("上移")
            Button("下移", systemImage: "arrow.down") { draft.stages.swapAt(index, index + 1) }
                .disabled(index == draft.stages.count - 1)
                .help("下移")
            Button("删除阶段", systemImage: "minus.circle") { draft.stages.remove(at: index) }
                .disabled(draft.stages.count == 1)
                .help("删除阶段")
        }
        .labelStyle(.iconOnly)
    }

    private func timeRow(_ title: String, value: Binding<Int>, choices: [Int]) -> some View {
        HStack {
            Text(title)
            Spacer()
            ForEach(choices, id: \.self) { seconds in
                Button("\(seconds)") { value.wrappedValue = seconds }.help("\(title) \(seconds) 秒")
            }
            parameter("", value: value, range: 0...999).frame(width: 84).accessibilityLabel(title)
            Text("秒")
        }
    }

    private func parameter(_ label: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 6) {
            Text(label)
            Spacer(minLength: 0)
            TextField(label, value: value, format: .number.grouping(.never))
                .frame(width: 56)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
            Stepper(label, value: value, in: range).labelsHidden()
        }
    }

    private var stagesEditor: some View {
        VStack(spacing: 10) {
            HStack {
                Text("动作阶段").font(.headline)
                if draft.isValid {
                    Text("每次 \(draft.repDuration.lengthText)").foregroundStyle(.secondary)
                }
                Spacer()
                Button(preview.running ? "停止预览" : "预览一次", systemImage: preview.running ? "stop.fill" : "play.fill") {
                    if preview.running { preview.reset(); return }
                    var sample = draft
                    sample.totalSets = 1
                    sample.repsPerSet = 1
                    sample.preparationSeconds = 0
                    preview.start(sample)
                }
                .disabled(!draft.isValid)
                Button("添加阶段", systemImage: "plus") {
                    draft.stages.append(ExerciseStage(name: "", seconds: 1))
                }
            }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach($draft.stages) { $stage in
                            if let index = draft.stages.firstIndex(where: { $0.id == stage.id }) {
                                stageRow($stage, index: index).id(stage.id)
                            }
                        }
                    }
                    .padding(4)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(146, CGFloat(draft.stages.count) * 36 + 6))
                .onChange(of: draft.stages.count) { old, new in
                    if new > old, let last = draft.stages.last { scroll.scrollTo(last.id) }
                }
            }
            if draft.stages.allSatisfy(\.isValid) {
                StageTimeline(stages: draft.stages, index: preview.running ? preview.stageIndex : 0,
                              progress: preview.stageProgress, accent: StudioPalette(scheme).accent, compact: true)
            }
            Divider()
        }
    }

    private func changeMode(_ mode: ExerciseMode) {
        guard draft.mode != mode else { return }
        if mode == .repetitions {
            timed = draft.stages[0]
            draft.stages = repetitions?.stages ?? [ExerciseStage(name: "动作", seconds: 1)]
            draft.repsPerSet = repetitions?.repsPerSet ?? 10
        } else {
            if !draft.isTimed {
                repetitions = draft
                draft.stages = [timed ?? ExerciseStage(name: "保持", seconds: mode == .hold ? 45 : 20)]
                draft.repsPerSet = 1
            }
            draft.stages[0].name = mode == .hold ? "保持" : "训练"
        }
        draft.mode = mode
    }

    private func save() {
        guard validationMessage == nil else { return }
        if creating || draft != original {
            guard settings.save(draft) else { return }
            if creating || trainingChanged { onTrainingSaved() }
        }
        dismiss()
    }
}
