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
    @State private var initialAppearance: FlipDisplaySettings
    @State private var draft: ExerciseTemplate
    @State private var appearance: FlipDisplaySettings
    @State private var choosingIdentity: Bool
    @State private var showingIconPicker = false
    @State private var showingAppearance = false
    @Environment(\.dismiss) private var dismiss

    init(settings: FlipCountSettings, exercise: ExerciseTemplate, creating: Bool = false,
         trainingActive: Bool = false, onTrainingSaved: @escaping () -> Void) {
        self.settings = settings
        original = exercise
        self.creating = creating
        self.trainingActive = trainingActive
        self.onTrainingSaved = onTrainingSaved
        let initial = FlipDisplaySettings(from: settings.appearance)
        _initialAppearance = State(initialValue: initial)
        _draft = State(initialValue: exercise)
        _appearance = State(initialValue: initial)
        _choosingIdentity = State(initialValue: creating)
    }

    private var trainingChanged: Bool {
        draft.stages != original.stages || draft.repsPerSet != original.repsPerSet
            || draft.totalSets != original.totalSets || draft.restSeconds != original.restSeconds
            || draft.preparationSeconds != original.preparationSeconds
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
                Picker("设置类别", selection: $showingAppearance) {
                    Text("动作设置").tag(false)
                    Text("外观").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 230)

                if showingAppearance { appearanceEditor } else { exerciseEditor }
            }

            if let message = validationMessage, !choosingIdentity || !draft.name.isEmpty {
                Text(message).font(.callout).foregroundStyle(.red)
            }
            Divider()
            HStack {
                if creating && !choosingIdentity {
                    Button("上一步") {
                        showingAppearance = false
                        choosingIdentity = true
                    }
                }
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(choosingIdentity ? "下一步" : creating ? "保存并打开" : "保存") {
                    if choosingIdentity { choosingIdentity = false }
                    else { save() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(validationMessage != nil)
            }
        }
        .padding(22)
        .frame(width: 510)
    }

    private var identityEditor: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("添加功能").font(.title2.weight(.semibold))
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
            Text("功能图标").font(.headline)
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
                    Text("每次 \(draft.repDuration.secondsLabel) · 每组 \(draft.setDuration.secondsLabel)")
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            Divider()
            HStack {
                Text("动作阶段").font(.headline)
                Text("每次按顺序执行").font(.caption).foregroundStyle(.secondary)
                Spacer()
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
                .frame(height: min(200, CGFloat(draft.stages.count) * 40))
                .onChange(of: draft.stages.count) { old, new in
                    if new > old, let id = draft.stages.last?.id { scroll.scrollTo(id, anchor: .bottom) }
                }
            }
            Divider()
            Grid(horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    parameter("每组次数", value: $draft.repsPerSet, range: 1...999)
                    parameter("总组数", value: $draft.totalSets, range: 1...99)
                }
                GridRow {
                    parameter("准备（秒）", value: $draft.preparationSeconds, range: 0...999)
                    parameter("组间休息（秒）", value: $draft.restSeconds, range: 0...999)
                }
            }
            if trainingActive && trainingChanged {
                Text("保存动作修改后，本轮训练将重置。").foregroundStyle(.secondary)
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

    private var appearanceEditor: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExerciseReadout(exercise: draft.isValid ? draft : original,
                            session: FlipCountSession(), appearance: appearance)
                .padding(16)
                .frame(height: 180)
                .background(appearance.backgroundColor, in: RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 32) {
                ColorPicker("背景色", selection: $appearance.backgroundColor)
                ColorPicker("数字与文字", selection: $appearance.foregroundColor)
            }
            HStack {
                Text("数字大小")
                Slider(value: $appearance.fontSize, in: ClockLayout.fontSizeRange, step: 1)
                Text("\(Int(appearance.fontSize))").monospacedDigit().frame(width: 36)
            }
            Text("所有动作共用此外观，计时器的外观保持独立。")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private func save() {
        guard validationMessage == nil else { return }
        if creating || draft != original {
            guard settings.save(draft) else { return }
            if creating || trainingChanged { onTrainingSaved() }
        }
        // 只写入本窗口实际调整的外观，保留其他窗口同时修改的设置。
        if appearance.backgroundColor != initialAppearance.backgroundColor {
            settings.appearance.backgroundColor = appearance.backgroundColor
        }
        if appearance.foregroundColor != initialAppearance.foregroundColor {
            settings.appearance.foregroundColor = appearance.foregroundColor
        }
        if appearance.fontSize != initialAppearance.fontSize {
            settings.appearance.fontSize = appearance.fontSize
        }
        dismiss()
    }
}
