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

    var icon: ExerciseIcon {
        get { symbolName.flatMap(ExerciseIcon.init(rawValue:)) ?? .suggested(for: name) }
        set { symbolName = newValue.rawValue }
    }

    var repDuration: Double { stages.reduce(0) { $0 + $1.seconds } }
    var setDuration: Double { Double(repsPerSet) * repDuration }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !stages.isEmpty && stages.allSatisfy(\.isValid)
            && Set(stages.map(\.id)).count == stages.count
            && (1...999).contains(repsPerSet) && (1...99).contains(totalSets)
            && (0...999).contains(preparationSeconds) && (0...999).contains(restSeconds)
    }

    static func newExercise() -> Self {
        Self(name: "", stages: [ExerciseStage(name: "动作", seconds: 1)], symbolName: ExerciseIcon.dumbbell.rawValue)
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
    private struct Library: Codable {
        var exercises: [ExerciseTemplate]
    }

    private static let libraryKey = "count.library.v2"
    private let defaults: UserDefaults
    private(set) var exercises: [ExerciseTemplate]
    let appearance: FlipClockSettings

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = FlipClockSettings(scope: .counter, defaults: defaults)

        // v1 的 selectedID 属于旧计数器。新窗口按动作 ID 打开，只迁移动作列表。
        let existing = defaults.data(forKey: Self.libraryKey)
        let data = existing ?? defaults.data(forKey: "count.library.v1")
        if let data, let saved = try? JSONDecoder().decode(Library.self, from: data),
           saved.exercises.allSatisfy(\.isValid),
           Set(saved.exercises.map(\.id)).count == saved.exercises.count {
            exercises = saved.exercises
        } else {
            exercises = Self.initialExercises(defaults: defaults)
        }
        if existing == nil {
            // 首次分配后固定图标，后续改名不会改变用户选择。
            for index in exercises.indices {
                exercises[index].symbolName = exercises[index].icon.rawValue
            }
            persist()
        }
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
        guard exercise.isValid, !nameInUse(exercise.name, excluding: exercise.id) else { return false }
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
        exercises.removeAll { $0.id == id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(Library(exercises: exercises)) {
            defaults.set(data, forKey: Self.libraryKey)
        }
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
        return hasLegacy ? [basic] + ExerciseTemplate.presets : ExerciseTemplate.presets + [basic]
    }
}
