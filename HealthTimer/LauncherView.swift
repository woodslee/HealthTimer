//
//  LauncherView.swift
//  HealthTimer
//

import SwiftUI

struct LauncherView: View {
    let settings: FlipCountSettings
    @Environment(\.openWindow) private var openWindow
    @State private var editor: Editor?
    @State private var createdID: UUID?
    @State private var pendingDeletion: ExerciseTemplate?
    @State private var dropTarget: UUID?

    private struct Editor: Identifiable {
        let exercise: ExerciseTemplate
        let creating: Bool
        var id: UUID { exercise.id }
    }

    private let columns = [GridItem(.adaptive(minimum: 132), spacing: 14)]

    var body: some View {
        VStack(spacing: 0) {
            Text("HealthTimer")
                .font(.title2.weight(.semibold))
                .padding(.top, 18)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    LauncherTile(title: "计时器", icon: "clock.fill", tint: .blue, detail: "翻页时钟") {
                        openWindow(id: "timer")
                    }
                    ForEach(settings.exercises) { exercise in
                        exerciseTile(exercise)
                    }
                    LauncherTile(title: "添加功能", icon: "plus", tint: .accentColor, detail: nil) {
                        editor = Editor(exercise: .newExercise(), creating: true)
                    }
                }
                .padding(22)
                .animation(.default, value: settings.exercises.map(\.id))
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(minWidth: 360, maxWidth: .infinity, minHeight: 240, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(item: $editor, onDismiss: openCreatedExercise) { item in
            FlipCountSettingsView(settings: settings, exercise: item.exercise, creating: item.creating) {
                if item.creating { createdID = item.id }
            }
        }
        .alert("删除「\(pendingDeletion?.name ?? "")」？", isPresented: Binding(
            get: { pendingDeletion != nil },
            set: { if !$0 { pendingDeletion = nil } }
        ), presenting: pendingDeletion) { exercise in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) { settings.delete(exercise.id) }
        } message: { _ in
            Text("将删除这个动作及其训练参数，并关闭对应的训练窗口。此操作无法撤销。")
        }
    }

    private func openCreatedExercise() {
        guard let createdID else { return }
        self.createdID = nil
        openWindow(id: "exercise", value: createdID)
    }

    private func exerciseTile(_ exercise: ExerciseTemplate) -> some View {
        LauncherTile(title: exercise.name, icon: exercise.icon.rawValue, tint: exercise.icon.tint,
                     detail: "\(exercise.totalSets) 组 · 每组 \(exercise.repsPerSet) 次") {
            openWindow(id: "exercise", value: exercise.id)
        }
        .help("\(exercise.name) · 右键管理，拖动排序")
        .contextMenu {
            Button("编辑动作…", systemImage: "slider.horizontal.3") {
                editor = Editor(exercise: exercise, creating: false)
            }
            Button("复制动作…", systemImage: "doc.on.doc") {
                editor = Editor(exercise: settings.duplicateDraft(of: exercise), creating: true)
            }
            let exercises = settings.exercises
            if let index = exercises.firstIndex(where: { $0.id == exercise.id }) {
                Divider()
                Button("前移", systemImage: "arrow.left") {
                    settings.move(exercise.id, to: exercises[index - 1].id)
                }
                .disabled(index == 0)
                Button("后移", systemImage: "arrow.right") {
                    settings.move(exercise.id, to: exercises[index + 1].id)
                }
                .disabled(index == exercises.count - 1)
            }
            Divider()
            Button("删除动作…", systemImage: "trash", role: .destructive) {
                pendingDeletion = exercise
            }
        }
        .draggable(exercise.id.uuidString)
        .overlay {
            if dropTarget == exercise.id {
                RoundedRectangle(cornerRadius: 15).strokeBorder(Color.accentColor, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: String.self) { values, _ in
            dropTarget = nil
            guard let value = values.first, let id = UUID(uuidString: value),
                  settings.exercise(id: id) != nil else { return false }
            settings.move(id, to: exercise.id)
            return true
        } isTargeted: { targeted in
            if targeted { dropTarget = exercise.id }
            else if dropTarget == exercise.id { dropTarget = nil }
        }
    }
}

private struct LauncherTile: View {
    let title: String
    let icon: String
    let tint: Color
    let detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 29, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(height: 36)
                    .padding(.bottom, 3)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(detail == nil ? Color.accentColor : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 112)
            .background {
                let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
                if detail == nil {
                    shape.strokeBorder(.secondary.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                } else {
                    shape.fill(Color(nsColor: .controlBackgroundColor))
                        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
                        .overlay(shape.strokeBorder(.primary.opacity(0.08)))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(detail ?? "")
    }
}

#Preview {
    LauncherView(settings: FlipCountSettings()).frame(width: 520, height: 342)
}
