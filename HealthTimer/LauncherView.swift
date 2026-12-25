import SwiftUI

struct LauncherView: View {
    let settings: FlipCountSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme
    @State private var editor: Editor?
    @State private var editingPlan: TrainingPlan?
    @State private var showingSettings = false
    @State private var createdID: UUID?
    @State private var pendingDeletion: Workout?
    @State private var clearHistory = false
    @State private var dropTarget: UUID?

    private var section: FlipCountSettings.CenterSection { settings.centerSection }
    private struct Editor: Identifiable {
        let exercise: ExerciseTemplate
        let creating: Bool
        var id: UUID { exercise.id }
    }

    private var palette: StudioPalette { StudioPalette(scheme) }
    private var orderedExercises: [ExerciseTemplate] {
        settings.exercises.filter { settings.pinned.contains($0.id) }
        + settings.exercises.filter { !settings.pinned.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let notice = settings.recoveryNotice {
                HStack {
                    Text(notice)
                    Spacer()
                    Button("知道了") { settings.recoveryNotice = nil }
                }
                .padding(12).background(.orange.opacity(0.13))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    actions
                    if section == .history { history }
                    else {
                        ForEach(orderedExercises.map(\.id) + settings.plans.map(\.id), id: \.self) { id in
                            if let session = settings.sessions[id], let workout = session.workout, !session.recorded {
                                resumeRow(workout, session: session)
                            }
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 212), spacing: 16)], spacing: 16) {
                            if section == .exercises {
                                ForEach(orderedExercises) { exercise in exerciseTile(exercise) }
                            } else {
                                ForEach(settings.plans) { plan in
                                    if let workout = plan.workout(in: settings.exercises) {
                                        tile(workout)
                                    }
                                }
                            }
                            Button { add() } label: {
                                Label(section == .exercises ? "添加动作" : "新建计划", systemImage: "plus")
                                    .font(.headline).foregroundStyle(palette.accent)
                                    .frame(maxWidth: .infinity, minHeight: section == .plans ? 164 : 120)
                                    .background(palette.accent.opacity(0.04), in: RoundedRectangle(cornerRadius: 17))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 17)
                                            .strokeBorder(palette.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.3, dash: [5, 4]))
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, 18)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(minWidth: 510, minHeight: 356)
        .background(palette.background.ignoresSafeArea())
        .tint(palette.accent)
        .sheet(isPresented: $showingSettings) { StudioSettingsView(settings: settings) }
        .sheet(item: $editor, onDismiss: openCreatedExercise) { item in
            FlipCountSettingsView(settings: settings, exercise: item.exercise, creating: item.creating) {
                if item.creating { createdID = item.id }
            }
        }
        .sheet(item: $editingPlan) { plan in PlanEditor(settings: settings, plan: plan) }
        .alert("删除「\(pendingDeletion?.name ?? "")」？", isPresented: Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        ), presenting: pendingDeletion) { workout in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { settings.delete(workout.id) }
        } message: { _ in
            Text("会关闭对应窗口并清除当前进度。已保存的训练记录不受影响。")
        }
        .alert("清空全部训练记录？", isPresented: $clearHistory) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { settings.journal.clear() }
        } message: { Text("清空后将无法恢复。") }
    }

    private var header: some View {
        HStack {
            Text("训练中心").font(.system(size: 21, weight: .bold))
            Spacer()
            HStack(spacing: 5) {
                StudioButton("翻页时钟", symbol: "clock") { openWindow(id: "timer") }
                ThemeButton(options: settings.options)
                StudioButton("训练设置", symbol: "slider.horizontal.3") { showingSettings = true }
            }
        }
        .overlay {
            @Bindable var model = settings
            Picker("训练中心", selection: $model.centerSection) {
                ForEach(FlipCountSettings.CenterSection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).frame(width: 218)
        }
        .padding(.horizontal, 24).padding(.vertical, 15)
    }

    private var actions: some View {
        HStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let today = settings.journal.records.filter { Calendar.current.isDate($0.timestamp, inSameDayAs: context.date) }
                HStack(spacing: 7) {
                    Image(systemName: "flame.fill").foregroundStyle(palette.accent)
                    Text("今日训练").fontWeight(.medium)
                    Text("\(today.count) 次  ·  \(Double(today.reduce(0) { $0 + $1.seconds }).clockText)")
                        .monospacedDigit().foregroundStyle(.secondary)
                }
                .font(.system(size: 14))
            }
            Spacer()
            if section == .history {
                Button("清空记录", role: .destructive) { clearHistory = true }
                    .disabled(settings.journal.records.isEmpty)
            } else {
                Button(section == .exercises ? "添加动作" : "新建计划", systemImage: "plus", action: add)
                    .buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
    }

    private func resumeRow(_ workout: Workout, session: FlipCountSession) -> some View {
        let current = session.upcomingExercise ?? workout.exercises[0]
        let number = session.upcomingSet ?? session.currentSet
        let unit = current.mode == .interval ? "轮" : "组"
        let title = session.phase == .finished ? "确认记录" : session.isPaused ? "继续训练" : "返回训练"
        return Button { openWindow(id: "exercise", value: workout.id) } label: {
            HStack(spacing: 12) {
                Image(systemName: current.icon.rawValue).font(.title2)
                Text(workout.name).fontWeight(.semibold).lineLimit(1)
                if session.phase != .finished {
                    Text((workout.isPlan ? current.name + " · " : "") + "第 \(number) / \(current.totalSets) \(unit)")
                        .lineLimit(1).foregroundStyle(.secondary)
                }
                Spacer()
                Label(title, systemImage: "arrow.right.circle.fill").fontWeight(.semibold).fixedSize()
            }
            .foregroundStyle(palette.accent)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var history: some View {
        LazyVStack(spacing: 10) {
            if settings.journal.records.isEmpty {
                ContentUnavailableView("还没有训练记录", systemImage: "clock.arrow.circlepath",
                                       description: Text("训练结束后确认完成量并保存，即可在这里查看。"))
                    .padding(.vertical, 60)
            }
            ForEach(settings.journal.records) { record in
                HStack(spacing: 14) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.accent).font(.title2)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(record.name).font(.headline)
                        Text(record.detail).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Text(Double(record.seconds).clockText).monospacedDigit().fontWeight(.semibold)
                        Text(record.timestamp.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(16).background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func add() {
        if section == .plans { editingPlan = TrainingPlan() }
        else { editor = Editor(exercise: .newExercise(), creating: true) }
    }

    private func openCreatedExercise() {
        guard let createdID else { return }
        self.createdID = nil
        openWindow(id: "exercise", value: createdID)
    }

    private func exerciseTile(_ exercise: ExerciseTemplate) -> some View {
        tile(Workout(exercise))
            .draggable(exercise.id.uuidString)
            .overlay {
                if dropTarget == exercise.id {
                    RoundedRectangle(cornerRadius: 17).strokeBorder(palette.accent, lineWidth: 2).allowsHitTesting(false)
                }
            }
            .dropDestination(for: String.self) { values, _ in
                dropTarget = nil
                guard let value = values.first, let id = UUID(uuidString: value),
                      settings.exercise(id: id) != nil, settings.pinned.contains(id) == settings.pinned.contains(exercise.id)
                else { return false }
                settings.move(id, to: exercise.id)
                return true
            } isTargeted: { targeted in
                if targeted { dropTarget = exercise.id }
                else if dropTarget == exercise.id { dropTarget = nil }
            }
    }

    private func tile(_ workout: Workout) -> some View {
        LauncherTile(workout: workout, session: settings.sessions[workout.id], pinned: settings.pinned.contains(workout.id)) {
            openWindow(id: "exercise", value: workout.id)
        } menu: {
            management(workout)
        }
    }

    @ViewBuilder private func management(_ workout: Workout) -> some View {
        let id = workout.id
        if let exercise = settings.exercise(id: id) {
            Button("编辑动作…", systemImage: "slider.horizontal.3") {
                editor = Editor(exercise: exercise, creating: false)
            }
            Button("复制动作…", systemImage: "doc.on.doc") {
                editor = Editor(exercise: settings.duplicateDraft(of: exercise), creating: true)
            }
            let pinned = settings.pinned.contains(id)
            Button(pinned ? "取消置顶" : "置顶", systemImage: pinned ? "pin.slash" : "pin") {
                settings.togglePin(id)
            }
            let group = settings.exercises.filter { settings.pinned.contains($0.id) == pinned }
            if let index = group.firstIndex(where: { $0.id == id }) {
                Divider()
                Button("前移", systemImage: "arrow.left") { settings.move(id, to: group[index - 1].id) }
                    .disabled(index == 0)
                Button("后移", systemImage: "arrow.right") { settings.move(id, to: group[index + 1].id) }
                    .disabled(index == group.count - 1)
            }
        } else {
            Button("编辑计划…", systemImage: "slider.horizontal.3") { editingPlan = settings.plans.first { $0.id == id } }
        }
        Divider()
        if let plan = settings.plans.first(where: { $0.exerciseIDs.contains(id) }) {
            Button("请先从「\(plan.name)」移除此动作") {}.disabled(true)
        } else {
            Button(workout.isPlan ? "删除计划…" : "删除动作…", systemImage: "trash", role: .destructive) {
                pendingDeletion = workout
            }
        }
    }
}

private struct LauncherTile<Actions: View>: View {
    let workout: Workout
    let session: FlipCountSession?
    let pinned: Bool
    let action: () -> Void
    @ViewBuilder let menu: () -> Actions
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false

    private var status: String {
        guard let session else { return "" }
        if session.phase == .finished && !session.recorded { return "待确认" }
        if session.isPaused { return "继续训练" }
        if session.running { return "训练中" }
        return ""
    }

    var body: some View {
        let palette = StudioPalette(scheme)
        let first = workout.exercises[0]
        let tint = workout.isPlan ? palette.rest : first.icon.tint
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Image(systemName: workout.isPlan ? "square.stack.3d.up.fill" : first.icon.rawValue)
                        .font(.system(size: 20, weight: .medium)).foregroundStyle(tint)
                        .frame(width: 39, height: 39).background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                    if pinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    Text(status).foregroundStyle(palette.accent).font(.callout.bold()).padding(.trailing, 25)
                }
                Text(workout.name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                HStack {
                    Text(workout.isPlan ? "\(workout.exercises.count) 个动作" : first.summary).lineLimit(1)
                    Spacer(minLength: 4)
                    Label(workout.duration.clockText, systemImage: "timer").monospacedDigit().fixedSize()
                }
                .font(.callout).foregroundStyle(.secondary)
                if workout.isPlan {
                    Text(workout.exercises.map(\.name).joined(separator: " → "))
                        .lineLimit(2, reservesSpace: true).foregroundStyle(.secondary)
                }
            }
            .padding(17)
            .background(palette.surface, in: shape)
            .overlay(shape.strokeBorder(hovering ? palette.accent.opacity(0.55) : .primary.opacity(0.07)))
            .shadow(color: .black.opacity(hovering ? 0.09 : 0.035), radius: 5, y: 3)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Menu(content: menu) {
                Image(systemName: "ellipsis").font(.headline).frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("管理" + workout.name)
            .padding(14)
        }
        .onHover { hovering = $0 }
        .contextMenu(menuItems: menu)
    }
}
