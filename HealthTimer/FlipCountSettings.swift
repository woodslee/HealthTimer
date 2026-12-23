//
//  FlipCountSettings.swift
//  HealthTimer
//

import Foundation
import Observation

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
    var repsPerSet = 10
    var totalSets = 3
    var preparationSeconds = 3
    var restSeconds = 30

    var repDuration: Double { stages.reduce(0) { $0 + $1.seconds } }
    var setDuration: Double { Double(repsPerSet) * repDuration }
    var digitCount: Int { repsPerSet >= 100 ? 3 : 2 }

    func displayString(for rep: Int) -> String {
        String(format: "%0*d", digitCount, rep)
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !stages.isEmpty && stages.allSatisfy(\.isValid)
            && Set(stages.map(\.id)).count == stages.count
            && (1...999).contains(repsPerSet) && (1...99).contains(totalSets)
            && (0...999).contains(preparationSeconds) && (0...999).contains(restSeconds)
    }

    static func newExercise() -> Self {
        Self(name: "", stages: [ExerciseStage(name: "动作", seconds: 1)])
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
        var selectedID: UUID
    }

    private static let libraryKey = "count.library.v1"
    private let defaults: UserDefaults
    private var library: Library
    let appearance: FlipClockSettings

    var exercises: [ExerciseTemplate] { library.exercises }
    var selected: ExerciseTemplate {
        exercises.first { $0.id == library.selectedID } ?? exercises[0]
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = FlipClockSettings(scope: .counter, defaults: defaults)
        if let data = defaults.data(forKey: Self.libraryKey),
           let saved = try? JSONDecoder().decode(Library.self, from: data),
           !saved.exercises.isEmpty, saved.exercises.allSatisfy(\.isValid),
           Set(saved.exercises.map(\.id)).count == saved.exercises.count {
            library = saved
        } else {
            library = Self.initialLibrary(defaults: defaults)
            persist()
        }
    }

    func select(_ id: UUID) {
        guard exercises.contains(where: { $0.id == id }) else { return }
        library.selectedID = id
        persist()
    }

    func save(_ exercise: ExerciseTemplate) {
        guard exercise.isValid else { return }
        if let index = exercises.firstIndex(where: { $0.id == exercise.id }) {
            library.exercises[index] = exercise
        } else {
            library.exercises.append(exercise)
        }
        library.selectedID = exercise.id
        persist()
    }

    func delete(_ id: UUID) {
        guard exercises.count > 1 else { return }
        library.exercises.removeAll { $0.id == id }
        if library.selectedID == id { library.selectedID = exercises[0].id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(library) {
            defaults.set(data, forKey: Self.libraryKey)
        }
    }

    private static func initialLibrary(defaults: UserDefaults) -> Library {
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
        let exercises = ExerciseTemplate.presets + [basic]
        return Library(exercises: exercises, selectedID: hasLegacy ? basic.id : exercises[0].id)
    }
}
