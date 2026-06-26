//
//  LauncherView.swift
//  HealthTimer
//

import SwiftUI

struct LauncherView: View {
    @Environment(\.openWindow) private var openWindow

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 3)

    private let features: [LauncherFeature] = [
        LauncherFeature(title: "计时器", icon: "clock.fill", windowID: "timer", enabled: true),
        LauncherFeature(title: "计数器", icon: "figure.strengthtraining.traditional", windowID: "counter", enabled: true),
        LauncherFeature(title: "功能 3", icon: "square.grid.2x2", windowID: nil, enabled: false),
        LauncherFeature(title: "功能 4", icon: "square.grid.2x2", windowID: nil, enabled: false),
        LauncherFeature(title: "功能 5", icon: "square.grid.2x2", windowID: nil, enabled: false),
        LauncherFeature(title: "功能 6", icon: "square.grid.2x2", windowID: nil, enabled: false),
    ]

    var body: some View {
        VStack(spacing: 24) {
            Text("HealthTimer")
                .font(.title2.weight(.semibold))

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(features) { feature in
                    LauncherTile(feature: feature) {
                        guard let id = feature.windowID else { return }
                        openWindow(id: id)
                    }
                }
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct LauncherFeature: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let windowID: String?
    let enabled: Bool
}

private struct LauncherTile: View {
    let feature: LauncherFeature
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: feature.icon)
                    .font(.system(size: 28))
                Text(feature.title)
                    .font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity, minHeight: 88)
            .padding(.vertical, 12)
            .background(.quaternary.opacity(feature.enabled ? 1 : 0.4))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!feature.enabled)
        .opacity(feature.enabled ? 1 : 0.45)
    }
}

#Preview {
    LauncherView()
        .frame(width: 480, height: 320)
}
