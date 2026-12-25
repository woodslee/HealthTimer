//
//  ClockLayout.swift
//  HealthTimer
//

import CoreGraphics

struct ClockLayout {
    // 时钟即使调至最大字号，两侧仍各留至少 6% 的窗口宽度。
    static let clock = ClockLayout(digitAspect: 0.64, widthFraction: 0.88)
    static let training = ClockLayout(digitAspect: 0.72, widthFraction: 1)
    static let colonAspect: CGFloat = 0.1
    static let spacingRatio: CGFloat = 0.075
    let digitAspect: CGFloat
    private let widthFraction: CGFloat

    static let fontSizeRange: ClosedRange<CGFloat> = 24...500

    /// 字号 24 → 约 8% 可用空间，500 → 100% 可用空间
    static func fillRatio(fontSize: CGFloat) -> CGFloat {
        let clamped = min(max(fontSize, fontSizeRange.lowerBound), fontSizeRange.upperBound)
        let t = (clamped - fontSizeRange.lowerBound) / (fontSizeRange.upperBound - fontSizeRange.lowerBound)
        return 0.08 + t * 0.92
    }

    /// 翻页数字：在可用区域内计算单牌高度
    func flipDigitHeight(
        in size: CGSize,
        fontSize: CGFloat,
        digitCount: Int = 6,
        colonCount: Int = 2
    ) -> CGFloat {
        let fill = Self.fillRatio(fontSize: fontSize)
        let usableHeight = size.height * fill
        let usableWidth = size.width * widthFraction * fill

        let gapCount = max(0, digitCount + colonCount - 1)

        let widthPerHeight =
            CGFloat(digitCount) * digitAspect +
            CGFloat(colonCount) * Self.colonAspect +
            CGFloat(gapCount) * Self.spacingRatio

        let maxByHeight = usableHeight
        let maxByWidth = usableWidth / max(widthPerHeight, 0.1)
        return max(8, min(maxByHeight, maxByWidth))
    }

    /// 休息圆环直径：与翻页计数（3 位）视觉尺度一致
    static func restRingDiameter(
        in size: CGSize,
        fontSize: CGFloat,
        digitCount: Int = 3
    ) -> CGFloat {
        let digitHeight = training.flipDigitHeight(
            in: size,
            fontSize: fontSize,
            digitCount: digitCount,
            colonCount: 0
        )
        let spacing = digitHeight * spacingRatio
        let totalWidth =
            CGFloat(digitCount) * digitHeight * training.digitAspect +
            CGFloat(max(0, digitCount - 1)) * spacing
        let fill = fillRatio(fontSize: fontSize)
        let maxByHeight = size.height * fill
        return max(48, min(maxByHeight, totalWidth))
    }
}
