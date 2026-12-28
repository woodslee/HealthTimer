//
//  FlipCountSettings.swift
//  HealthTimer
//

import Foundation
import Observation

enum ExerciseIcon: String, CaseIterable {
    case dumbbell = "dumbbell.fill"
    case strength = "figure.strengthtraining.traditional"
    case core = "figure.core.training"
    case functional = "figure.strengthtraining.functional"
    case running = "figure.run"
    case walking = "figure.walk"
    case cycling = "figure.indoor.cycle"
    case rowing = "figure.rower"
    case yoga = "figure.yoga"
    case stretching = "figure.flexibility"
    case heart = "heart.fill"
    case count = "number"

    static func suggested(for name: String) -> Self {
        if name.contains("深蹲") { return .strength }
        if name.contains("俯卧撑") { return .core }
        if name.contains("计数") { return .count }
        if name.contains("硬拉") || name.contains("哑铃") { return .dumbbell }
        return .functional
    }
}

struct ExerciseStage: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var seconds: Double

    static let durationRange = 0.5...999.0
    static let step = 0.5

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && Self.durationRange.contains(seconds) && seconds.truncatingRemainder(dividingBy: Self.step) == 0
    }
}

enum ExerciseMode: String, Codable, CaseIterable {
    case repetitions = "按次数", hold = "按时间", interval = "间歇"
}

struct ExerciseTemplate: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var stages: [ExerciseStage]
    // 旧动作没有图标字段，未知的符号也不应使整个动作库解码失败。
    var symbolName: String?
    var repsPerSet = 10
    var totalSets = 3
    var preparationSeconds = 3
    var restSeconds = 30
    // v1、v2 动作没有模式字段。
    var trainingMode: ExerciseMode?
    var mode: ExerciseMode {
        get { trainingMode ?? .repetitions }
        set { trainingMode = newValue == .repetitions ? nil : newValue }
    }
    var isTimed: Bool { mode != .repetitions }
    var totalDuration: Double {
        Double(preparationSeconds + (totalSets - 1) * restSeconds) + setDuration * Double(totalSets)
    }
    var summary: String {
        if isTimed { return "\(totalSets) \(mode == .interval ? "轮" : "组") × \(repDuration.lengthText)" }
        return "\(totalSets) 组 × \(repsPerSet) 次"
    }

    func sameTiming(as other: Self) -> Bool {
        mode == other.mode && stages == other.stages && repsPerSet == other.repsPerSet
            && totalSets == other.totalSets && preparationSeconds == other.preparationSeconds
            && restSeconds == other.restSeconds
    }

    var icon: ExerciseIcon {
        get { symbolName.flatMap(ExerciseIcon.init(rawValue:)) ?? .suggested(for: name) }
        set { symbolName = newValue.rawValue }
    }

    var repDuration: Double { stages.reduce(0) { $0 + $1.seconds } }
    var setDuration: Double { Double(repsPerSet) * repDuration }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !stages.isEmpty && stages.allSatisfy(\.isValid)
            && (!isTimed || (stages.count == 1 && repsPerSet == 1))
            && Set(stages.map(\.id)).count == stages.count
            && (1...999).contains(repsPerSet) && (1...99).contains(totalSets)
            && (0...999).contains(preparationSeconds) && (0...999).contains(restSeconds)
    }

    static func newExercise() -> Self {
        Self(name: "", stages: [ExerciseStage(name: "动作", seconds: 1)], symbolName: ExerciseIcon.dumbbell.rawValue)
    }

    static var timedPresets: [Self] {
        [
            Self(name: "平板支撑", stages: [ExerciseStage(name: "保持", seconds: 45)],
                 symbolName: ExerciseIcon.core.rawValue, repsPerSet: 1, restSeconds: 20, trainingMode: .hold),
            Self(name: "间歇训练", stages: [ExerciseStage(name: "训练", seconds: 20)],
                 symbolName: ExerciseIcon.running.rawValue, repsPerSet: 1, totalSets: 6,
                 restSeconds: 10, trainingMode: .interval),
        ]
    }

    static var presets: [Self] {
        [
            Self(name: "深蹲", stages: [
                ExerciseStage(name: "下蹲", seconds: 3),
                ExerciseStage(name: "底部停留", seconds: 1),
                ExerciseStage(name: "起身", seconds: 2),
            ]),
            Self(name: "俯卧撑", stages: [
                ExerciseStage(name: "下降", seconds: 2),
                ExerciseStage(name: "推起", seconds: 1),
            ]),
            Self(name: "哑铃弯举", stages: [
                ExerciseStage(name: "弯举", seconds: 1),
                ExerciseStage(name: "顶端停留", seconds: 0.5),
                ExerciseStage(name: "下放", seconds: 3),
            ]),
        ]
    }
}

