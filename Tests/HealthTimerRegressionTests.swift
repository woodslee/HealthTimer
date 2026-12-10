import Foundation
import SwiftUI

private struct RegressionFailure: Error, CustomStringConvertible {
    let description: String
}

@main
struct HealthTimerRegressionTests {
    @MainActor
    static func main() {
        do {
            try testAppearanceIsolation()
            try testDefaultAppearanceSnapshot()
            try testCounting(sets: 3, reps: 3)
            try testCounting(sets: 2, reps: 1)
            try testCounting(sets: 1, reps: 10)
            try testResetStopsCounting()
            print("All regression checks passed.")
        } catch {
            print("FAILED: \(error)")
            exit(1)
        }
    }

    @MainActor
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw RegressionFailure(description: message) }
    }

    @MainActor
    private static func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let suite = "org.wizunion.HealthTimer.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @MainActor
    private static func sameColor(_ lhs: Color, _ rhs: Color) -> Bool {
        guard let lhs = lhs.rgbaComponents, let rhs = rhs.rgbaComponents else { return false }
        return abs(lhs.red - rhs.red) < 0.000001 && abs(lhs.green - rhs.green) < 0.000001
            && abs(lhs.blue - rhs.blue) < 0.000001 && abs(lhs.alpha - rhs.alpha) < 0.000001
    }

    @MainActor
    private static func testAppearanceIsolation() throws {
        try withDefaults { defaults in
            let clock = FlipClockSettings(defaults: defaults)
            clock.fontSize = 300
            clock.backgroundColor = .blue
            clock.foregroundColor = .yellow

            let counter = FlipCountSettings(defaults: defaults)
            try expect(counter.appearance.fontSize == 300, "Counter must inherit the legacy font size once")
            try expect(sameColor(counter.appearance.backgroundColor, .blue), "Legacy background must migrate")
            try expect(sameColor(counter.appearance.foregroundColor, .yellow), "Legacy foreground must migrate")

            counter.appearance.fontSize = 220
            counter.appearance.backgroundColor = .red
            counter.appearance.foregroundColor = .white
            counter.repsPerSet = 12
            counter.totalSets = 4
            counter.restSeconds = 20
            counter.countInterval = 1.5

            let reloadedClock = FlipClockSettings(defaults: defaults)
            try expect(reloadedClock.fontSize == 300, "Counter font must not overwrite the clock")
            try expect(sameColor(reloadedClock.backgroundColor, .blue), "Counter background must not overwrite the clock")
            try expect(sameColor(reloadedClock.foregroundColor, .yellow), "Counter foreground must not overwrite the clock")

            clock.fontSize = 400
            clock.backgroundColor = .green
            clock.foregroundColor = .black
            let reloadedCounter = FlipCountSettings(defaults: defaults)
            try expect(reloadedCounter.appearance.fontSize == 220, "Clock font must not overwrite the counter on reopening")
            try expect(sameColor(reloadedCounter.appearance.backgroundColor, .red), "Clock background must not overwrite the counter")
            try expect(sameColor(reloadedCounter.appearance.foregroundColor, .white), "Clock foreground must not overwrite the counter")
            try expect(reloadedCounter.repsPerSet == 12 && reloadedCounter.totalSets == 4
                && reloadedCounter.restSeconds == 20 && reloadedCounter.countInterval == 1.5,
                "Training parameters must still persist")
        }
        print("PASS appearance migration, isolation in both directions, and reopening")
    }

    @MainActor
    private static func testDefaultAppearanceSnapshot() throws {
        try withDefaults { defaults in
            let counter = FlipCountSettings(defaults: defaults)
            let clock = FlipClockSettings(defaults: defaults)
            clock.fontSize = 400
            clock.backgroundColor = .red
            let reloadedCounter = FlipCountSettings(defaults: defaults)
            try expect(reloadedCounter.appearance.fontSize == counter.appearance.fontSize,
                "Counter defaults must be independent even without legacy preferences")
            try expect(sameColor(reloadedCounter.appearance.backgroundColor, counter.appearance.backgroundColor),
                "Default counter colors must not migrate again")
        }
        print("PASS fresh-install defaults stay independent")
    }

    @MainActor
    private static func testCounting(sets: Int, reps: Int) throws {
        try withDefaults { defaults in
            let settings = FlipCountSettings(defaults: defaults)
            settings.totalSets = sets
            settings.repsPerSet = reps
            settings.countInterval = 0.5
            settings.restSeconds = 1

            let session = FlipCountSession()
            defer { session.reset() }
            session.start(settings: settings)

            var seen: [Int: [Int]] = [:]
            var previous: (set: Int, rep: Int, since: Date)?
            let timeout = Date().addingTimeInterval(Double(sets * reps) * 0.5 + Double(sets) + 5)
            while session.phase != .finished && Date() < timeout {
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
                let now = Date()
                let isSameRep = session.phase == .counting
                    && previous?.set == session.currentSet && previous?.rep == session.currentRep

                if let last = previous, !isSameRep {
                    try expect(now.timeIntervalSince(last.since) >= settings.countInterval - 0.025,
                        "Set \(last.set), rep \(last.rep) was hidden before its full interval")
                    previous = nil
                }
                if session.phase == .counting && previous == nil {
                    try expect(session.currentRep >= 1 && session.currentRep <= reps, "Count must stay in 1...target")
                    try expect(session.displayValue == session.currentRep, "Counting display must match the rep")
                    seen[session.currentSet, default: []].append(session.currentRep)
                    previous = (session.currentSet, session.currentRep, now)
                }
            }

            try expect(session.phase == .finished, "Training must finish before the timeout")
            try expect(session.currentSet == sets && session.currentRep == reps, "Final set must finish exactly at the target")
            for set in 1...sets {
                try expect(seen[set] == Array(1...reps), "Every rep must be visible in set \(set): \(seen[set] ?? [])")
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            try expect(session.currentRep == reps && session.phase == .finished, "Finished training must not count again")
        }
        print("PASS \(sets) sets × \(reps) reps: all reps visible for a full interval, including each final rep")
    }

    @MainActor
    private static func testResetStopsCounting() throws {
        try withDefaults { defaults in
            let settings = FlipCountSettings(defaults: defaults)
            settings.restSeconds = 1
            settings.countInterval = 0.5
            let session = FlipCountSession()
            defer { session.reset() }
            session.start(settings: settings)
            let timeout = Date().addingTimeInterval(3)
            while session.phase != .counting && Date() < timeout {
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
            }
            try expect(session.phase == .counting, "Reset check must reach counting")
            session.reset()
            RunLoop.main.run(until: Date().addingTimeInterval(0.65))
            try expect(session.phase == .idle && session.currentRep == 0 && session.currentSet == 1,
                "Reset must clear progress and stop subsequent timer updates")
        }
        print("PASS reset clears progress and stops the timer")
    }
}
