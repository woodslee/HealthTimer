import AppKit
import SwiftUI

struct FlipCountView: View {
    let settings: FlipCountSettings
    let template: Workout
    let session: FlipCountSession
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showSettings = false
    @State private var editing: ExerciseTemplate?
    @State private var confirmReset = false
    @State private var layout: StudioLayout
    @State private var lastMove = Date.now
    @State private var hidden = false
    @State private var flash = 0

    init(settings: FlipCountSettings, template: Workout, session: FlipCountSession) {
        self.settings = settings
        self.template = template
        self.session = session
        _layout = State(initialValue: settings.options.layout)
    }

    private var palette: StudioPalette { StudioPalette(scheme) }
    private var exercise: ExerciseTemplate { session.exercise ?? template.exercises[0] }
    private var accent: Color { session.isRest ? palette.rest : palette.accent }
    private var controlsHidden: Bool { layout == .focus && session.running && hidden }
    private var cue: [Int] { [session.index, session.currentSet, session.currentRep, session.stageIndex] }

    var body: some View {
        let display = palette.display(settings)
        GeometryReader { geo in
            let compact = geo.size.height < 410 || geo.size.width < 535
            VStack(spacing: 0) {
                header(compact: compact)
                    .padding(.horizontal, compact ? 12 : 22)
                    .frame(height: compact ? 42 : 57)
                if session.phase == .finished {
                    TrainingSummaryView(settings: settings, session: session, compact: compact) {
                        session.start(template)
                    }
                    .id(session.runID)
                } else {
                    Group {
                        if session.upcomingSet != nil {
                            BreakReadout(session: session, accent: accent, compact: compact)
                        } else {
                            ExerciseReadout(exercise: exercise, session: session, appearance: display,
                                            accent: accent, compact: compact)
                                .id(exercise.id)
                        }
                    }
                    .padding(.horizontal, geo.size.width * (compact ? 0.06 : 0.09))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { toggleFocus() }
                    footer(compact: compact)
                        .opacity(controlsHidden ? 0 : 1)
                        .allowsHitTesting(!controlsHidden)
                }
            }
            .foregroundStyle(display.foregroundColor)
            .background(display.backgroundColor.ignoresSafeArea())
            .overlay {
                Rectangle().stroke(accent, lineWidth: 8)
                    .phaseAnimator([false, true], trigger: flash) { view, on in
                        view.opacity(on ? 0.55 : 0)
                    } animation: { on in
                        on ? .linear(duration: 0.045) : .easeOut(duration: 0.26)
                    }
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: controlsHidden)
            .onContinuousHover { phase in
                if layout == .focus, case .active = phase { reveal() }
            }
        }
        .frame(minWidth: 360, minHeight: 280)
        .background(TrainingWindowMode(layout: layout))
        .preventIdleSleep(while: session.running)
        .preferredColorScheme(settings.options.theme.colorScheme)
        .sheet(isPresented: $showSettings) {
            if let current = editing {
                FlipCountSettingsView(settings: settings, exercise: current, trainingActive: session.isActive) {
                    session.reset()
                }
            } else {
                StudioSettingsView(settings: settings, onEdit: template.isPlan || session.phase == .finished ? nil : {
                    editing = settings.exercise(id: template.id)
                })
            }
        }
        .confirmationDialog("重置本轮训练？", isPresented: $confirmReset) {
            Button("重置", role: .destructive) { session.reset() }
        } message: { Text("当前进度将被清除，已保存的记录不受影响。") }
        .onExitCommand { layout = .normal }
        .onChange(of: settings.options.layout) { _, mode in layout = mode }
        .onChange(of: layout) { _, _ in reveal() }
        .onChange(of: session.running) { _, _ in reveal() }
        .task(id: lastMove) {
            guard layout == .focus, session.running else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            hidden = true
        }
        .onChange(of: cue) { _, _ in
            guard session.phase == .counting, session.running else { return }
            if settings.options.sound { NSSound(named: "Tink")?.play() }
            if settings.options.pulse && !reduceMotion {
                flash += 1
            }
        }
        .onChange(of: session.phase) { _, phase in
            if settings.options.sound && (session.isRest || phase == .finished) {
                NSSound(named: "Glass")?.play()
            }
        }
        .onDisappear {
            if session.recorded { session.reset() } else { session.pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in session.pause() }
    }

    private func reveal() {
        hidden = false
        lastMove = .now
    }

    private func toggleFocus() { layout = layout == .normal ? .focus : .normal }

    private func header(compact: Bool) -> some View {
        HStack(spacing: compact ? 4 : 9) {
            Image(systemName: exercise.icon.rawValue)
                .font(.system(size: compact ? 16 : 22, weight: .semibold))
                .foregroundStyle(palette.accent)
            VStack(alignment: .leading, spacing: 2) {
                if template.isPlan, !compact {
                    let plan = session.workout ?? template
                    Text("\(plan.name) · \(session.index + 1)/\(plan.exercises.count)")
                        .font(.caption).opacity(0.7)
                }
                Text(exercise.name).font(.system(size: compact ? 14 : 19, weight: .bold))
            }
            .lineLimit(1).truncationMode(.tail)
            .frame(maxWidth: compact ? 98 : 170, alignment: .leading)
            Spacer(minLength: 0)
            HStack(spacing: compact ? 0 : 6) {
                if !compact { ThemeButton(options: settings.options) }
                StudioButton("训练中心", symbol: "square.grid.2x2") { openWindow(id: "launcher") }
                StudioButton("训练设置", symbol: "slider.horizontal.3") {
                    session.pause()
                    editing = nil
                    showSettings = true
                }
                StudioButton(layout == .normal ? "进入专注" : "恢复标准窗口",
                             symbol: layout == .normal ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left") {
                    toggleFocus()
                }
                .contextMenu {
                    ForEach(StudioLayout.allCases, id: \.self) { mode in
                        Button(mode.rawValue) { layout = mode }
                    }
                }
            }
            .opacity(controlsHidden ? 0 : 0.8)
            .allowsHitTesting(!controlsHidden)
        }
        .overlay {
            if session.phase != .finished {
                Text("第 \(session.currentSet) / \(exercise.totalSets) \(exercise.mode == .interval ? "轮" : "组")")
                    .font(.system(size: compact ? 14 : 18, weight: .semibold)).monospacedDigit()
            }
        }
    }

    private func footer(compact: Bool) -> some View {
        let size: CGFloat = compact ? 38 : 51
        let title = session.phase == .idle ? "开始" : session.isPaused ? "继续" : "暂停"
        let skipTitle = session.isRest ? "跳过休息" : session.phase == .preparing ? "跳过准备" : "提前结束本组"
        return VStack(spacing: 0) {
            Rectangle().fill(.primary.opacity(0.13)).frame(height: 1).padding(.horizontal, 19)
            HStack(spacing: compact ? 12 : 18) {
                Button {
                    if session.isRest { session.extendRest() }
                    else { session.pause(); confirmReset = true }
                } label: {
                    Group {
                        if session.isRest { Text("+15").font(.headline) }
                        else { Image(systemName: "arrow.counterclockwise").font(.system(size: size * 0.4)) }
                    }
                    .frame(width: size, height: size).background(.primary.opacity(0.08), in: Circle())
                }
                .help(session.isRest ? "延长 15 秒" : "重置本轮")
                .accessibilityLabel(session.isRest ? "延长 15 秒" : "重置本轮")
                .disabled(!session.isActive)
                .keyboardShortcut(session.isRest ? KeyboardShortcut(.upArrow, modifiers: []) : nil)
                Button {
                    if session.phase == .idle { session.start(template) }
                    else if session.isPaused { session.resume() }
                    else { session.pause() }
                } label: {
                    Label(title, systemImage: session.running ? "pause.fill" : "play.fill")
                        .font(.system(size: compact ? 16 : 20, weight: .bold))
                        .frame(width: compact ? 135 : 184, height: size)
                        .foregroundStyle(palette.buttonText)
                        .background(accent, in: Capsule())
                }
                .keyboardShortcut(.space, modifiers: [])
                Button { session.skip() } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: size * 0.37))
                        .frame(width: size, height: size)
                        .background(.primary.opacity(0.08), in: Circle())
                }
                .disabled(!session.isActive)
                .help(skipTitle)
                .accessibilityLabel(skipTitle)
                .keyboardShortcut(session.upcomingSet != nil ? KeyboardShortcut(.rightArrow, modifiers: []) : nil)
            }
            .buttonStyle(.plain)
            .padding(.vertical, compact ? 10 : 16)
        }
    }
}

// 迷你模式只调整本窗口，返回标准模式时恢复先前位置。
private struct TrainingWindowMode: NSViewRepresentable {
    let layout: StudioLayout

    final class Host: NSView {
        var originalFrame: NSRect?
        var mini = false
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); apply() }
        func apply() {
            guard let window, !window.styleMask.contains(.fullScreen) else { return }
            if mini, originalFrame == nil {
                originalFrame = window.frame
                var frame = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 392, height: 286))
                frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
                window.level = .floating
                window.setFrame(frame, display: true)
            } else if !mini, let originalFrame {
                window.level = .normal
                window.setFrame(originalFrame, display: true)
                self.originalFrame = nil
            }
        }
    }

    func makeNSView(context: Context) -> Host { Host() }
    func updateNSView(_ view: Host, context: Context) {
        view.mini = layout == .mini
        DispatchQueue.main.async { [weak view] in view?.apply() }
    }
}
