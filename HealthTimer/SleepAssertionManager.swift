//
//  SleepAssertionManager.swift
//  HealthTimer
//

import AppKit
import SwiftUI

/// 功能窗口打开时禁止系统因空闲而休眠 / 锁屏 / 进入屏保；全部关闭后恢复。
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
            reason: "HealthTimer 功能窗口打开中"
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
    func body(content: Content) -> some View {
        content
            .onAppear { SleepAssertionManager.shared.acquire() }
            .onDisappear { SleepAssertionManager.shared.release() }
    }
}

extension View {
    /// 本视图所在窗口打开期间禁止系统空闲锁屏 / 屏保 / 休眠。
    func preventIdleSleepWhilePresented() -> some View {
        modifier(PreventIdleSleepModifier())
    }
}
