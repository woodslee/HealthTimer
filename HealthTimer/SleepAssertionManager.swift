//
//  SleepAssertionManager.swift
//  HealthTimer
//

import AppKit
import SwiftUI

/// 各个正在计时的窗口共享同一份防空闲休眠请求。
@MainActor
final class SleepAssertionManager {
    static let shared = SleepAssertionManager()

    private var activity: NSObjectProtocol?
    private var retainCount = 0

    func acquire() {
        retainCount += 1
        guard activity == nil else { return }

        activity = ProcessInfo.processInfo.beginActivity(
            options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled],
            reason: "HealthTimer 训练中或时钟常亮"
        )
    }

    func release() {
        retainCount = max(0, retainCount - 1)
        guard retainCount == 0, let activity else { return }

        ProcessInfo.processInfo.endActivity(activity)
        self.activity = nil
    }
}

struct PreventIdleSleepModifier: ViewModifier {
    let active: Bool
    @State private var acquired = false

    private func update(_ needed: Bool) {
        guard acquired != needed else { return }
        acquired = needed
        if needed { SleepAssertionManager.shared.acquire() }
        else { SleepAssertionManager.shared.release() }
    }

    func body(content: Content) -> some View {
        content
            .onAppear { update(active) }
            .onChange(of: active) { _, value in update(value) }
            .onDisappear { update(false) }
    }
}

extension View {
    func preventIdleSleep(while active: Bool) -> some View {
        modifier(PreventIdleSleepModifier(active: active))
    }
}
