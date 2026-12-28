import Foundation
import Observation

extension TimeInterval {
    var lengthText: String {
        let seconds = formatted(.number.grouping(.never).precision(.fractionLength(0...1)))
        guard self >= 60 else { return seconds + " 秒" }
        let rest = truncatingRemainder(dividingBy: 60)
        return "\(Int(self) / 60) 分" + (rest == 0 ? "" : " " + rest.lengthText)
    }

    var clockText: String {
        let duration = Int(ceil(max(0, self)))
        if duration >= 3600 {
            return String(format: "%d:%02d:%02d", duration / 3600, duration / 60 % 60, duration % 60)
        }
        return String(format: "%02d:%02d", duration / 60, duration % 60)
    }
}

struct TrainingPlan: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var exerciseIDs: [UUID] = []
    var gap = 15

    func isValid(in library: [ExerciseTemplate]) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (0...999).contains(gap) && !exerciseIDs.isEmpty
            && Set(exerciseIDs).count == exerciseIDs.count
            && Set(exerciseIDs).isSubset(of: Set(library.map(\.id)))
    }

    func workout(in library: [ExerciseTemplate]) -> Workout? {
        guard isValid(in: library) else { return nil }
        let lookup = Dictionary(uniqueKeysWithValues: library.map { ($0.id, $0) })
        return Workout(id: id, name: name, exercises: exerciseIDs.compactMap { lookup[$0] }, gap: gap)
    }

    static func examples(in library: [ExerciseTemplate]) -> [Self] {
        let names = ["深蹲", "俯卧撑", "哑铃弯举", "平板支撑"]
        let ids = names.compactMap { name in library.first { $0.name == name }?.id }
        guard ids.count == names.count else { return [] }
        return [Self(name: "全身力量", exerciseIDs: ids, gap: 20),
                Self(name: "徒手训练", exerciseIDs: [ids[0], ids[1], ids[3]])]
    }
}

// 动作与计划共用不可变的训练快照。只在第一个动作前准备一次。
struct Workout: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let exercises: [ExerciseTemplate]
    let gap: Int

    init(id: UUID, name: String, exercises: [ExerciseTemplate], gap: Int) {
        self.id = id
        self.name = name
        self.exercises = exercises
        self.gap = gap
    }

    init(_ exercise: ExerciseTemplate) {
        self.init(id: exercise.id, name: exercise.name, exercises: [exercise], gap: 0)
    }

    var isPlan: Bool { id != exercises.first?.id }
    var isValid: Bool {
        !exercises.isEmpty && exercises.allSatisfy(\.isValid) && (0...999).contains(gap)
            && Set(exercises.map(\.id)).count == exercises.count
    }
    var duration: Double {
        exercises.enumerated().reduce(0) { sum, pair in
            sum + pair.element.totalDuration + (pair.offset == 0 ? 0 : Double(gap - pair.element.preparationSeconds))
        }
    }
}

enum StudioTheme: String, CaseIterable { case light = "浅色", dark = "深色", system = "跟随系统" }
enum StudioLayout: String, CaseIterable, Codable { case normal = "标准", focus = "专注", mini = "迷你" }

@Observable @MainActor
final class StudioOptions {
    private let defaults: UserDefaults
    var theme: StudioTheme { didSet { defaults.set(theme.rawValue, forKey: "studio.theme") } }
    var flip: Bool { didSet { defaults.set(flip, forKey: "studio.flip") } }
    var pulse: Bool { didSet { defaults.set(pulse, forKey: "studio.pulse") } }
    var sound: Bool { didSet { defaults.set(sound, forKey: "studio.sound") } }
    var keepClockAwake: Bool { didSet { defaults.set(keepClockAwake, forKey: "studio.clockAwake") } }
    var customColors: Bool { didSet { defaults.set(customColors, forKey: "studio.custom") } }
    var layout: StudioLayout { didSet { defaults.set(layout.rawValue, forKey: "studio.layout") } }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        theme = StudioTheme(rawValue: defaults.string(forKey: "studio.theme") ?? "") ?? .light
        flip = defaults.object(forKey: "studio.flip") as? Bool ?? true
        pulse = defaults.bool(forKey: "studio.pulse")
        sound = defaults.bool(forKey: "studio.sound")
        customColors = defaults.bool(forKey: "studio.custom")
        keepClockAwake = defaults.bool(forKey: "studio.clockAwake")
        layout = StudioLayout(rawValue: defaults.string(forKey: "studio.layout") ?? "") ?? .normal
    }
}

struct TrainingRecord: Codable, Identifiable {
    struct Item: Codable {
        let name: String
        let timed: Bool
        let interval: Bool?
        let count: Int
    }
    let id: UUID
    let name: String
    let timestamp: Date
    let seconds: Int
    let items: [Item]
    var detail: String {
        items.map { item in
            let prefix = items.count > 1 || item.name != name ? item.name + " " : ""
            let unit = item.interval == true ? "轮" : item.timed ? "组" : "次"
            return "\(prefix)\(item.count) \(unit)"
        }.joined(separator: " · ")
    }
}

@Observable @MainActor
final class TrainingJournal {
    private let defaults: UserDefaults
    private let key = "studio.history.v1"
    private(set) var records: [TrainingRecord] = []
    init(defaults: UserDefaults) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key) {
            if let list = try? JSONDecoder().decode([TrainingRecord].self, from: data) {
                records = list
            } else {
                defaults.set(data, forKey: key + ".quarantine")
            }
        }
    }

    func records(on date: Date, calendar: Calendar = .current) -> [TrainingRecord] {
        records.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }

    @discardableResult
    func record(_ session: FlipCountSession, counts: [Int]) -> Bool {
        guard let workout = session.workout, session.phase == .finished, !session.recorded,
              counts.count == workout.exercises.count, counts.contains(where: { $0 > 0 }),
              counts.allSatisfy({ (0...99999).contains($0) }),
              !records.contains(where: { $0.id == session.runID }) else { return false }
        let entry = TrainingRecord(id: session.runID, name: workout.name, timestamp: Date(),
                                   seconds: Int(ceil(session.elapsed)), items: zip(workout.exercises, counts).map {
            TrainingRecord.Item(name: $0.name, timed: $0.isTimed, interval: $0.mode == .interval, count: $1)
        })
        guard persist([entry] + records) else { return false }
        session.markRecorded(counts: counts)
        return true
    }

    @discardableResult
    func delete(id: UUID) -> Bool {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return false }
        var remaining = records
        remaining.remove(at: index)
        return persist(remaining)
    }

    private func persist(_ list: [TrainingRecord]) -> Bool {
        guard let data = try? JSONEncoder().encode(list) else { return false }
        defaults.set(data, forKey: key)
        records = list
        return true
    }

    func clear() {
        records = []
        defaults.removeObject(forKey: key)
    }

    func checkpoint(_ value: FlipCountSession.Checkpoint?, for id: UUID) {
        let key = "studio.progress." + id.uuidString
        guard let value else { defaults.removeObject(forKey: key); return }
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    func snapshot(id: UUID) -> FlipCountSession.Checkpoint? {
        guard let data = defaults.data(forKey: "studio.progress." + id.uuidString),
              let snapshot = try? JSONDecoder().decode(FlipCountSession.Checkpoint.self, from: data),
              snapshot.workout.id == id,
              !records.contains(where: { $0.id == snapshot.runID }) else { return nil }
        return snapshot
    }
}
