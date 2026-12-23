//
//  FlipCountView.swift
//  HealthTimer
//

import SwiftUI

struct FlipCountView: View {
    let settings: FlipCountSettings
    @State var session = FlipCountSession()
    @State private var editing: ExerciseTemplate?

    private var exercise: ExerciseTemplate { session.exercise ?? settings.selected }
    private var appearance: FlipDisplaySettings { FlipDisplaySettings(from: settings.appearance) }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                header
                Group {
                    switch session.phase {
                    case .preparing, .resting:
                        countdown
                    case .finished:
                        completion
                    case .idle, .counting:
                        ExerciseReadout(exercise: exercise, session: session, appearance: appearance)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture(count: 2, perform: editExercise)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .foregroundStyle(appearance.foregroundColor)
            .background(appearance.backgroundColor)
            controlBar
        }
        .frame(minWidth: 360, minHeight: 280)
        .sheet(item: $editing) { draft in
            FlipCountSettingsView(settings: settings, exercise: draft, trainingActive: session.isActive) {
                session.reset()
            }
        }
        .onDisappear { session.reset() }
        .preventIdleSleepWhilePresented()
    }

    private var header: some View {
        HStack(spacing: 12) {
            if session.isActive {
                Text(exercise.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .help("\(exercise.name) · 重置后可切换动作")
            } else {
                exerciseMenu
            }
            Spacer(minLength: 0)
            Text("第 \(session.currentSet) / \(exercise.totalSets) 组  ·  每组 \(exercise.repsPerSet) 次")
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .layoutPriority(1)
        }
    }

    private var exerciseMenu: some View {
        Menu {
            ForEach(settings.exercises) { template in
                Button {
                    session.reset()
                    settings.select(template.id)
                } label: {
                    if exercise.id == template.id {
                        Label(template.name, systemImage: "checkmark")
                    } else {
                        Text(template.name)
                    }
                }
            }
            Divider()
            Button("新建动作…", systemImage: "plus") { editing = .newExercise() }
        } label: {
            HStack(spacing: 6) {
                Text(exercise.name).font(.title3.weight(.semibold))
                Image(systemName: "chevron.down").font(.caption.bold())
            }
            .foregroundStyle(appearance.foregroundColor)
            .lineLimit(1)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .help("切换或新建动作")
    }

    private var countdown: some View {
        let preparing = session.phase == .preparing
        return GeometryReader { geo in
            let diameter = ClockLayout.restRingDiameter(
                in: CGSize(width: geo.size.width * 0.45, height: geo.size.height - 16),
                fontSize: appearance.counterDisplay.fontSize
            )
            HStack(spacing: geo.size.width * 0.07) {
                RestCountdownRingView(
                    seconds: Int(ceil(session.remaining)),
                    progress: session.restProgress,
                    diameter: diameter,
                    foregroundColor: appearance.foregroundColor,
                    trackColor: appearance.foregroundColor.opacity(0.22)
                )
                VStack(alignment: .leading, spacing: 10) {
                    Text(preparing ? "准备" : "组间休息")
                        .font(.system(size: min(44, geo.size.width * 0.09), weight: .semibold))
                    Text(preparing ? "即将开始  \(exercise.stages[0].name)" : "下一组  \(session.currentSet + 1) / \(exercise.totalSets)")
                        .font(.title3)
                        .opacity(0.8)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var completion: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 46))
                .foregroundStyle(appearance.counterAccent)
            Text("训练完成").font(.largeTitle.bold())
            Text("共完成 \(exercise.totalSets) 组 · \(exercise.totalSets * exercise.repsPerSet) 次")
                .font(.title3)
        }
    }

    private var controlBar: some View {
        HStack(spacing: 12) {
            Button("动作设置", systemImage: "slider.horizontal.3", action: editExercise)
                .buttonStyle(.plain)
            Spacer()
            if session.isPaused {
                Text("已暂停").foregroundStyle(.secondary)
            }
            Button("重置") { session.reset() }
                .disabled(session.phase == .idle)
            Button {
                if session.isPaused { session.resume() }
                else if session.isActive { session.pause() }
                else { session.start(exercise) }
            } label: {
                Text(primaryActionTitle).frame(minWidth: 48)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return, modifiers: [])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var primaryActionTitle: String {
        if session.isPaused { return "继续" }
        if session.isActive { return "暂停" }
        return session.phase == .finished ? "再来一轮" : "开始"
    }

    private func editExercise() {
        session.pause()
        editing = exercise
    }
}

#Preview {
    FlipCountView(settings: FlipCountSettings()).frame(width: 560, height: 320)
}
