import SwiftUI

struct LauncherView: View {
    let settings: FlipCountSettings
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme
    @State private var editor: Editor?
    @State private var editingPlan: TrainingPlan?
    @State private var showingSettings = false
    @State private var createdID: UUID?
    @State private var pendingDeletion: Deletion?
    @State private var showToday = true
    @State private var deletionFailed = false
    @State private var clearHistory = false
    @State private var dropTarget: UUID?

    private var section: FlipCountSettings.CenterSection { settings.centerSection }
    private struct Editor: Identifiable {
        let exercise: ExerciseTemplate
        let creating: Bool
        var id: UUID { exercise.id }
    }

    private enum Deletion {
        case workout(Workout)
        case progress(Workout, runID: UUID)
        case record(TrainingRecord)

        var title: String {
            switch self {
            case .workout(let workout): "删除「\(workout.name)」？"
            case .progress(let workout, _): "删除「\(workout.name)」的本轮进度？"
            case .record(let record): "删除「\(record.name)」的这条训练记录？"
            }
        }

        var message: String {
            switch self {
            case .workout:
                return "会关闭对应窗口并清除当前进度。已保存的训练记录不受影响。"
            case .progress:
                return "本轮训练将重置，未保存的进度和完成量将被清除。动作、计划和历史记录都会保留。"
            case .record(let record):
                let date = record.timestamp.formatted(date: .abbreviated, time: .standard)
                return "\(date) · 用时 \(Double(record.seconds).clockText)\n删除后无法恢复。"
            }
        }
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
        .alert(pendingDeletion?.title ?? "", isPresented: Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        ), presenting: pendingDeletion) { target in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                switch target {
                case .workout(let workout): settings.delete(workout.id)
                case .progress(let workout, let runID): settings.discardProgress(for: workout.id, runID: runID)
                case .record(let record): deletionFailed = !settings.journal.delete(id: record.id)
                }
            }
        } message: { target in Text(target.message) }
        .alert("未能删除该条记录", isPresented: $deletionFailed) {
            Button("好") {}
        } message: { Text("请检查记录是否仍在列表中，然后重试。") }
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
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let today = settings.journal.records(on: context.date)
            let canExpand = section != .history && !today.isEmpty
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    let summary = HStack(spacing: 7) {
                        Image(systemName: "flame.fill").foregroundStyle(palette.accent)
                        Text("今日训练").fontWeight(.medium)
                        Text("\(today.count) 次  ·  \(Double(today.reduce(0) { $0 + $1.seconds }).clockText)")
                            .monospacedDigit().foregroundStyle(.secondary)
                    }
                    .font(.system(size: 14))
                    if canExpand {
                        Button { showToday.toggle() } label: {
                            HStack {
                                summary
                                Image(systemName: showToday ? "chevron.up" : "chevron.down")
                                    .font(.caption.bold()).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(showToday ? "收起今日记录" : "展开今日记录")
                    } else {
                        summary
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
                if canExpand && showToday {
                    LazyVStack(spacing: 0) {
                        ForEach(today) { record in
                            if record.id != today.first?.id { Divider().padding(.horizontal, 14) }
                            recordRow(record, compact: true)
                        }
                    }
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    private func resumeRow(_ workout: Workout, session: FlipCountSession) -> some View {
        let current = session.upcomingExercise ?? workout.exercises[0]
        let number = session.upcomingSet ?? session.currentSet
        let unit = current.mode == .interval ? "轮" : "组"
        let title = session.phase == .finished ? "确认记录" : session.isPaused ? "继续训练" : "返回训练"
        return HStack(spacing: 10) {
            Button { openWindow(id: "exercise", value: workout.id) } label: {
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
                .padding(.vertical, 12)
                .foregroundStyle(palette.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            StudioButton("删除「\(workout.name)」的本轮进度", symbol: "trash") {
                pendingDeletion = .progress(workout, runID: session.runID)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.leading, 16).padding(.trailing, 10)
        .background(palette.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }

    private var history: some View {
        LazyVStack(spacing: 10) {
            if settings.journal.records.isEmpty {
                ContentUnavailableView("还没有训练记录", systemImage: "clock.arrow.circlepath",
                                       description: Text("训练结束后确认完成量并保存，即可在这里查看。"))
                    .padding(.vertical, 60)
            }
            ForEach(settings.journal.records) { record in
                recordRow(record, compact: false)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func recordRow(_ record: TrainingRecord, compact: Bool) -> some View {
        let timestamp = record.timestamp.formatted(date: compact ? .omitted : .abbreviated, time: .shortened)
        let duration = Double(record.seconds).clockText
        return HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.accent)
                .font(compact ? .body : .title2)
            if compact {
                Text(record.name).font(.headline).lineLimit(1)
                Text(record.detail).foregroundStyle(.secondary).lineLimit(1).help(record.detail)
                Spacer()
                Text(timestamp).foregroundStyle(.secondary).fixedSize()
                Text(duration).monospacedDigit().fontWeight(.semibold).fixedSize()
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(record.name).font(.headline)
                    Text(record.detail).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Text(duration).monospacedDigit().fontWeight(.semibold)
                    Text(timestamp).font(.caption).foregroundStyle(.secondary)
                }
                .fixedSize()
            }
            StudioButton("删除「\(record.name)」\(timestamp) 的训练记录", symbol: "trash") {
                pendingDeletion = .record(record)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.leading, 16).padding(.trailing, 10)
        .padding(.vertical, compact ? 6 : 14)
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
        if let session = settings.sessions[id], session.phase == .finished, !session.recorded {
            Button("放弃待确认记录…", systemImage: "xmark.circle", role: .destructive) {
                pendingDeletion = .progress(workout, runID: session.runID)
            }
            Divider()
        }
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
                pendingDeletion = .workout(workout)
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
