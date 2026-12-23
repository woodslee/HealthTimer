//
//  HealthTimerApp.swift
//  HealthTimer
//
//  Created by wl on 2026/5/26.
//

import SwiftUI

@main
struct HealthTimerApp: App {
    // 首次打开计数器时才迁移旧设置，各窗口共享动作模板。
    private static let counterSettings = FlipCountSettings()

    var body: some Scene {
        WindowGroup("功能", id: "launcher") {
            LauncherView()
        }
        .defaultSize(width: 480, height: 320)

        WindowGroup("计时器", id: "timer") {
            TimerContentView()
        }
        .defaultSize(width: 560, height: 240)
        .windowResizability(.automatic)

        WindowGroup("计数器", id: "counter") {
            FlipCountView(settings: Self.counterSettings)
        }
        .defaultSize(width: 560, height: 320)
        .windowResizability(.automatic)
    }
}
