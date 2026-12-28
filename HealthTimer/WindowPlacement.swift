import AppKit
import SwiftUI

struct WindowPlacement: Codable, Equatable {
    var standard: CGRect?
    var mini: CGRect?
    var wasMini = false
    var defaultLayout: StudioLayout?

    func openingLayout(default layout: StudioLayout) -> StudioLayout {
        // 关闭后若用户更改了默认窗口模式，优先使用新设置。
        guard layout == defaultLayout else { return layout }
        if wasMini { return .mini }
        return layout == .mini ? .normal : layout
    }

    // 使用桌面全局坐标，避免系统将副屏上的位置按比例映射到打开窗口的屏幕。
    func frame(mini: Bool, screens: [CGRect], fallback: CGRect?) -> CGRect? {
        guard let saved = mini ? self.mini : standard, !saved.isEmpty else { return nil }
        // 横跨两块屏幕或贴近屏幕边缘时，保留用户摆放的位置。
        let titleBar = CGPoint(x: saved.midX, y: saved.maxY - 1)
        if screens.contains(where: {
            $0.contains(titleBar) && saved.width <= $0.width && saved.height <= $0.height
        }) { return saved }
        // 屏幕断开或分辨率变更时，尽量保留原大小并让标题栏可见。
        let screen = screens.filter { $0.intersects(saved) }.max {
            $0.intersection(saved).area < $1.intersection(saved).area
        } ?? fallback
        guard let screen else { return nil }
        let width = min(saved.width, screen.width)
        let height = min(saved.height, screen.height)
        return CGRect(x: min(max(saved.minX, screen.minX), screen.maxX - width),
                      y: min(max(saved.minY, screen.minY), screen.maxY - height),
                      width: width, height: height)
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}

struct ChildWindowPlacement: NSViewRepresentable {
    let settings: FlipCountSettings
    let workoutID: UUID?
    var mini = false

    func makeNSView(context: Context) -> Host { Host(self) }

    func updateNSView(_ view: Host, context: Context) {
        guard view.mini != mini else { return }
        view.mini = mini
        view.schedulePlacement()
    }

    final class Host: NSView {
        private let settings: FlipCountSettings
        private let workoutID: UUID?
        private var placement = WindowPlacement()
        private var appliedMini: Bool?
        var mini: Bool

        init(_ configuration: ChildWindowPlacement) {
            settings = configuration.settings
            workoutID = configuration.workoutID
            mini = configuration.mini
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            appliedMini = nil
            guard let window else { return }
            placement = settings.windowPlacement(for: workoutID)
            center.addObserver(self, selector: #selector(close), name: NSWindow.willCloseNotification, object: window)
            center.addObserver(self, selector: #selector(save), name: NSApplication.willTerminateNotification, object: nil)
            center.addObserver(self, selector: #selector(save), name: NSWindow.willEnterFullScreenNotification, object: window)
            center.addObserver(self, selector: #selector(schedulePlacement), name: NSWindow.didExitFullScreenNotification, object: window)
            schedulePlacement()
        }

        // 等 SwiftUI 完成初始窗口布局。后续刷新和重新激活窗口均不移动它。
        @objc func schedulePlacement() {
            DispatchQueue.main.async { [weak self] in self?.apply() }
        }

        private func apply() {
            guard let window, !window.styleMask.contains(.fullScreen), appliedMini != mini else { return }
            if appliedMini != nil {
                capture(window)
            } else if mini, placement.standard == nil {
                placement.standard = window.frame
            }
            appliedMini = mini
            if workoutID != nil { window.level = mini ? .floating : .normal }
            if let frame = placement.frame(mini: mini, screens: NSScreen.screens.map(\.visibleFrame),
                                           fallback: (window.screen ?? NSScreen.main)?.visibleFrame) {
                window.setFrame(frame, display: true)
            } else if mini {
                var frame = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 392, height: 286))
                frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
                window.setFrame(frame, display: true)
            }
        }

        private func capture(_ window: NSWindow) {
            if appliedMini == true { placement.mini = window.frame }
            else { placement.standard = window.frame }
        }

        @objc private func save() {
            guard let window, let appliedMini, !window.styleMask.contains(.fullScreen) else { return }
            capture(window)
            placement.wasMini = appliedMini
            placement.defaultLayout = settings.options.layout
            settings.saveWindowPlacement(placement, for: workoutID)
        }

        @objc private func close() {
            save()
            NotificationCenter.default.removeObserver(self)
        }
    }
}
