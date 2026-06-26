//
//  ClockLayout.swift
//  HealthTimer
//

import CoreGraphics

enum ClockLayout {
    static let fontSizeRange: ClosedRange<CGFloat> = 24...500

    /// 字号 24 → 约 8% 填充，500 → 100% 填充
    static func fillRatio(fontSize: CGFloat) -> CGFloat {
        let clamped = min(max(fontSize, fontSizeRange.lowerBound), fontSizeRange.upperBound)
        let t = (clamped - fontSizeRange.lowerBound) / (fontSizeRange.upperBound - fontSizeRange.lowerBound)
        return 0.08 + t * 0.92
    }

    /// 翻页数字：在可用区域内计算单牌高度
    static func flipDigitHeight(
        in size: CGSize,
        fontSize: CGFloat,
        digitCount: Int = 6,
        colonCount: Int = 2
    ) -> CGFloat {
        let fill = fillRatio(fontSize: fontSize)
        let usableHeight = size.height * fill
        let usableWidth = size.width * fill

        let digitAspect: CGFloat = 0.62
        let colonAspect: CGFloat = 0.35 * 0.28
        let spacingRatio: CGFloat = 0.12
        let gapCount = max(0, digitCount + colonCount - 1)

        let widthPerHeight =
            CGFloat(digitCount) * digitAspect +
            CGFloat(colonCount) * colonAspect +
            CGFloat(gapCount) * spacingRatio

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
        let digitHeight = flipDigitHeight(
            in: size,
            fontSize: fontSize,
            digitCount: digitCount,
            colonCount: 0
        )
        let spacing = digitHeight * 0.12
        let totalWidth =
            CGFloat(digitCount) * digitHeight * 0.62 +
            CGFloat(max(0, digitCount - 1)) * spacing
        let fill = fillRatio(fontSize: fontSize)
        let maxByHeight = size.height * fill
        return max(48, min(maxByHeight, totalWidth))
    }
}
