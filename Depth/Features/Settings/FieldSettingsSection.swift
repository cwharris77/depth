import SwiftUI

/// The team the app opens on, and how the field names its players.
struct FieldSettingsSection: View {
    @Environment(\.depthChrome) private var chrome
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let team: Team?
    let look: TeamLook
    @Binding var opensOnFavorite: Bool
    @AppStorage(FieldNameMode.storageKey) private var mode: FieldNameMode = .callouts

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.md) {
            Text("Field").font(.headline).accessibilityAddTraits(.isHeader)
            if let team {
                Toggle(isOn: $opensOnFavorite) {
                    Text("Open on the \(team.name)")
                    Text("Off opens the last team you viewed")
                        .font(.subheadline).foregroundStyle(chrome.mutedText)
                }
                .tint(chrome.switchOn)
                .accessibilityIdentifier("settings-start-on-favorite")
            }
            VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
                Text("Player names")
                let layout =
                    dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: DesignTokens.Spacing.sm))
                    : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.sm))
                layout {
                    PlayerNamesPreview(mode: mode, look: look)
                    picker
                }
                Text(mode.caption).font(.subheadline).foregroundStyle(chrome.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("settings-field-name-caption")
            }
        }
        .foregroundStyle(DesignTokens.Colors.textPrimary)
    }

    private var picker: some View {
        DepthVisorBar(
            items: FieldNameMode.allCases.map {
                .init(
                    value: $0, label: $0.shortTitle,
                    identifier: "settings-field-name-mode-\($0.rawValue)")
            }, selection: mode, look: look, isVertical: true
        ) { mode = $0 }
        .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 116)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Player names")
    }
}

extension FieldNameMode {
    fileprivate var shortTitle: String {
        switch self {
        case .callouts: "All"
        case .inlineOnly: "If they fit"
        case .off: "None"
        }
    }

    fileprivate var caption: String {
        switch self {
        case .callouts: "A line leads to any name with no room by the player."
        case .inlineOnly: "Player 2 has no room, so that name is left off."
        case .off: "Jersey numbers and positions only."
        }
    }
}

/// Two players too close together for both names, drawn the way the field draws them.
private struct PlayerNamesPreview: View {
    let mode: FieldNameMode
    let look: TeamLook

    private static let height: CGFloat = 144
    private static let line: CGFloat = 62
    private static let gap: CGFloat = 23

    var body: some View {
        ZStack {
            Canvas { context, size in
                for band in 0..<4 where band.isMultiple(of: 2) {
                    let top = CGFloat(band) * size.height / 4
                    context.fill(
                        Path(CGRect(x: 0, y: top, width: size.width, height: size.height / 4)),
                        with: .color(DesignTokens.Colors.paintedField2))
                }
                context.fill(
                    Path(CGRect(x: 0, y: Self.line, width: size.width, height: 3)),
                    with: .color(DesignTokens.Colors.fieldLineOfScrimmage))
            }
            FieldGrain.blades.resizable(resizingMode: .tile)
            if mode == .callouts {
                Rectangle().fill(.white.opacity(0.6)).frame(width: 1, height: 44)
                    .offset(x: Self.gap, y: -14)
                name("Player 2").offset(x: Self.gap, y: -46)
            }
            if mode != .off { name("Player 1").offset(x: -Self.gap, y: 46) }
            dot(1).offset(x: -Self.gap, y: 18)
            dot(2).offset(x: Self.gap, y: 18)
        }
        .frame(height: Self.height)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.Colors.paintedField1)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.sm))
        // A picture of the field, whose text is as small at every size as it is there.
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }

    private func dot(_ number: Int) -> some View {
        Circle().fill(Color(hex: look.surface))
            .overlay { Circle().strokeBorder(Color(hex: look.bright), lineWidth: 2) }
            .overlay { Text(verbatim: "\(number)").font(.caption.bold()).foregroundStyle(.white) }
            .frame(width: 34, height: 34)
    }

    private func name(_ text: String) -> some View {
        Text(text).font(.caption.bold()).foregroundStyle(.white).fixedSize()
            .shadow(color: .black.opacity(0.9), radius: 1.5, y: 0.5)
    }
}
