import SwiftUI

struct FlipDigitView: View {
    let digits: String
    let foreground: Color
    let cardColor: Color
    var animatesFlip = true
    var animateLastDigit = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var previous: String?
    @State private var progress: Double = 0
    @State private var transition = 0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let shape = RoundedRectangle(cornerRadius: size.height * 0.065, style: .continuous)
            ZStack {
                shape.fill(cardColor)
                VStack(spacing: 0) {
                    pane(digits, top: true, size: size)
                    pane(previous ?? digits, top: false, size: size)
                }
                if let previous {
                    VStack(spacing: 0) {
                        pane(previous, top: true, size: size)
                            .rotation3DEffect(.degrees(-90 * progress), axis: (1, 0, 0), anchor: .bottom, perspective: 0.5)
                        pane(digits, top: false, size: size)
                            .rotation3DEffect(.degrees(90 * (1 - progress)), axis: (1, 0, 0), anchor: .top, perspective: 0.5)
                    }
                    .id(transition)
                    .transition(.identity)
                }
                Rectangle().fill(.black.opacity(0.31)).frame(height: max(1, size.height * 0.009))
            }
            .frame(width: size.width, height: size.height)
            .clipShape(shape)
            .overlay(shape.strokeBorder(foreground.opacity(0.10), lineWidth: 1))
            .shadow(color: .black.opacity(0.10), radius: size.height * 0.032, y: size.height * 0.018)
        }
        .onChange(of: digits) { old, new in
            transition += 1
            // 保留时钟的刷新节奏：秒个位变化时直接更新，十位变化时整张牌翻动。
            let shouldFlip = animateLastDigit || old.dropLast() != new.dropLast()
            previous = animatesFlip && !reduceMotion && shouldFlip ? old : nil
        }
        .onChange(of: animatesFlip) { _, enabled in if !enabled { previous = nil } }
        .task(id: transition) {
            guard previous != nil else { return }
            // 中断时 SwiftUI 会取消旧任务，最终牌面始终直接取自计时器。
            progress = 0
            await Task.yield()
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.18)) { progress = 1 }
            do { try await Task.sleep(for: .milliseconds(185)) } catch { return }
            if !Task.isCancelled { previous = nil }
        }
    }

    private func pane(_ value: String, top: Bool, size: CGSize) -> some View {
        ZStack {
            cardColor
            LinearGradient(colors: [.white.opacity(top ? 0.055 : 0.02), .black.opacity(top ? 0.025 : 0.012)],
                           startPoint: .top, endPoint: .bottom)
            Text(verbatim: value)
                .font(.system(size: value.count == 2 ? size.width * 0.66 : size.height * 0.84, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(foreground)
                .fixedSize()
                .offset(y: size.height * (top ? 0.25 : -0.25))
        }
        .frame(width: size.width, height: size.height / 2)
        .clipped()
    }
}

struct FlipColonView: View {
    let foreground: Color

    var body: some View {
        GeometryReader { geo in
            let dot = geo.size.height * 0.065
            VStack(spacing: geo.size.height * 0.21) {
                Circle().frame(width: dot, height: dot)
                Circle().frame(width: dot, height: dot)
            }
            .foregroundStyle(foreground.opacity(0.8))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
