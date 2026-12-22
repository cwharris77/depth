import SwiftUI

/// The uniform look's smoked-glass "visor" tab bar: a dark translucent pill in the team's
/// ground color, the selected tab a flat fill in the team's bright color. Used for the top
/// page switcher and the bottom tab bar; labels may carry a symbol. No yard lines.
struct DepthVisorBar<Selection: Hashable>: View {
    struct Item {
        let value: Selection
        let label: String
        var systemImage: String?
        let identifier: String
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Namespace private var selectionNamespace

    let items: [Item]
    let selection: Selection
    let look: TeamLook?
    /// Round pill for the bottom tab bar; square-cornered for the top page switcher so the
    /// two bars read as different controls.
    var flat = false
    let onChange: (Selection) -> Void

    private var surface: Color { look.map { Color(hex: $0.surface) } ?? DesignTokens.Colors.bg }
    private var bright: Color { look.map { Color(hex: $0.bright) } ?? DesignTokens.Colors.accent }
    private var onBright: Color {
        look.map { Color(hex: $0.onBright) } ?? DesignTokens.Colors.onAccent
    }

    var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: DesignTokens.Spacing.xs))
            : AnyLayout(HStackLayout(spacing: DesignTokens.Spacing.xs))
        layout {
            ForEach(items, id: \.value) { item in
                segment(item)
            }
        }
        .padding(DesignTokens.Spacing.xs)
        .background {
            barShape
                .fill(.ultraThinMaterial)
                .overlay(barShape.fill(surface.opacity(0.72)))
                .overlay(barShape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var barShape: AnyInsettableShape {
        flat
            ? AnyInsettableShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.xs))
            : AnyInsettableShape(Capsule())
    }

    private var segmentShape: AnyInsettableShape {
        flat
            ? AnyInsettableShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.xs))
            : AnyInsettableShape(Capsule())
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
                }
                Text(item.label)
                    .font(.caption.weight(.bold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.7)
            }
            .foregroundStyle(isActive ? onBright : DesignTokens.Colors.textPrimary)
            .frame(maxWidth: .infinity, minHeight: item.systemImage == nil ? 40 : 52)
            .padding(.horizontal, DesignTokens.Spacing.sm)
            .background {
                if isActive {
                    if reduceMotion {
                        segmentShape.fill(bright).transition(.opacity)
                    } else {
                        segmentShape.fill(bright)
                            .matchedGeometryEffect(id: "visor-selection", in: selectionNamespace)
                    }
                }
            }
            .contentShape(segmentShape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(item.identifier)
    }
}

/// Type-erased shape so the bar can switch between a capsule and a rounded rectangle.
private struct AnyInsettableShape: InsettableShape {
    private let build: @Sendable (CGRect) -> Path
    private let inset: @Sendable (CGFloat) -> AnyInsettableShape

    init<S: InsettableShape>(_ shape: S) {
        build = { shape.path(in: $0) }
        inset = { AnyInsettableShape(shape.inset(by: $0)) }
    }

    func path(in rect: CGRect) -> Path { build(rect) }
    func inset(by amount: CGFloat) -> some InsettableShape { inset(amount) }
}
