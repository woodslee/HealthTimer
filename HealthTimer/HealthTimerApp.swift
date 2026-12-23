//
//  HealthTimerApp.swift
//  HealthTimer
//
//  Created by wl on 2026/5/26.
//

import SwiftUI

@main
struct HealthTimerApp: App {
    @State private var settings = FlipCountSettings()

    var body: some Scene {
        WindowGroup("功能", id: "launcher") {
            LauncherView(settings: settings)
        }
        .defaultSize(width: 520, height: settings.exercises.count > 4 ? 454 : 342)

        WindowGroup("计时器", id: "timer") {
            TimerContentView()
        }
        .defaultSize(width: 560, height: 240)
        .windowResizability(.automatic)

        WindowGroup("训练", id: "exercise", for: UUID.self) { $id in
            ExerciseWindow(settings: settings, id: id)
        }
        .defaultSize(width: 560, height: 320)
        .windowResizability(.automatic)
        .commandsRemoved()
    }
}

private struct ExerciseWindow: View {
    let settings: FlipCountSettings
    let id: UUID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let id, let exercise = settings.exercise(id: id) {
            FlipCountView(settings: settings, template: exercise)
                .id(id)
                .navigationTitle(exercise.name)
        } else {
            // 关闭已删除动作的窗口，包括系统恢复的旧窗口。
            Color.clear.onAppear { dismiss() }
        }
    }
}
