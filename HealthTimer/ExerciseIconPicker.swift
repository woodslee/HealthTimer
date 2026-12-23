//
//  ExerciseIconPicker.swift
//  HealthTimer
//

import SwiftUI

extension ExerciseIcon {
    var title: String {
        switch self {
        case .dumbbell: "哑铃"
        case .strength: "力量训练"
        case .core: "核心训练"
        case .functional: "功能性训练"
        case .running: "跑步"
        case .walking: "步行"
        case .cycling: "骑行"
        case .rowing: "划船"
        case .yoga: "瑜伽"
        case .stretching: "拉伸"
        case .heart: "心率"
        case .count: "计数"
        }
    }

    var tint: Color {
        switch self {
        case .dumbbell: .indigo
        case .strength, .cycling: .teal
        case .core, .running: .orange
        case .functional, .yoga: .purple
        case .walking, .stretching: .green
        case .rowing: .blue
        case .heart: .pink
        case .count: .secondary
        }
    }
}

struct ExerciseIconPicker: View {
    @Binding var selection: ExerciseIcon

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
            ForEach(ExerciseIcon.allCases, id: \.self) { icon in
                let selected = icon == selection
                Button {
                    selection = icon
                } label: {
                    Image(systemName: icon.rawValue)
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(icon.tint)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(selected ? Color.accentColor.opacity(0.1) : Color.primary.opacity(0.045),
                                    in: RoundedRectangle(cornerRadius: 11))
                        .overlay {
                            if selected {
                                RoundedRectangle(cornerRadius: 11).strokeBorder(Color.accentColor, lineWidth: 2)
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Color.accentColor)
                                    .offset(x: 3, y: 3)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(icon.title)
                .accessibilityLabel(icon.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
