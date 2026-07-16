//
//  FlipCountView.swift
//  HealthTimer
//

import SwiftUI

struct FlipCountView: View {
    @State private var settings = FlipCountSettings()
    @State private var session = FlipCountSession()
    @State private var showSettings = false

    var body: some View {
        @Bindable var session = session

        VStack(spacing: 0) {
            ZStack {
                FlipNumberDisplayView(
                    displayString: session.displayString,
                    settings: settings.appearance,
                    digitCount: 3,
                    colonCount: 0
                )
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    showSettings = true
                }

                if session.isInCountdown {
                    restOverlay
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            controlBar
        }
        .sheet(isPresented: $showSettings) {
            FlipCountSettingsView(settings: settings)
        }
        .preventIdleSleepWhilePresented()
    }

    private var restOverlay: some View {
        GeometryReader { geometry in
            let diameter = ClockLayout.restRingDiameter(
                in: geometry.size,
                fontSize: settings.appearance.fontSize
            )

            ZStack {
                settings.appearance.backgroundColor

                VStack(spacing: diameter * 0.1) {
                    Text(session.phase == .preparing ? "准备" : "休息")
                        .font(.system(size: diameter * 0.12, weight: .medium))
                        .foregroundStyle(settings.appearance.foregroundColor.opacity(0.7))

                    RestCountdownRingView(
                        seconds: session.restDisplaySeconds,
                        progress: session.restProgress,
                        diameter: diameter,
                        foregroundColor: settings.appearance.foregroundColor,
                        trackColor: settings.appearance.foregroundColor.opacity(0.22)
                    )

                    Text(
                        session.phase == .preparing
                            ? "即将开始第 1 / \(settings.totalSets) 组"
                            : "第 \(session.currentSet) / \(settings.totalSets) 组"
                    )
                        .font(.system(size: diameter * 0.08, weight: .semibold))
                        .foregroundStyle(settings.appearance.foregroundColor.opacity(0.6))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            showSettings = true
        }
    }

    private var controlBar: some View {
        HStack(spacing: 16) {
            Text(statusText)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            if session.phase == .idle || session.phase == .finished {
                Button("开始") {
                    session.start(settings: settings)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: [])
            } else {
                Button("暂停") {
                    session.pause()
                }
                .buttonStyle(.bordered)
            }

            Button("重置") {
                session.reset()
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var statusText: String {
        switch session.phase {
        case .idle:
            "第 1 / \(settings.totalSets) 组 · 每组 \(settings.repsPerSet) 次"
        case .preparing:
            "准备开始 · \(session.restDisplaySeconds) 秒"
        case .counting:
            "第 \(session.currentSet) / \(settings.totalSets) 组 · 计数中"
        case .resting:
            "组间休息 · \(session.restDisplaySeconds) 秒"
        case .finished:
            "全部 \(settings.totalSets) 组完成"
        }
    }
}

#Preview {
    FlipCountView()
        .frame(width: 560, height: 280)
}
