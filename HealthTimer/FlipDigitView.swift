//
//  FlipDigitView.swift
//  HealthTimer
//

import SwiftUI

struct FlipDigitView: View {
    let character: Character
    let foreground: Color
    let cardColor: Color
    /// 为 false 时仅更新数字，不播放翻页动画
    let animatesFlip: Bool

    @State private var displayed: Character
    @State private var previous: Character?
    @State private var flipProgress: CGFloat = 0

    init(
        character: Character,
        foreground: Color,
        cardColor: Color,
        animatesFlip: Bool = true
    ) {
        self.character = character
        self.foreground = foreground
        self.cardColor = cardColor
        self.animatesFlip = animatesFlip
        _displayed = State(initialValue: character)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let fontSize = height * 0.72

            ZStack {
                cardBackground(width: width, height: height)

                VStack(spacing: 0) {
                    halfPane(
                        char: displayed,
                        part: .top,
                        width: width,
                        height: height / 2,
                        fontSize: fontSize
                    )
                    Rectangle()
                        .fill(Color.black.opacity(0.55))
                        .frame(height: max(1, height * 0.012))
                    halfPane(
                        char: displayed,
                        part: .bottom,
                        width: width,
                        height: height / 2,
                        fontSize: fontSize
                    )
                }

                if let previous, flipProgress > 0 {
                    let incoming = character
                    flipOverlay(
                        oldChar: previous,
                        newChar: incoming,
                        width: width,
                        height: height,
                        fontSize: fontSize
                    )
                }
            }
        }
        .aspectRatio(0.62, contentMode: .fit)
        .onChange(of: character) { _, newValue in
            guard newValue != displayed else { return }
            if animatesFlip {
                let oldChar = displayed
                previous = oldChar
                flipProgress = 0
                withAnimation(.easeInOut(duration: 0.45)) {
                    flipProgress = 1
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
                    displayed = newValue
                    previous = nil
                    flipProgress = 0
                }
            } else {
                previous = nil
                flipProgress = 0
                displayed = newValue
            }
        }
    }

    private func cardBackground(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: height * 0.06, style: .continuous)
            .fill(cardColor)
            .shadow(color: .black.opacity(0.35), radius: height * 0.03, y: height * 0.015)
            .overlay {
                RoundedRectangle(cornerRadius: height * 0.06, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            }
    }

    @ViewBuilder
    private func flipOverlay(
        oldChar: Character,
        newChar: Character,
        width: CGFloat,
        height: CGFloat,
        fontSize: CGFloat
    ) -> some View {
        let half = height / 2
        VStack(spacing: 0) {
            halfPane(char: oldChar, part: .top, width: width, height: half, fontSize: fontSize)
                .rotation3DEffect(
                    .degrees(Double(flipProgress) * -90),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .bottom,
                    perspective: 0.55
                )
                .zIndex(2)

            halfPane(char: newChar, part: .bottom, width: width, height: half, fontSize: fontSize)
                .rotation3DEffect(
                    .degrees(90 - Double(flipProgress) * 90),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .top,
                    perspective: 0.55
                )
                .zIndex(1)

            Spacer(minLength: half)
        }
        .allowsHitTesting(false)
    }

    private func halfPane(
        char: Character,
        part: FlipPanePart,
        width: CGFloat,
        height: CGFloat,
        fontSize: CGFloat
    ) -> some View {
        ZStack {
            cardColor
            digitText(String(char), fontSize: fontSize)
                .offset(y: part == .top ? height / 2 : -height / 2)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private func digitText(_ text: String, fontSize: CGFloat) -> some View {
        Text(text)
            .font(flipFont(size: fontSize))
            .foregroundStyle(foreground.opacity(0.88))
            .monospacedDigit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func flipFont(size: CGFloat) -> Font {
        if NSFont(name: "HelveticaNeue-Medium", size: size) != nil {
            return .custom("HelveticaNeue-Medium", size: size)
        }
        return .system(size: size, weight: .medium, design: .default)
    }

    private enum FlipPanePart {
        case top, bottom
    }
}

struct FlipColonView: View {
    /// 相对默认宽度的比例（约保留 28%）
    private static let widthScale: CGFloat = 0.1
    private static let baseWidthToHeight: CGFloat = 0.35

    let foreground: Color
    let cardColor: Color

    var body: some View {
        GeometryReader { geometry in
            let dot = geometry.size.height * 0.07
            VStack(spacing: geometry.size.height * 0.22) {
                Circle()
                    .fill(foreground.opacity(0.75))
                    .frame(width: dot, height: dot)
                Circle()
                    .fill(foreground.opacity(0.75))
                    .frame(width: dot, height: dot)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(Self.baseWidthToHeight * Self.widthScale, contentMode: .fit)
    }
}
