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
        /// 开始前的准备倒计时
        case preparing
        case counting
        /// 组间休息倒计时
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
    private var repDeadline: Date?
    private var restDeadline: Date?

    /// 是否处于准备或组间休息倒计时（显示圆环）
    var isInCountdown: Bool {
        phase == .preparing || phase == .resting
    }

    var displayValue: Int {
        switch phase {
        case .preparing, .resting: restDisplaySeconds
        default: currentRep
        }
    }

    var displayString: String {
        String(format: "%03d", displayValue)
    }

    func start(settings: FlipCountSettings) {
        stopTimer()
        currentSet = 1
        currentRep = 0
        beginCountdown(totalSeconds: settings.restSeconds, phase: .preparing)
        startTimer(settings: settings)
    }

    func pause() {
        stopTimer()
        if phase == .counting || phase == .resting || phase == .preparing {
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
        repDeadline = nil
    }

    private func startTimer(settings: FlipCountSettings) {
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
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

    private func beginCountdown(totalSeconds: Int, phase: Phase) {
        restTotalSeconds = totalSeconds
        restDeadline = Date().addingTimeInterval(TimeInterval(totalSeconds))
        self.phase = phase
        repDeadline = nil
        updateRestState()
    }

    private func clearCountdown() {
        restDeadline = nil
        restTotalSeconds = 0
        restProgress = 0
        restDisplaySeconds = 0
        restRemaining = 0
    }

    private func updateRestState() {
        guard isInCountdown, restTotalSeconds > 0, let deadline = restDeadline else {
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

    private func finishCountdown(settings: FlipCountSettings) {
        clearCountdown()
        // 每组从 1 开始，每个次数（包括最后一次）都完整显示一个间隔。
        currentRep = 1
        phase = .counting
        repDeadline = Date().addingTimeInterval(settings.countInterval)
    }

    private func tick(settings: FlipCountSettings) {
        switch phase {
        case .counting:
            guard let repDeadline, Date() >= repDeadline else { return }

            if currentRep >= settings.repsPerSet {
                self.repDeadline = nil
                if currentSet >= settings.totalSets {
                    phase = .finished
                    stopTimer()
                } else {
                    beginCountdown(totalSeconds: settings.restSeconds, phase: .resting)
                }
            } else {
                currentRep += 1
                self.repDeadline = Date().addingTimeInterval(settings.countInterval)
            }

        case .preparing:
            updateRestState()
            guard restProgress <= 0 else { return }
            // 准备结束：进入第 1 组，不增加组号
            finishCountdown(settings: settings)

        case .resting:
            updateRestState()
            guard restProgress <= 0 else { return }
            currentSet += 1
            finishCountdown(settings: settings)

        default:
            break
        }
    }
}
