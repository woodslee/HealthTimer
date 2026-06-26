//
//  FlipCountSession.swift
//  HealthTimer
//

import Foundation

@MainActor
@Observable
final class FlipCountSession {
    enum Phase: Equatable {
        case idle
        case counting
        case resting
        case finished
    }

    private(set) var phase: Phase = .idle
    private(set) var currentSet = 1
    private(set) var currentRep = 0
    private(set) var restRemaining = 0
    private(set) var restTotalSeconds = 0
    /// 圆环进度 1 → 0，每 tick 更新以驱动 UI 刷新
    private(set) var restProgress: Double = 0
    /// 圆环中间秒数
    private(set) var restDisplaySeconds: Int = 0

    private var timer: Timer?
    private var elapsed: TimeInterval = 0
    private var restDeadline: Date?

    var displayValue: Int {
        switch phase {
        case .resting: restDisplaySeconds
        default: currentRep
        }
    }

    var displayString: String {
        String(format: "%03d", displayValue)
    }

    func start(settings: FlipCountSettings) {
        stopTimer()
        phase = .counting
        currentSet = 1
        currentRep = 0
        restRemaining = 0
        restTotalSeconds = 0
        restProgress = 0
        restDisplaySeconds = 0
        restDeadline = nil
        elapsed = 0
        startTimer(settings: settings)
    }

    func pause() {
        stopTimer()
        if phase == .counting || phase == .resting {
            phase = .idle
        }
    }

    func reset() {
        stopTimer()
        phase = .idle
        currentSet = 1
        currentRep = 0
        restRemaining = 0
        restTotalSeconds = 0
        restProgress = 0
        restDisplaySeconds = 0
        restDeadline = nil
        elapsed = 0
    }

    private func startTimer(settings: FlipCountSettings) {
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick(settings: settings)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func beginRest(totalSeconds: Int) {
        restTotalSeconds = totalSeconds
        restDeadline = Date().addingTimeInterval(TimeInterval(totalSeconds))
        phase = .resting
        elapsed = 0
        updateRestState()
    }

    private func updateRestState() {
        guard phase == .resting, restTotalSeconds > 0, let deadline = restDeadline else {
            restProgress = 0
            restDisplaySeconds = 0
            restRemaining = 0
            return
        }

        let remaining = max(0, deadline.timeIntervalSinceNow)
        restProgress = remaining / Double(restTotalSeconds)
        restDisplaySeconds = max(0, Int(ceil(remaining)))
        restRemaining = restDisplaySeconds
    }

    private func tick(settings: FlipCountSettings) {
        switch phase {
        case .counting:
            elapsed += 0.05
            guard elapsed >= settings.countInterval else { return }
            elapsed = 0
            currentRep += 1

            if currentRep >= settings.repsPerSet {
                if currentSet >= settings.totalSets {
                    phase = .finished
                    stopTimer()
                } else {
                    beginRest(totalSeconds: settings.restSeconds)
                }
            }

        case .resting:
            updateRestState()
            guard restProgress <= 0 else { return }
            currentSet += 1
            currentRep = 0
            restDeadline = nil
            restTotalSeconds = 0
            restProgress = 0
            restDisplaySeconds = 0
            restRemaining = 0
            phase = .counting
            elapsed = 0

        default:
            break
        }
    }
}