@MainActor
@Observable
final class FlipCountSettings {
    enum CenterSection: String, CaseIterable {
        case exercises = "动作", plans = "计划", history = "记录"
    }
    var centerSection = CenterSection.exercises

    private struct Library: Codable {
        var exercises: [ExerciseTemplate]
        var plans: [TrainingPlan]
        var pinned: Set<UUID>
    }

    private static let libraryKey = "count.library.v3"
    private let defaults: UserDefaults
    private(set) var exercises: [ExerciseTemplate]
    private(set) var plans: [TrainingPlan]
    private(set) var pinned: Set<UUID>
    private(set) var sessions: [UUID: FlipCountSession] = [:]
    var recoveryNotice: String?
    let appearance: FlipClockSettings
    let clock: FlipClockSettings
    let journal: TrainingJournal
    let options: StudioOptions

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        clock = FlipClockSettings(defaults: defaults)
        appearance = FlipClockSettings(scope: .counter, defaults: defaults)
        options = StudioOptions(defaults: defaults)
        journal = TrainingJournal(defaults: defaults)

        let existing = defaults.data(forKey: Self.libraryKey)
        let data = existing ?? defaults.data(forKey: "count.library.v2") ?? defaults.data(forKey: "count.library.v1")
        var damaged = false
        var saved = data.flatMap { Self.read($0, damaged: &damaged) }
        if data != nil && (saved == nil || damaged) {
            if let data { defaults.set(data, forKey: Self.libraryKey + ".quarantine") }
            if saved == nil, let backup = defaults.data(forKey: Self.libraryKey + ".backup") {
                saved = Self.read(backup, damaged: &damaged)
            }
            recoveryNotice = "发现异常数据，已隔离原始副本。恢复了 \(saved?.exercises.count ?? 0) 个动作。"
        }
        let loaded = saved?.exercises ?? Self.initialExercises(defaults: defaults)
        exercises = loaded
        plans = saved?.plans ?? TrainingPlan.examples(in: loaded)
        pinned = saved?.pinned ?? []
        if existing == nil {
            // 首次分配后固定图标，后续改名不会改变用户选择。
            for index in exercises.indices {
                exercises[index].symbolName = exercises[index].icon.rawValue
            }
            persist()
        }
        for id in exercises.map(\.id) + plans.map(\.id) {
            if let snapshot = journal.snapshot(id: id) {
                session(for: id).restore(snapshot)
            }
        }
    }

    // 独立解码，单条异常不能让整个动作库回到初始状态。空数组表示用户主动清空。
    private static func read(_ data: Data, damaged: inout Bool) -> Library? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = object["exercises"] as? [Any] else { return nil }
        func decode<T: Decodable>(_ value: Any) -> T? {
            guard let bytes = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed) else { return nil }
            return try? JSONDecoder().decode(T.self, from: bytes)
        }
        var ids: Set<UUID> = []
        let items = rows.compactMap { row -> ExerciseTemplate? in
            guard let item: ExerciseTemplate = decode(row), item.isValid, ids.insert(item.id).inserted else { return nil }
            return item
        }
        guard !items.isEmpty || rows.isEmpty else { return nil }
        let planRows = object["plans"] as? [Any] ?? []
        let plans = planRows.compactMap { row -> TrainingPlan? in
            guard let plan: TrainingPlan = decode(row), plan.isValid(in: items), ids.insert(plan.id).inserted else { return nil }
            return plan
        }
        if items.count != rows.count || plans.count != planRows.count { damaged = true }
        let pins: Set<UUID> = decode(object["pinned"] ?? []) ?? []
        return Library(exercises: items, plans: plans, pinned: pins.intersection(items.map(\.id)))
    }

    func session(for id: UUID) -> FlipCountSession {
        if let existing = sessions[id] { return existing }
        let created = FlipCountSession()
        created.onCheckpoint = { [weak self] snapshot in
            self?.journal.checkpoint(snapshot, for: id)
        }
        sessions[id] = created
        return created
    }

    func discardProgress(for id: UUID, runID: UUID) {
        // 确认框打开期间，另一个窗口可能已经保存结果或开始了新一轮。
        guard let session = sessions[id], session.runID == runID, !session.recorded else { return }
        session.reset()
    }

    func workout(id: UUID) -> Workout? {
        if let exercise = exercise(id: id) { return Workout(exercise) }
        return plans.first { $0.id == id }?.workout(in: exercises)
    }

    // 时钟共享一个位置，动作和计划按各自的固定 ID 保存，改名后仍然有效。
    private func windowKey(_ workoutID: UUID?) -> String {
        "studio.window." + (workoutID?.uuidString ?? "clock")
    }

    func windowPlacement(for workoutID: UUID?) -> WindowPlacement {
        guard let data = defaults.data(forKey: windowKey(workoutID)),
              let saved = try? JSONDecoder().decode(WindowPlacement.self, from: data) else {
            return WindowPlacement()
        }
        return saved
    }

    func saveWindowPlacement(_ placement: WindowPlacement, for workoutID: UUID?) {
        if let workoutID, workout(id: workoutID) == nil { return }
        guard let data = try? JSONEncoder().encode(placement) else { return }
        defaults.set(data, forKey: windowKey(workoutID))
    }

    func togglePin(_ id: UUID) {
        if !pinned.insert(id).inserted { pinned.remove(id) }
        persist()
    }

    @discardableResult
    func savePlan(_ draft: TrainingPlan) -> Bool {
        var plan = draft
        plan.name = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard plan.isValid(in: exercises), exercise(id: plan.id) == nil,
              !plans.contains(where: { $0.id != plan.id && $0.name == plan.name }) else { return false }
        if let index = plans.firstIndex(where: { $0.id == plan.id }) { plans[index] = plan }
        else { plans.append(plan) }
        persist()
        return true
    }

    func exercise(id: UUID) -> ExerciseTemplate? {
        exercises.first { $0.id == id }
    }

    func nameInUse(_ name: String, excluding id: UUID) -> Bool {
        exercises.contains { $0.id != id && $0.name == name }
    }

    @discardableResult
    func save(_ draft: ExerciseTemplate) -> Bool {
        var exercise = draft
        exercise.name = exercise.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard exercise.isValid, !plans.contains(where: { $0.id == exercise.id }),
              !nameInUse(exercise.name, excluding: exercise.id) else { return false }
        exercise.symbolName = exercise.icon.rawValue
        for index in exercise.stages.indices {
            exercise.stages[index].name = exercise.stages[index].name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let index = exercises.firstIndex(where: { $0.id == exercise.id }) {
            exercises[index] = exercise
        } else {
            exercises.append(exercise)
        }
        persist()
        return true
    }

    func duplicateDraft(of exercise: ExerciseTemplate) -> ExerciseTemplate {
        var copy = exercise
        copy.id = UUID()
        copy.stages = exercise.stages.map { ExerciseStage(name: $0.name, seconds: $0.seconds) }
        let base = exercise.name + " 副本"
        copy.name = base
        var suffix = 2
        while nameInUse(copy.name, excluding: copy.id) {
            copy.name = "\(base) \(suffix)"
            suffix += 1
        }
        return copy
    }

    func move(_ id: UUID, to target: UUID) {
        guard id != target,
              let source = exercises.firstIndex(where: { $0.id == id }),
              let destination = exercises.firstIndex(where: { $0.id == target }) else { return }
        let moved = exercises.remove(at: source)
        exercises.insert(moved, at: destination)
        persist()
    }

    func delete(_ id: UUID) {
        guard !plans.contains(where: { $0.exerciseIDs.contains(id) }) else { return }
        sessions.removeValue(forKey: id)?.reset()
        plans.removeAll { $0.id == id }
        pinned.remove(id)
        exercises.removeAll { $0.id == id }
        defaults.removeObject(forKey: windowKey(id))
        persist()
    }

    private func persist() {
        let library = Library(exercises: exercises, plans: plans, pinned: pinned)
        guard let data = try? JSONEncoder().encode(library) else { return }
        if let previous = defaults.data(forKey: Self.libraryKey),
           previous != defaults.data(forKey: Self.libraryKey + ".quarantine") {
            defaults.set(previous, forKey: Self.libraryKey + ".backup")
        }
        defaults.set(data, forKey: Self.libraryKey)
    }

    private static func initialExercises(defaults: UserDefaults) -> [ExerciseTemplate] {
        let legacyKeys = ["count.countInterval", "count.repsPerSet", "count.totalSets", "count.restSeconds"]
        let hasLegacy = legacyKeys.contains { defaults.object(forKey: $0) != nil }
        let interval = defaults.double(forKey: "count.countInterval")
        let reps = defaults.integer(forKey: "count.repsPerSet")
        let sets = defaults.integer(forKey: "count.totalSets")
        let rest = defaults.integer(forKey: "count.restSeconds")
        var stage = ExerciseStage(name: "动作", seconds: interval)
        if !stage.isValid { stage.seconds = 1 }
        var basic = ExerciseTemplate(name: "普通计数", stages: [stage])
        if (1...999).contains(reps) { basic.repsPerSet = reps }
        if (1...99).contains(sets) { basic.totalSets = sets }
        if (1...999).contains(rest) { basic.restSeconds = rest }
        // 旧版开始前的准备时间与组间休息共用一个值。
        if hasLegacy { basic.preparationSeconds = basic.restSeconds }
        if hasLegacy { return [basic] + ExerciseTemplate.presets }
        basic.name = "自由计数"
        return ExerciseTemplate.presets + ExerciseTemplate.timedPresets.prefix(1) + [basic] + ExerciseTemplate.timedPresets.suffix(1)
    }
}
