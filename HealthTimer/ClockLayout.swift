//
//  ClockLayout.swift
//  HealthTimer
//

import CoreGraphics

enum ClockLayout {
    case clock, training

    static let colonAspect: CGFloat = 0.1
    static let spacingRatio: CGFloat = 0.075

    // 时钟用正方形双位牌，训练数字保留竖版单牌。
    var cardAspect: CGFloat { self == .clock ? 1 : 0.72 }

    func elements(for text: String) -> [String] {
        if self == .training { return text.map(String.init) }
        var result: [String] = []
        for field in text.split(separator: ":") {
            if !result.isEmpty { result.append(":") }
            result.append(String(field))
        }
        return result
    }

    static let fontSizeRange: ClosedRange<CGFloat> = 24...500

    /// 字号 24 → 约 8% 可用空间，500 → 100% 可用空间
    static func fillRatio(fontSize: CGFloat) -> CGFloat {
        let clamped = min(max(fontSize, fontSizeRange.lowerBound), fontSizeRange.upperBound)
        let t = (clamped - fontSizeRange.lowerBound) / (fontSizeRange.upperBound - fontSizeRange.lowerBound)
        return 0.08 + t * 0.92
    }

    /// 翻页数字：在可用区域内计算单牌高度
    func cardHeight(
        in size: CGSize,
        fontSize: CGFloat,
        cardCount: Int,
        colonCount: Int
    ) -> CGFloat {
        let fill = Self.fillRatio(fontSize: fontSize)
        let usableHeight = size.height * fill
        // 矮窗口中为右上角设置按钮预留 32 点，左右对称以保持时钟居中。
        let scaledWidth = size.width * fill
        let usableWidth = self == .clock ? min(scaledWidth * 0.88, size.width - 2 * 32) : scaledWidth

        let gapCount = max(0, cardCount + colonCount - 1)

        let widthPerHeight =
            CGFloat(cardCount) * cardAspect +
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
        let digitHeight = training.cardHeight(
            in: size,
            fontSize: fontSize,
            cardCount: digitCount,
            colonCount: 0
        )
        let spacing = digitHeight * spacingRatio
        let totalWidth =
            CGFloat(digitCount) * digitHeight * training.cardAspect +
            CGFloat(max(0, digitCount - 1)) * spacing
        let fill = fillRatio(fontSize: fontSize)
        let maxByHeight = size.height * fill
        return max(48, min(maxByHeight, totalWidth))
    }
}
