import SwiftUI

@main
struct HealthTimerApp: App {
    @State private var settings = FlipCountSettings()

    var body: some Scene {
        Window("训练中心", id: "launcher") {
            LauncherView(settings: settings)
                .preferredColorScheme(settings.options.theme.colorScheme)
        }
        .defaultSize(width: 800, height: 576)
        .windowResizability(.contentMinSize)

        WindowGroup("翻页时钟", id: "timer") {
            TimerContentView(settings: settings)
                .preferredColorScheme(settings.options.theme.colorScheme)
        }
        .defaultSize(width: 560, height: 240)

        WindowGroup("训练", id: "exercise", for: UUID.self) { $id in
            ExerciseWindow(settings: settings, id: id)
        }
        .defaultSize(width: 760, height: 510)
        .windowResizability(.contentMinSize)
        .commandsRemoved()
    }
}

private struct ExerciseWindow: View {
    let settings: FlipCountSettings
    let id: UUID?
    @State private var session: FlipCountSession?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let id, let workout = settings.workout(id: id) {
            Group {
                if let session {
                    FlipCountView(settings: settings, template: workout, session: session)
                        .id(id)
                } else {
                    Color.clear.onAppear { session = settings.session(for: id) }
                }
            }
            .navigationTitle(workout.name)
        } else {
            Color.clear.onAppear { dismiss() }
        }
    }
}
