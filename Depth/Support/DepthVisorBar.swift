import SwiftUI

/// The uniform look's smoked-glass "visor" tab bar: a dark translucent pill in the team's
/// ground color, the selected tab a flat fill in the team's bright color
/// (underscored in red on the neutral look). Used for the top
/// page switcher and the bottom tab bar; labels may carry a symbol. No yard lines.
struct DepthVisorBar<Selection: Hashable>: View {
    struct Item {
        let value: Selection
        let label: String
        var systemImage: String?
        let identifier: String
        /// A dot on the symbol, read as "new updates".
        var hasNews = false
        var coachmarkID: CoachmarkID?
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Namespace private var selectionNamespace

    let items: [Item]
    let selection: Selection
    let look: TeamLook?
    /// How much of the ground color covers the glass.
    var surfaceOpacity = 0.72
    /// Stacks the segments at every text size.
    var isVertical = false
    let onChange: (Selection) -> Void

    private var surface: Color { look.map { Color(hex: $0.surface) } ?? DesignTokens.Colors.bg }
    private var bright: Color {
        look.map { Color(hex: $0.underline) } ?? DesignTokens.Colors.accent
    }
    private var onBright: Color {
        look.map { Color(hex: $0.onUnderline) } ?? DesignTokens.Colors.onAccent
    }

    var body: some View {
        let layout =
            isVertical || dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.xs))
        layout {
            ForEach(items, id: \.value) { item in
                segment(item)
            }
        }
        .padding(DesignTokens.Spacing.xs)
        .background {
            // A capsule around a tall stack would cut into the first and last segments.
            let shape = RoundedRectangle(
                cornerRadius: isVertical ? DesignTokens.Radius.lg : DesignTokens.Radius.full)
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(surface.opacity(surfaceOpacity)))
                .overlay(shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func segment(_ item: Item) -> some View {
        let isActive = item.value == selection
        return Button {
            withAnimation(DesignTokens.Motion.selection.respectingReduceMotion(reduceMotion)) {
                onChange(item.value)
            }
        } label: {
            VStack(spacing: 2) {
                if let systemImage = item.systemImage {
                    Image(systemName: systemImage).font(.body.weight(.semibold))
                        .overlay(alignment: .topTrailing) {
                            if item.hasNews {
                                Circle().fill(isActive ? onBright : bright)
                                    .frame(width: 8, height: 8)
                                    .offset(x: 6, y: -2)
                            }
                        }
                }
                Text(item.label)
                    .font((item.systemImage == nil ? Font.subheadline : .caption).weight(.bold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
            }
            // Keeps large text clear of the neutral look's underscore.
            .padding(.bottom, look?.leagueRed == nil ? 0 : 6)
            .foregroundStyle(isActive ? onBright : DesignTokens.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: item.systemImage == nil ? 40 : 52)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .overlay(alignment: .bottom) {
                if isActive, let red = look?.leagueRed {
                    Capsule().fill(Color(hex: red)).frame(width: 28, height: 4)
                        .padding(.bottom, 3)
                }
            }
            .background {
                if isActive {
                    if reduceMotion {
                        Capsule().fill(bright).transition(.opacity)
                    } else {
                        Capsule().fill(bright)
                            .matchedGeometryEffect(id: "visor-selection", in: selectionNamespace)
                    }
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .coachmarkTarget(if: item.coachmarkID != nil, id: item.coachmarkID ?? .feedTab)
        .accessibilityLabel(item.hasNews ? "\(item.label), new updates" : item.label)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(item.identifier)
    }
}
