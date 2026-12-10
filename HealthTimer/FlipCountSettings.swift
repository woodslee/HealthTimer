//
//  FlipCountSettings.swift
//  HealthTimer
//

import SwiftUI

@MainActor
@Observable
final class FlipCountSettings {
    private let defaults: UserDefaults

    /// 每组动作数 N（显示为三位数）
    var repsPerSet: Int {
        didSet { defaults.set(repsPerSet, forKey: Keys.repsPerSet) }
    }
    /// 每次计数间隔（秒）：0.5, 1.0, 1.5 …
    var countInterval: Double {
        didSet { defaults.set(countInterval, forKey: Keys.countInterval) }
    }
    /// 组间休息秒数
    var restSeconds: Int {
        didSet { defaults.set(restSeconds, forKey: Keys.restSeconds) }
    }
    /// 总组数
    var totalSets: Int {
        didSet { defaults.set(totalSets, forKey: Keys.totalSets) }
    }

    var appearance: FlipClockSettings

    static let countIntervalRange: ClosedRange<Double> = 0.5...10
    static let countIntervalStep: Double = 0.5

    private enum Keys {
        static let repsPerSet = "count.repsPerSet"
        static let countInterval = "count.countInterval"
        static let restSeconds = "count.restSeconds"
        static let totalSets = "count.totalSets"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = FlipClockSettings(scope: .counter, defaults: defaults)

        let reps = defaults.integer(forKey: Keys.repsPerSet)
        repsPerSet = reps > 0 ? reps : 10

        let interval = defaults.double(forKey: Keys.countInterval)
        countInterval = interval > 0 ? interval : 1.0

        let rest = defaults.integer(forKey: Keys.restSeconds)
        restSeconds = rest > 0 ? rest : 30

        let sets = defaults.integer(forKey: Keys.totalSets)
        totalSets = sets > 0 ? sets : 3
    }
}
