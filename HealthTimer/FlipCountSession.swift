//
//  FlipCountSession.swift
//  HealthTimer
//

import Foundation
import Observation

@MainActor
@Observable
final class FlipCountSession {
    enum Phase { case idle, preparing, counting, resting, finished }

    // 开始时保留动作快照，防止其他窗口修改模板时改变本轮训练。
    private(set) var exercise: ExerciseTemplate?
    private(set) var phase: Phase = .idle
    private(set) var currentSet = 1
    private(set) var currentRep = 0
    private(set) var stageIndex = 0
    private(set) var remaining: TimeInterval = 0
    private(set) var isPaused = false

    private let now: () -> TimeInterval
    @ObservationIgnored private var startedAt: TimeInterval = 0
    @ObservationIgnored private var pausedAt: TimeInterval = 0
    @ObservationIgnored private var ticker: Task<Void, Never>?

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.now = now
    }

    var isActive: Bool { phase != .idle && phase != .finished }

    var stageProgress: Double {
        guard phase == .counting, let exercise else { return 0 }
        return 1 - remaining / exercise.stages[stageIndex].seconds
    }

    var restProgress: Double {
        guard let exercise, phase == .preparing || phase == .resting else { return 0 }
        let duration = phase == .preparing ? exercise.preparationSeconds : exercise.restSeconds
        return remaining / Double(duration)
    }

    var nextCue: String {
        guard let exercise, phase == .counting else { return "" }
        if stageIndex + 1 < exercise.stages.count {
            return "接下来  \(exercise.stages[stageIndex + 1].name)"
        }
        if currentRep < exercise.repsPerSet {
            return "下一次  \(exercise.stages[0].name)"
        }
        if currentSet == exercise.totalSets { return "接下来  训练完成" }
        return exercise.restSeconds > 0 ? "接下来  组间休息" : "接下来  第 \(currentSet + 1) 组"
    }

    func start(_ exercise: ExerciseTemplate) {
        guard exercise.isValid else { return }
        reset()
        self.exercise = exercise
        startedAt = now()
        update(elapsed: 0)
        startTicker()
    }

    func pause() {
        guard isActive, !isPaused else { return }
        pausedAt = now()
        update(elapsed: pausedAt - startedAt)
        ticker?.cancel()
        isPaused = isActive
    }

    func resume() {
        guard isPaused else { return }
        startedAt += now() - pausedAt
        isPaused = false
        startTicker()
    }

    func reset() {
        ticker?.cancel()
        ticker = nil
        exercise = nil
        phase = .idle
        isPaused = false
        currentSet = 1
        currentRep = 0
        stageIndex = 0
        remaining = 0
    }

    private func startTicker() {
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, let self else { return }
                self.tick()
            }
        }
    }

    func tick() {
        guard isActive, !isPaused else { return }
        update(elapsed: now() - startedAt)
    }

    // 用单调时钟的累计时间定位组、次和阶段，刷新延迟不会逐段累积。
    private func update(elapsed: TimeInterval) {
        guard let exercise else { return }
        let workTime = elapsed - Double(exercise.preparationSeconds)
        if workTime < 0 {
            phase = .preparing
            remaining = -workTime
            return
        }

        let repDuration = exercise.repDuration
        let setDuration = repDuration * Double(exercise.repsPerSet)
        let block = setDuration + Double(exercise.restSeconds)
        let set = Int(workTime / block) + 1
        let withinSet = workTime.truncatingRemainder(dividingBy: block)

        if set > exercise.totalSets || (set == exercise.totalSets && withinSet >= setDuration) {
            phase = .finished
            currentSet = exercise.totalSets
            currentRep = exercise.repsPerSet
            stageIndex = exercise.stages.count - 1
            remaining = 0
            ticker?.cancel()
            return
        }

        currentSet = set
        if withinSet >= setDuration {
            phase = .resting
            currentRep = exercise.repsPerSet
            stageIndex = exercise.stages.count - 1
            remaining = block - withinSet
            return
        }

        phase = .counting
        currentRep = Int(withinSet / repDuration) + 1
        var withinRep = withinSet.truncatingRemainder(dividingBy: repDuration)
        for (index, stage) in exercise.stages.enumerated() {
            if withinRep < stage.seconds {
                stageIndex = index
                remaining = stage.seconds - withinRep
                return
            }
            withinRep -= stage.seconds
        }
    }
}
