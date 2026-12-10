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
        VStack(spacing: 0) {
            GeometryReader { geometry in
                let headingSize = min(48, max(24, min(geometry.size.width * 0.065, geometry.size.height * 0.12)))

                VStack(spacing: 12) {
                    VStack(spacing: 6) {
                        Text(groupTitle)
                            .font(.system(size: headingSize, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .accessibilityAddTraits(.isHeader)

                        Text(phaseDescription)
                            .font(.system(size: max(14, headingSize * 0.5), weight: .medium))
                            .foregroundStyle(settings.appearance.foregroundColor.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(settings.appearance.foregroundColor)

                    if session.isInCountdown {
                        countdownDisplay
                    } else {
                        FlipNumberDisplayView(
                            displayString: session.displayString,
                            settings: settings.appearance,
                            digitCount: 3,
                            colonCount: 0
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(settings.appearance.backgroundColor)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                showSettings = true
            }

            controlBar
        }
        .frame(minWidth: 360, minHeight: 280)
        .sheet(isPresented: $showSettings) {
            FlipCountSettingsView(settings: settings)
        }
        .preventIdleSleepWhilePresented()
    }

    private var countdownDisplay: some View {
        GeometryReader { geometry in
            let diameter = ClockLayout.restRingDiameter(
                in: CGSize(width: max(0, geometry.size.width - 16), height: max(0, geometry.size.height - 16)),
                fontSize: settings.appearance.fontSize
            )

            RestCountdownRingView(
                seconds: session.restDisplaySeconds,
                progress: session.restProgress,
                diameter: diameter,
                foregroundColor: settings.appearance.foregroundColor,
                trackColor: settings.appearance.foregroundColor.opacity(0.22)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var groupTitle: String {
        switch session.phase {
        case .idle, .preparing:
            "即将开始第 1 / \(settings.totalSets) 组"
        case .counting:
            "第 \(session.currentSet) / \(settings.totalSets) 组"
        case .resting:
            "下一组 \(session.currentSet + 1) / \(settings.totalSets)"
        case .finished:
            "全部 \(settings.totalSets) 组完成"
        }
    }

    private var phaseDescription: String {
        switch session.phase {
        case .idle, .counting:
            "每组 \(settings.repsPerSet) 次 · 每次 \(String(format: "%.1f", settings.countInterval)) 秒"
        case .preparing:
            "准备"
        case .resting:
            "组间休息 · 第 \(session.currentSet) 组已完成"
        case .finished:
            "训练完成"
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
            "等待开始"
        case .preparing:
            "准备开始 · \(session.restDisplaySeconds) 秒"
        case .counting:
            "计数中 · \(session.currentRep) / \(settings.repsPerSet) 次"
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
