//
//  FlipCountSettings.swift
//  HealthTimer
//

import SwiftUI

@MainActor
@Observable
final class FlipCountSettings {
    /// 每组动作数 N（显示为三位数）
    var repsPerSet: Int {
        didSet { UserDefaults.standard.set(repsPerSet, forKey: Keys.repsPerSet) }
    }
    /// 每次计数间隔（秒）：0.5, 1.0, 1.5 …
    var countInterval: Double {
        didSet { UserDefaults.standard.set(countInterval, forKey: Keys.countInterval) }
    }
    /// 组间休息秒数
    var restSeconds: Int {
        didSet { UserDefaults.standard.set(restSeconds, forKey: Keys.restSeconds) }
    }
    /// 总组数
    var totalSets: Int {
        didSet { UserDefaults.standard.set(totalSets, forKey: Keys.totalSets) }
    }

    var appearance = FlipClockSettings()

    static let countIntervalRange: ClosedRange<Double> = 0.5...10
    static let countIntervalStep: Double = 0.5

    private enum Keys {
        static let repsPerSet = "count.repsPerSet"
        static let countInterval = "count.countInterval"
        static let restSeconds = "count.restSeconds"
        static let totalSets = "count.totalSets"
    }

    init() {
        let reps = UserDefaults.standard.integer(forKey: Keys.repsPerSet)
        repsPerSet = reps > 0 ? reps : 10

        let interval = UserDefaults.standard.double(forKey: Keys.countInterval)
        countInterval = interval > 0 ? interval : 1.0

        let rest = UserDefaults.standard.integer(forKey: Keys.restSeconds)
        restSeconds = rest > 0 ? rest : 30

        let sets = UserDefaults.standard.integer(forKey: Keys.totalSets)
        totalSets = sets > 0 ? sets : 3
    }
}
