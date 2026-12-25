import Foundation
import Observation

@MainActor @Observable
final class FlipCountSession {
    enum Phase: String, Codable { case idle, preparing, counting, resting, transitioning, finished }

    struct Checkpoint: Codable {
        let runID: UUID
        let workout: Workout
        let phase: Phase
        let index: Int
        let set: Int
        let position: TimeInterval
        let duration: TimeInterval
        let prior: TimeInterval
        let completed: [Int]

        var valid: Bool {
            guard workout.isValid, workout.exercises.indices.contains(index),
                  completed.count == workout.exercises.count,
                  completed.allSatisfy({ (0...99999).contains($0) }),
                  prior >= 0, prior < 1e12, position >= 0, position <= duration,
                  duration < 1e12 else { return false }
            let x = workout.exercises[index]
            guard (1...x.totalSets).contains(set) else { return false }
            switch phase {
            case .idle: return false
            case .preparing: return index == 0 && set == 1 && duration == Double(x.preparationSeconds) && position < duration
            case .counting: return duration == x.setDuration && position < duration
            case .resting: return set < x.totalSets && position < duration
            case .transitioning: return index + 1 < workout.exercises.count && position < duration
            case .finished: return index + 1 == workout.exercises.count && duration == 0
            }
        }
    }

    private(set) var workout: Workout?
    private(set) var runID = UUID()
    private(set) var index = 0
    private(set) var phase: Phase = .idle
    private(set) var currentSet = 1
    private(set) var currentRep = 0
    private(set) var stageIndex = 0
    private(set) var remaining: TimeInterval = 0
    private(set) var isPaused = false
    private(set) var completed: [Int] = []
    private(set) var recorded = false
    private(set) var duration: TimeInterval = 0
    private let now: () -> TimeInterval
    @ObservationIgnored private var anchor: TimeInterval = 0
    @ObservationIgnored private var position: TimeInterval = 0
    @ObservationIgnored private var prior: TimeInterval = 0
    @ObservationIgnored private var lastSave: TimeInterval = 0
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var repLength: Double = 0
    @ObservationIgnored private var stageEnds: [Double] = []
    @ObservationIgnored var onCheckpoint: ((Checkpoint?) -> Void)?

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.now = now
    }

    var exercise: ExerciseTemplate? { workout?.exercises[index] }
    var isActive: Bool { phase != .idle && phase != .finished }
    var running: Bool { isActive && !isPaused }
    var elapsed: Double { prior + position }
    var displayString: String { String(format: "%03d", currentRep) }
    var isRest: Bool { phase == .resting || phase == .transitioning }
    var upcomingSet: Int? {
        switch phase {
        case .preparing, .transitioning: 1
        case .resting: currentSet + 1
        default: nil
        }
    }
    var upcomingExercise: ExerciseTemplate? {
        if phase == .transitioning { return workout?.exercises[index + 1] }
        return exercise
    }
    var stageProgress: Double {
        guard phase == .counting, let exercise else { return 0 }
        return 1 - remaining / exercise.stages[stageIndex].seconds
    }
    var countdownProgress: Double {
        guard duration > 0, upcomingSet != nil else { return 0 }
        return remaining / duration
    }

    func start(_ exercise: ExerciseTemplate) { start(Workout(exercise)) }

    func start(_ workout: Workout) {
        guard workout.isValid else { return }
        reset()
        self.workout = workout
        runID = UUID()
        completed = Array(repeating: 0, count: workout.exercises.count)
        cacheStages()
        let pre = Double(workout.exercises[0].preparationSeconds)
        if pre > 0 { enter(.preparing, seconds: pre) } else { startSet() }
        anchor = now()
        refresh()
        saveProgress()
        startTicker()
    }

    func pause() {
        guard running else { return }
        tick()
        ticker?.cancel()
        isPaused = isActive
        saveProgress()
    }

    func resume() {
        guard isActive, isPaused else { return }
        anchor = now() - position
        isPaused = false
        startTicker()
    }

    func reset() {
        ticker?.cancel()
        ticker = nil
        workout = nil
        index = 0
        phase = .idle
        isPaused = false
        currentSet = 1
        currentRep = 0
        stageIndex = 0
        remaining = 0
        duration = 0
        position = 0
        prior = 0
        completed = []
        recorded = false
        onCheckpoint?(nil)
    }

    func extendRest() {
        guard isRest else { return }
        let previous = (phase, index, currentSet)
        tick()
        guard previous == (phase, index, currentSet) else { return }
        duration += 15
        refresh()
        saveProgress()
    }

    // 提前结束一组只计入已经完整走完的次数；跳过的时间不计入本轮时长。
    func skip() {
        guard isActive else { return }
        let before = (phase, index, currentSet)
        tick()
        guard before == (phase, index, currentSet) else { return }
        advancePhase(skipping: true)
        anchor = now()
        refresh()
        saveProgress()
    }

    func markRecorded(counts: [Int]) {
        guard phase == .finished else { return }
        completed = counts
        recorded = true
        onCheckpoint?(nil)
    }

    func saveProgress() {
        guard let workout, !recorded else { return }
        lastSave = now()
        onCheckpoint?(Checkpoint(runID: runID, workout: workout, phase: phase, index: index,
                                 set: currentSet, position: position, duration: duration,
                                 prior: prior, completed: completed))
    }

    func restore(_ value: Checkpoint) {
        guard value.valid else { return }
        ticker?.cancel()
        workout = value.workout
        runID = value.runID
        phase = value.phase
        index = value.index
        currentSet = value.set
        position = value.position
        duration = value.duration
        prior = value.prior
        completed = value.completed
        recorded = false
        isPaused = isActive
        cacheStages()
        refresh()
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let delay = self?.nextRefresh else { return }
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.tick()
            }
        }
    }

    private var nextRefresh: Double {
        // 进度动画约 30 帧，单独对齐半秒动作、阶段和倒计时秒数的边界。
        let fraction = remaining.truncatingRemainder(dividingBy: 1)
        let next = fraction > 0 ? fraction : remaining
        return max(0.001, min(1.0 / 30, next))
    }

    func tick() {
        guard running else { return }
        let instant = now()
        var offset = max(0, instant - anchor)
        var changed = false
        // 以单调时钟的绝对时间为准。跨越多个阶段时只移动锚点，不丢帧间余量。
        while isActive && offset >= duration {
            offset -= duration
            anchor += duration
            advancePhase(skipping: false)
            changed = true
        }
        position = isActive ? offset : 0
        refresh()
        if changed || instant - lastSave >= 15 { saveProgress() }
    }

    private func enter(_ next: Phase, seconds: Double) {
        phase = next
        duration = seconds
        position = 0
    }

    private func startSet() { enter(.counting, seconds: exercise!.setDuration) }

    private func nextExercise() {
        index += 1
        currentSet = 1
        cacheStages()
        startSet()
    }

    private func advancePhase(skipping: Bool) {
        guard let workout, let exercise else { return }
        prior += skipping ? position : duration
        switch phase {
        case .preparing: startSet()
        case .resting:
            currentSet += 1
            startSet()
        case .transitioning: nextExercise()
        case .counting:
            completed[index] += skipping ? Int(position / repLength) : exercise.repsPerSet
            if currentSet < exercise.totalSets {
                if exercise.restSeconds == 0 { currentSet += 1; startSet() }
                else { enter(.resting, seconds: Double(exercise.restSeconds)) }
            } else if index + 1 < workout.exercises.count {
                if workout.gap == 0 { nextExercise() }
                else { enter(.transitioning, seconds: Double(workout.gap)) }
            } else {
                enter(.finished, seconds: 0)
                ticker?.cancel()
                isPaused = false
            }
        case .idle, .finished: break
        }
    }

    private func cacheStages() {
        repLength = 0
        stageEnds = (exercise?.stages ?? []).map { stage in
            repLength += stage.seconds
            return repLength
        }
    }

    private func refresh() {
        guard let exercise else { return }
        if phase == .counting {
            currentRep = Int(position / repLength) + 1
            let cycle = position.truncatingRemainder(dividingBy: repLength)
            stageIndex = stageEnds.firstIndex { $0 > cycle } ?? stageEnds.count - 1
            remaining = stageEnds[stageIndex] - cycle
        } else {
            currentRep = phase == .preparing ? 0 : exercise.repsPerSet
            stageIndex = phase == .preparing ? 0 : exercise.stages.count - 1
            remaining = duration - position
        }
    }
}
