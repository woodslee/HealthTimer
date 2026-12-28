import AppKit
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
            try testExerciseLibrary()
            try testLauncherMigrationAndOrdering()
            try testIndependentWorkouts()
            try testWindowPlacement()
            try testClockCards()
            try testThreeDigitDisplay()
            try testUpcomingSetCountdown()
            try testStageTiming()
            try testCounting(sets: 3, reps: 3)
            try testCounting(sets: 2, reps: 1)
            try testCounting(sets: 1, reps: 10)
            try testResetStopsCounting()
            try testStudioLibrary()
            try testPlanClock()
            try testInterruptedPlan()
            try testTrainingJournal()
            try testSingleRecordDeletion()
            try testDiscardTrainingProgress()
            try testStudioPreferences()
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
            var edited = counter.exercises[0]
            edited.repsPerSet = 12
            edited.totalSets = 4
            edited.restSeconds = 20
            edited.stages[0].seconds = 1.5
            counter.save(edited)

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
            try expect(reloadedCounter.exercise(id: edited.id) == edited, "Training parameters must still persist")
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
    private static func testExerciseLibrary() throws {
        try withDefaults { defaults in
            defaults.set(2.5, forKey: "count.countInterval")
            defaults.set(14, forKey: "count.repsPerSet")
            defaults.set(4, forKey: "count.totalSets")
            defaults.set(19, forKey: "count.restSeconds")
            let settings = FlipCountSettings(defaults: defaults)
            let basic = settings.exercises[0]
            try expect(basic.name == "普通计数" && basic.stages.count == 1 && basic.repDuration == 2.5,
                       "Legacy timing must become a single-stage exercise")
            try expect(basic.repsPerSet == 14 && basic.totalSets == 4 && basic.preparationSeconds == 19
                       && basic.restSeconds == 19, "Legacy parameters must migrate")
            var custom = ExerciseTemplate.newExercise()
            custom.name = "自定义"
            custom.stages.append(ExerciseStage(name: "停留", seconds: 0.5))
            custom.stages.swapAt(0, 1)
            custom.preparationSeconds = 0
            custom.restSeconds = 0
            settings.save(custom)
            let reloaded = FlipCountSettings(defaults: defaults)
            try expect(reloaded.exercise(id: custom.id) == custom, "Stage order and timing must persist")
            var invalid = custom
            invalid.stages[0].seconds = 0.25
            reloaded.save(invalid)
            invalid.stages.removeAll()
            reloaded.save(invalid)
            try expect(reloaded.exercise(id: custom.id) == custom, "Invalid drafts must not replace the saved plan")
            reloaded.delete(custom.id)
            let reopened = FlipCountSettings(defaults: defaults)
            try expect(reopened.exercise(id: basic.id) == basic && reopened.exercise(id: custom.id) == nil,
                       "Saving another template must preserve the original")
            for exercise in reopened.exercises { reopened.delete(exercise.id) }
            let empty = FlipCountSettings(defaults: defaults)
            try expect(empty.exercises.isEmpty, "An empty launcher must not restore deleted actions")
            try expect(empty.save(custom) && empty.exercises == [custom], "Add after deleting the last action")
        }
        print("PASS legacy timing migration, template validation, editing and empty library")
    }

    @MainActor
    private static func testLauncherMigrationAndOrdering() throws {
        struct OldLibrary: Codable {
            let exercises: [ExerciseTemplate]
            let selectedID: UUID
        }
        for icon in ExerciseIcon.allCases {
            try expect(NSImage(systemSymbolName: icon.rawValue, accessibilityDescription: nil) != nil,
                       "Missing system symbol \(icon.rawValue)")
        }
        try withDefaults { defaults in
            let squat = ExerciseTemplate.presets[0]
            let lift = ExerciseTemplate(name: "硬拉", stages: [ExerciseStage(name: "下放", seconds: 3),
                                                              ExerciseStage(name: "起身", seconds: 2)],
                                        repsPerSet: 25, totalSets: 4, preparationSeconds: 5, restSeconds: 45)
            let old = try JSONEncoder().encode(OldLibrary(exercises: [squat, lift], selectedID: lift.id))
            defaults.set(old, forKey: "count.library.v1")
            let settings = FlipCountSettings(defaults: defaults)
            try expect(settings.exercises.map(\.id) == [squat.id, lift.id], "Migrate every entry in saved order")
            var migrated = lift
            migrated.icon = .dumbbell
            try expect(settings.exercise(id: lift.id) == migrated && settings.exercise(id: squat.id)?.icon == .strength,
                       "Older entries without icons retain their IDs, stages, sets and timing")
            var copy = settings.duplicateDraft(of: migrated)
            try expect(copy.id != migrated.id && copy.stages[0].id != migrated.stages[0].id,
                       "A copy has fresh IDs")
            try expect(copy.icon == migrated.icon && copy.setDuration == migrated.setDuration
                       && settings.exercises.count == 2, "Copy drafts must not persist before save")
            copy.name = " 硬拉 "
            try expect(!settings.save(copy), "Reject duplicate names after trimming")
            copy.name = "慢速硬拉"
            copy.stages[0].seconds = 5
            copy.icon = .rowing
            try expect(settings.save(copy), "Save an independent copy")
            settings.move(copy.id, to: squat.id)
            try expect(settings.exercises.map(\.id) == [copy.id, squat.id, lift.id], "Move earlier")
            settings.move(squat.id, to: lift.id)
            settings.move(UUID(), to: copy.id)
            let reopened = FlipCountSettings(defaults: defaults)
            try expect(reopened.exercises.map(\.id) == [copy.id, lift.id, squat.id], "Persist reordering")
            try expect(reopened.exercise(id: copy.id) == copy && reopened.exercise(id: lift.id) == migrated,
                       "The new icon and copied stages persist without affecting the original")
            try expect(defaults.data(forKey: "count.library.v1") == old, "Leave the original data intact")
        }
        print("PASS legacy launcher migration, all system icons, copy, unique names and reordering")
    }

    @MainActor
    private static func testIndependentWorkouts() throws {
        try withDefaults { defaults in
            let settings = FlipCountSettings(defaults: defaults)
            var squat = settings.exercises[0]
            let pushUp = settings.exercises[1]
            var now = 0.0
            let first = FlipCountSession(now: { now })
            let second = FlipCountSession(now: { now })
            defer { first.reset(); second.reset() }
            first.start(squat)
            second.start(pushUp)
            now = 7
            first.tick()
            second.tick()
            try expect(first.currentRep == 1 && second.currentRep == 2,
                       "Concurrent workouts follow their own stage timing")
            first.pause()
            squat.name = "新名称"
            squat.totalSets = 7
            settings.save(squat)
            now = 10
            second.tick()
            try expect(first.isPaused && first.exercise?.totalSets == 3 && second.currentRep == 3,
                       "Changing a card cannot interrupt a session or overwrite a running plan")
            try expect(settings.exercise(id: squat.id) == squat && settings.exercise(id: pushUp.id) == pushUp,
                       "Renaming one workout keeps both window IDs and their independent settings")
        }
        print("PASS independent workout snapshots and live template edits")
    }

    @MainActor
    private static func testWindowPlacement() throws {
        try withDefaults { defaults in
            let settings = FlipCountSettings(defaults: defaults)
            var exercise = settings.exercises[0]
            let other = settings.exercises[1].id
            let plan = settings.plans[0].id
            let clock = WindowPlacement(standard: CGRect(x: 40, y: 80, width: 560, height: 268))
            let training = WindowPlacement(standard: CGRect(x: -900, y: 190, width: 675, height: 480),
                                           mini: CGRect(x: 20, y: 20, width: 425, height: 330),
                                           wasMini: true, defaultLayout: .normal)
            let sequence = WindowPlacement(standard: CGRect(x: 80, y: 75, width: 720, height: 550))
            settings.saveWindowPlacement(clock, for: nil)
            settings.saveWindowPlacement(training, for: exercise.id)
            settings.saveWindowPlacement(sequence, for: plan)
            exercise.name = "改名后的动作"
            try expect(settings.save(exercise), "Renaming a workout should succeed")

            let reopened = FlipCountSettings(defaults: defaults)
            let saved = reopened.windowPlacement(for: exercise.id)
            try expect(reopened.windowPlacement(for: nil) == clock, "Clock placement must persist independently")
            try expect(saved == training, "Renaming cannot lose standard or mini placement")
            try expect(reopened.windowPlacement(for: plan) == sequence, "Plans need independent placements")
            try expect(reopened.windowPlacement(for: other) == WindowPlacement(), "New windows use their defaults")
            try expect(saved.openingLayout(default: .normal) == .mini, "Restore the last mini window")
            try expect(saved.openingLayout(default: .focus) == .focus, "Respect a changed default layout")
            let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
            let secondary = primary.offsetBy(dx: -1440, dy: 0)
            try expect(saved.frame(mini: false, screens: [primary, secondary], fallback: primary) == training.standard,
                       "Opening from another display must preserve negative coordinates")
            try expect(saved.frame(mini: false, screens: [primary], fallback: primary)
                       == CGRect(x: 0, y: 190, width: 675, height: 480), "Disconnected screens must leave windows reachable")
            let spanning = WindowPlacement(standard: CGRect(x: -250, y: 150, width: 700, height: 420))
            try expect(spanning.frame(mini: false, screens: [primary, secondary], fallback: primary) == spanning.standard,
                       "A window deliberately placed across two displays should stay there")
            let smaller = CGRect(x: 0, y: 0, width: 640, height: 400)
            try expect(sequence.frame(mini: false, screens: [smaller], fallback: smaller) == smaller,
                       "A window larger than the available display must fit after a resolution change")
            reopened.delete(plan)
            reopened.saveWindowPlacement(sequence, for: plan)
            try expect(reopened.windowPlacement(for: plan) == WindowPlacement(), "Deleting a plan clears its placement")
        }
        print("PASS clock, workout, plan and mini window placement across launches")
    }

    @MainActor
    private static func testClockCards() throws {
        let clock = ClockLayout.clock
        try expect(clock.cardAspect == 1, "Each clock card must be square")
        try expect(ClockLayout.training.cardAspect == 0.72, "Keep training cards in their original portrait format")
        try expect(clock.elements(for: "08:09:01") == ["08", ":", "09", ":", "01"], "Preserve leading zeros in each card")
        try expect(clock.elements(for: "00:00:00") == ["00", ":", "00", ":", "00"], "Keep three separate cards at midnight")
        try expect(ClockLayout.training.elements(for: "006") == ["0", "0", "6"], "Reps keep individual cards")
        try expect(ClockLayout.training.elements(for: "00:45") == ["0", "0", ":", "4", "5"], "Timed exercises keep individual cards")
        for size in [CGSize(width: 320, height: 135), CGSize(width: 400, height: 135),
                     CGSize(width: 560, height: 240), CGSize(width: 990, height: 174)] {
            let height = clock.cardHeight(in: size, fontSize: 500, cardCount: 3, colonCount: 2)
            let width = height * (3 * clock.cardAspect + 2 * ClockLayout.colonAspect + 4 * ClockLayout.spacingRatio)
            try expect(width <= size.width * 0.88 + 0.001 && height <= size.height, "Keep side margins at maximum size")
            try expect((size.width - width) / 2 >= 32 - 0.001, "Keep clock cards clear of the settings button")
        }
        print("PASS three square clock cards, leading zeros, maximum width and separate training digits")
    }

    @MainActor
    private static func testThreeDigitDisplay() throws {
        var now = 0.0
        let session = FlipCountSession(now: { now })
        defer { session.reset() }
        try expect(session.displayString == "000", "Idle counter must show 000")
        for target in [1, 10, 25, 100, 999] {
            let plan = ExerciseTemplate(name: "普通计数", stages: [ExerciseStage(name: "动作", seconds: 1)],
                                        repsPerSet: target, totalSets: 1, preparationSeconds: 0)
            session.start(plan)
            try expect(session.displayString == "001", "All set sizes must start at 001")
            now += Double(target - 1)
            session.tick()
            try expect(session.displayString.count == 3 && Int(session.displayString) == target,
                       "The last repetition must show the target in three digits")
            session.reset()
            try expect(session.displayString == "000", "Reset must restore 000")
        }
        print("PASS fixed three-digit display from 000 to 999")
    }

    @MainActor
    private static func testUpcomingSetCountdown() throws {
        var now = 0.0
        let session = FlipCountSession(now: { now })
        defer { session.reset() }
        let plan = ExerciseTemplate(name: "测试", stages: [ExerciseStage(name: "动作", seconds: 1)],
                                    repsPerSet: 1, totalSets: 4, preparationSeconds: 2, restSeconds: 4)
        try expect(session.upcomingSet == nil, "Idle must not show a countdown")
        session.start(plan)
        for set in 1...plan.totalSets {
            let duration = Double(set == 1 ? plan.preparationSeconds : plan.restSeconds)
            try expect(session.upcomingSet == set && session.remaining == duration,
                       "Countdown must introduce set \(set) with the correct duration")
            now += duration / 2
            session.tick()
            try expect(session.upcomingSet == set && session.countdownProgress == 0.5,
                       "Preparation and rest must both show progress for the upcoming set")
            now += duration / 2
            session.tick()
            try expect(session.upcomingSet == nil && session.phase == .counting && session.currentSet == set,
                       "Countdown must switch to the announced set")
            now += plan.setDuration
            session.tick()
        }
        try expect(session.phase == .finished && session.upcomingSet == nil, "No countdown after the last set")
        print("PASS shared countdown introduces sets 1 through 4 and skips the final rest")
    }

    @MainActor
    private static func testStageTiming() throws {
        var now = 0.0
        let session = FlipCountSession(now: { now })
        defer { session.reset() }
        var plan = ExerciseTemplate(name: "深蹲", stages: [
            ExerciseStage(name: "下蹲", seconds: 3),
            ExerciseStage(name: "停留", seconds: 0.5),
            ExerciseStage(name: "起身", seconds: 2),
        ], repsPerSet: 2, totalSets: 2, preparationSeconds: 2, restSeconds: 4)
        func advance(_ seconds: Double) {
            now += seconds
            session.tick()
        }
        session.start(plan)
        plan.repsPerSet = 999
        try expect(session.exercise?.repsPerSet == 2, "Editing a template must not change a running session")
        advance(1)
        session.pause()
        advance(10)
        try expect(session.phase == .preparing && session.countdownProgress == 0.5, "Pause during preparation")
        session.resume()
        advance(1)
        try expect(session.currentRep == 1 && session.stageIndex == 0 && session.remaining == 3,
                   "First stage after preparation")
        try expect(session.displayString == "001" && session.stageProgress == 0, "First stage begins at zero progress")
        advance(3)
        try expect(session.stageIndex == 1 && session.remaining == 0.5 && session.currentRep == 1,
                   "Changing stage must not change the count")
        advance(0.25)
        session.pause()
        advance(20)
        try expect(session.isPaused && session.remaining == 0.25 && session.stageProgress == 0.5,
                   "Pausing must freeze partial stages")
        session.resume()
        advance(0.25)
        try expect(session.stageIndex == 2 && session.remaining == 2, "Resume in the middle of a rep")
        advance(2)
        try expect(session.currentRep == 2 && session.stageIndex == 0, "Advance only after the last stage")
        advance(5.25)
        try expect(session.stageIndex == 2 && session.remaining == 0.25, "Keep the final stage visible")
        try expect(session.displayString == "002" && session.stageProgress == 0.875,
                   "Stage progress should advance without flipping the rep")
        advance(0.25)
        try expect(session.phase == .resting && session.remaining == 4, "Rest only after a full set")
        session.pause()
        advance(5)
        session.resume()
        advance(4)
        try expect(session.currentSet == 2 && session.currentRep == 1 && session.stageIndex == 0,
                   "Next set starts on the first stage")
        advance(10.75)
        try expect(session.phase == .counting && session.displayString == "002",
                   "Final repetition stays visible through its last stage")
        advance(0.25)
        try expect(session.phase == .finished && session.currentRep == 2, "No rest after the final rep")
        plan.preparationSeconds = 0
        plan.restSeconds = 0
        plan.repsPerSet = 1
        session.start(plan)
        try expect(session.phase == .counting && session.currentRep == 1, "Skip zero preparation")
        advance(5.5)
        try expect(session.currentSet == 2 && session.remaining == 3, "Skip zero rest")
        advance(5.5)
        try expect(session.phase == .finished, "Finish a no-rest session")
        print("PASS unequal stages, fractional durations, pause/resume, zero preparation and zero rest")
    }

    @MainActor
    private static func testCounting(sets: Int, reps: Int) throws {
        try withDefaults { defaults in
            defaults.set(0.5, forKey: "count.countInterval")
            defaults.set(1, forKey: "count.restSeconds")
            var exercise = FlipCountSettings(defaults: defaults).exercises[0]
            exercise.totalSets = sets
            exercise.repsPerSet = reps

            let session = FlipCountSession()
            defer { session.reset() }
            session.start(exercise)

            var seen: [Int: [Int]] = [:]
            var previous: (set: Int, rep: Int, since: Date)?
            let timeout = Date().addingTimeInterval(Double(sets * reps) * 0.5 + Double(sets) + 5)
            while session.phase != .finished && Date() < timeout {
                RunLoop.main.run(until: Date().addingTimeInterval(0.005))
                let now = Date()
                let isSameRep = session.phase == .counting
                    && previous?.set == session.currentSet && previous?.rep == session.currentRep

                if let last = previous, !isSameRep {
                    try expect(now.timeIntervalSince(last.since) >= exercise.repDuration - 0.025,
                        "Set \(last.set), rep \(last.rep) was hidden before its full interval")
                    previous = nil
                }
                if session.phase == .counting && previous == nil {
                    try expect(session.currentRep >= 1 && session.currentRep <= reps, "Count must stay in 1...target")
                    try expect(session.stageIndex == 0, "Ordinary counting must keep a single stage")
                    try expect(Int(session.displayString) == session.currentRep,
                               "Counting display must match the rep")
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
            defaults.set(0.5, forKey: "count.countInterval")
            defaults.set(1, forKey: "count.restSeconds")
            let settings = FlipCountSettings(defaults: defaults)
            let session = FlipCountSession()
            defer { session.reset() }
            session.start(settings.exercises[0])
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

    @MainActor
    private static func testStudioLibrary() throws {
        try withDefaults { defaults in
            let source = ExerciseTemplate.presets
            var broken = source[1]
            broken.stages[0].seconds = 0.3
            let bytes = try JSONEncoder().encode(["exercises": [source[0], broken, source[2]]])
            defaults.set(bytes, forKey: "count.library.v2")
            let studio = FlipCountSettings(defaults: defaults)
            try expect(studio.exercises.map(\.id) == [source[0].id, source[2].id], "Keep both valid neighbors")
            try expect(studio.plans.isEmpty && studio.recoveryNotice != nil, "No demo plans in migrated library")
            try expect(defaults.data(forKey: "count.library.v3.quarantine") == bytes, "Preserve original bytes")
            studio.move(source[0].id, to: source[2].id)
            studio.togglePin(source[0].id)
            var plan = TrainingPlan(name: "训练", exerciseIDs: [source[0].id, source[2].id])
            try expect(studio.savePlan(plan), "Plan should accept valid IDs")
            plan.exerciseIDs.append(source[0].id)
            try expect(!studio.savePlan(plan), "Prevent duplicate steps")
            studio.delete(source[0].id)
            let reloaded = FlipCountSettings(defaults: defaults)
            try expect(reloaded.exercises.map(\.id) == [source[2].id, source[0].id], "Referenced exercise is protected")
            try expect(reloaded.pinned.contains(source[0].id) && reloaded.plans.count == 1, "Persist pin and plan")
            reloaded.delete(plan.id)
            reloaded.delete(source[2].id)
            reloaded.delete(source[0].id)
            try expect(FlipCountSettings(defaults: defaults).exercises.isEmpty, "Respect an empty library")
            try expect(defaults.data(forKey: "count.library.v2") == bytes, "Never write back to v2")
        }
        print("PASS partial recovery, read-only migration, pins and plan references")
    }

    @MainActor
    private static func testPlanClock() throws {
        var now = 0.0
        let session = FlipCountSession(now: { now })
        defer { session.reset() }
        let first = ExerciseTemplate(name: "A", stages: [.init(name: "动作", seconds: 0.5)],
                                     repsPerSet: 2, totalSets: 2, preparationSeconds: 1, restSeconds: 2)
        let last = ExerciseTemplate(name: "B", stages: [.init(name: "保持", seconds: 2.5)],
                                    repsPerSet: 1, totalSets: 2, preparationSeconds: 9,
                                    restSeconds: 0, trainingMode: .interval)
        let plan = Workout(id: UUID(), name: "组合", exercises: [first, last], gap: 3)
        try expect(plan.duration == 13, "Exactly one preparation, one rest and one transition")
        session.start(plan)
        now = 6.25
        session.tick()
        try expect(session.phase == .transitioning && session.remaining == 1.75, "Catch up across several boundaries")
        try expect(session.upcomingExercise == last && session.completed == [4, 0], "Next exercise should be announced")
        now = 10.5
        session.tick()
        try expect(session.index == 1 && session.currentSet == 2 && session.remaining == 2.5, "Zero rest, no second prep")
        now = 20
        session.tick()
        try expect(session.phase == .finished && session.completed == [4, 2] && session.elapsed == 13, "No overshoot in elapsed time")
        let quick = Workout(id: UUID(), name: "快速", exercises: [first, last], gap: 0)
        session.start(quick)
        now += 5
        session.tick()
        try expect(session.phase == .counting && session.index == 1, "No gap at exact boundary")
        print("PASS timed rounds, exact and delayed plan transitions")
    }

    @MainActor
    private static func testInterruptedPlan() throws {
        try withDefaults { defaults in
            let studio = FlipCountSettings(defaults: defaults)
            let squat = studio.exercises[0]
            let session = studio.session(for: squat.id)
            session.start(squat)
            session.pause()
            session.skip()
            try expect(session.phase == .counting && session.isPaused, "Skip preparation while paused")
            session.skip()
            session.extendRest()
            try expect(session.remaining == 45 && session.isPaused, "Extend paused rest")
            var edited = squat
            edited.restSeconds = 5
            try expect(studio.save(edited), "Edit next run while current is paused")
            let restored = FlipCountSettings(defaults: defaults)
            let other = restored.session(for: squat.id)
            try expect(other.phase == .resting && other.isPaused && other.remaining == 45, "Reopen paused")
            try expect(other.exercise == squat && other.runID == session.runID, "Restore the original snapshot")
            other.skip()
            try expect(other.phase == .counting && other.isPaused && other.currentSet == 2, "Skipping rest should keep pause")
            other.reset()
            try expect(studio.journal.snapshot(id: squat.id) == nil, "Reset clears checkpoint")
        }
        print("PASS paused skip, rest extension, checkpoint recovery and reset")
    }

    @MainActor
    private static func testTrainingJournal() throws {
        try withDefaults { defaults in
            var now = 0.0
            let session = FlipCountSession(now: { now })
            let journal = TrainingJournal(defaults: defaults)
            let x = ExerciseTemplate(name: "测试", stages: [.init(name: "动作", seconds: 1)], repsPerSet: 5,
                                     totalSets: 2, preparationSeconds: 0, restSeconds: 2)
            session.onCheckpoint = { journal.checkpoint($0, for: x.id) }
            session.start(x)
            try expect(!journal.record(session, counts: [1]), "Reject an incomplete session")
            now = 2.75
            session.skip()
            try expect(session.completed == [2], "Ignore unfinished repetition")
            now = 3.5
            session.extendRest()
            try expect(session.remaining == 16.25, "Extend running rest without losing offset")
            session.skip()
            now = 4
            session.pause()
            now = 94
            session.resume()
            now = 98.5
            session.tick()
            try expect(session.phase == .finished && session.completed == [7] && session.elapsed == 8.5, "Exclude pause and skipped time")
            let restored = FlipCountSession()
            if let value = journal.snapshot(id: x.id) { restored.restore(value) }
            try expect(restored.phase == .finished && journal.records.isEmpty, "Pending confirmation survives reopening")
            try expect(!journal.record(restored, counts: [0]) && !journal.record(restored, counts: [-1]), "Reject invalid amounts")
            try expect(journal.record(restored, counts: [6]), "Save actual completed amount")
            try expect(restored.completed == [6], "Summary should reflect the corrected amount on reopen")
            try expect(!journal.record(session, counts: [7]), "Prevent duplicates by run ID")
            let saved = TrainingJournal(defaults: defaults).records
            try expect(saved.count == 1 && saved[0].items[0].count == 6 && saved[0].seconds == 9, "Persist corrected amount and elapsed")
            try expect(journal.snapshot(id: x.id) == nil, "Confirmed workouts are no longer pending")
            journal.clear()
            try expect(!journal.record(restored, counts: [6]), "Clearing history cannot make a recorded run pending again")
            try expect(TrainingJournal(defaults: defaults).records.isEmpty, "Clear history")
        }
        print("PASS skipped time, manual correction, single confirmation and clear history")
    }

    @MainActor
    private static func testSingleRecordDeletion() throws {
        try withDefaults { defaults in
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
            let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
            func entry(_ offset: Double, _ duration: Int) -> TrainingRecord {
                TrainingRecord(id: UUID(), name: "深蹲", timestamp: midnight.addingTimeInterval(offset),
                               seconds: duration, items: [.init(name: "深蹲", timed: false, interval: nil, count: 8)])
            }
            let newest = entry(10, 25)
            let target = entry(10, 25)
            let first = entry(0, 15)
            let yesterday = entry(-1, 60)
            let fixture = [newest, target, first, yesterday]
            defaults.set(try JSONEncoder().encode(fixture), forKey: "studio.history.v1")
            let journal = TrainingJournal(defaults: defaults)
            @MainActor func today() -> [TrainingRecord] { journal.records(on: midnight, calendar: calendar) }
            try expect(today().count == 3, "Today must start at local midnight")
            try expect(journal.delete(id: target.id), "Delete the selected entry even when another looks identical")
            try expect(!journal.delete(id: target.id), "Repeated deletion must leave surrounding entries intact")
            try expect(today().map(\.id) == [newest.id, first.id] && today().reduce(0) { $0 + $1.seconds } == 40,
                       "Daily list, count and duration should immediately reflect deletion")
            try expect(TrainingJournal(defaults: defaults).records.map(\.id) == [newest.id, first.id, yesterday.id],
                       "Deleting a single row preserves order and persists on relaunch")
            try expect(journal.delete(id: yesterday.id) && today().count == 2, "Older deletion cannot change today's total")
            try expect(journal.delete(id: newest.id) && journal.delete(id: first.id), "Delete through last row")
            try expect(today().isEmpty && TrainingJournal(defaults: defaults).records.isEmpty, "Persist empty history")
        }
        print("PASS single record deletion, identical rows, daily totals, local midnight and persistence")
    }

    @MainActor
    private static func testDiscardTrainingProgress() throws {
        try withDefaults { defaults in
            let studio = FlipCountSettings(defaults: defaults)
            let exercise = studio.exercises[0]
            let plan = studio.plans[0].workout(in: studio.exercises)!
            let session = studio.session(for: exercise.id)
            let other = studio.session(for: plan.id)
            other.start(plan)
            other.pause()
            defer { other.reset() }
            session.start(exercise)
            let previous = session.runID
            studio.discardProgress(for: exercise.id, runID: previous)
            try expect(session.phase == .idle && studio.journal.snapshot(id: exercise.id) == nil,
                       "Stopping an active row removes its checkpoint")
            session.start(exercise)
            session.pause()
            studio.discardProgress(for: exercise.id, runID: previous)
            try expect(session.isPaused && session.isActive, "A stale confirmation must not affect a replacement run")
            while session.isActive { session.skip() }
            try expect(studio.journal.record(session, counts: [4]), "Save one run")
            let saved = session.runID
            session.start(exercise)
            session.pause()
            while session.isActive { session.skip() }
            try expect(studio.journal.delete(id: saved) && studio.journal.snapshot(id: exercise.id)?.runID == session.runID,
                       "A history deletion must not affect pending progress for the same workout")
            studio.discardProgress(for: exercise.id, runID: session.runID)
            let reopened = FlipCountSettings(defaults: defaults)
            try expect(reopened.sessions[exercise.id] == nil && reopened.sessions[plan.id]?.runID == other.runID,
                       "Discard only the chosen pending result")
            try expect(reopened.exercise(id: exercise.id) == exercise && reopened.workout(id: plan.id) == plan,
                       "Keep templates and plans intact")
        }
        print("PASS isolated progress deletion, stale confirmation and independent history")
    }

    @MainActor
    private static func testStudioPreferences() throws {
        try withDefaults { defaults in
            let studio = FlipCountSettings(defaults: defaults)
            try expect(studio.exercises.count == 6 && studio.plans.count == 2, "New library presets")
            try expect(studio.options.theme == .light && !studio.options.sound, "Light and silent by default")
            studio.options.theme = .system
            studio.options.layout = .mini
            studio.options.flip = false
            studio.options.sound = true
            let restored = StudioOptions(defaults: defaults)
            try expect(restored.theme == .system && restored.layout == .mini && !restored.flip && restored.sound,
                       "Restore presentation settings")
        }
        print("PASS fresh install and appearance persistence")
    }
}
