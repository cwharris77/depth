import SwiftUI
import UIKit

// First-run tutorial, screen two of two: the active coachmark step rendered as
// a dimmed spotlight around the real control plus a callout bubble explaining it. The
// underlying interface remains available. Mounted once at
// ContentView's root via `.coachmarkOverlay`, which resolves every `.coachmarkAnchor`
// tag anywhere in the tree into a screen rect and hands it here alongside the root's own
// GeometryProxy.
struct CoachmarkOverlayView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Environment(\.depthChrome) private var chrome

    let controller: OnboardingController
    let anchors: [CoachmarkID: CGRect]
    let proxy: GeometryProxy
    /// The wristband is a cover above the root, so it mounts its own copy of this overlay
    /// for the steps that point at it.
    var isOnWristband = false
    @AccessibilityFocusState private var isTitleFocused: Bool
    /// The bubble's own measured size — `bubble(for:around:)`
    /// positions itself by its center via `.position()`, so placing it a fixed distance
    /// *below* a target requires knowing its own height; a fixed clearance can undershoot
    /// for taller bubbles and
    /// the bubble ends up overlapping the very target it's introducing (measured
    /// directly). Defaults to a plausible size so the first frame
    /// (before the `GeometryReader` below reports the real one) is already close.
    @State private var bubbleSize = CGSize(width: 320, height: 200)

    private var targetRect: CGRect? {
        controller.currentStep?.id.flatMap { anchors[$0] }
    }

    private var hasTarget: Bool { targetRect != nil }

    var body: some View {
        if let step = controller.currentStep, step.needsWristband == isOnWristband {
            let rect =
                targetRect
                ?? CGRect(
                    x: proxy.safeAreaInsets.leading + proxy.size.width / 2 - 1,
                    y: proxy.size.height / 2 - 1,
                    width: 2,
                    height: 2
                )
            ZStack {
                dimLayer
                if controller.isWalkthrough {
                    touchShield(around: step.allowsInteraction && hasTarget ? rect : nil)
                }
                if hasTarget { ring(around: rect) }
                bubble(for: step, around: rect, hasTarget: hasTarget)
            }
            .ignoresSafeArea()
            .transition(.opacity)
            .animation(
                DesignTokens.Motion.reveal.respectingReduceMotion(reduceMotion),
                value: controller.phase
            )
            .onChange(of: controller.stepNumber, initial: true) { _, _ in
                if controller.isWalkthrough { isTitleFocused = true }
            }
        }
    }

    /// A flat dim layer over the whole screen. An earlier version tried to punch a true
    /// transparent "spotlight" cutout around the target using a `.destinationOut`-
    /// blended shape + `.compositingGroup()` — measured directly: unreliable inside this
    /// overlay's `GeometryReader`/`overlayPreferenceValue` stack, sometimes not dimming
    /// at all. A uniform dim plus a bright ring around the target (`ring(around:)`
    /// below) points at the same control just as clearly, with none of the blend-mode
    /// fragility.
    private var dimLayer: some View {
        Color.black.opacity(0.6)
            // The dim layer is decorative; it must never eat the tap that's supposed
            // to advance the coachmark or reach the bubble's own buttons above it.
            .allowsHitTesting(false)
    }

    /// Keeps the walkthrough on its path: taps reach nothing underneath except the
    /// highlighted control, when the step leaves it usable.
    private func touchShield(around rect: CGRect?) -> some View {
        Color.clear
            .contentShape(
                SpotlightShape(hole: rect?.insetBy(dx: -8, dy: -8)), eoFill: true
            )
            .onTapGesture {}
            .accessibilityHidden(true)
    }

    /// Bright accent-colored outline around the target rect — the actual "look here"
    /// signal, now that the dim layer is flat rather than cut out around it.
    private func ring(around rect: CGRect) -> some View {
        let padding: CGFloat = 8
        return RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
            .strokeBorder(chrome.mark, lineWidth: 3)
            .frame(width: rect.width + padding * 2, height: rect.height + padding * 2)
            .position(x: rect.midX, y: rect.midY)
            .allowsHitTesting(false)
    }

    private func bubble(for step: CoachmarkStep, around rect: CGRect, hasTarget: Bool) -> some View
    {
        let bubbleWidth = min(320, proxy.size.width - DesignTokens.Spacing.lg * 2)
        // Prefer the side of the target with more room, so the bubble never has to
        // overlap the spotlight it's explaining.
        let showsBelow = rect.midY < proxy.size.height / 2
        // The overlay ignores the safe area, so positions are in full-window space while
        // `proxy.size` is the inset region; shift the clamp by the leading inset so the
        // bubble stays clear of a side bar.
        let leadingInset = proxy.safeAreaInsets.leading
        let bubbleX = min(
            max(rect.midX, leadingInset + bubbleWidth / 2 + DesignTokens.Spacing.md),
            leadingInset + proxy.size.width - bubbleWidth / 2 - DesignTokens.Spacing.md
        )
        let spacing: CGFloat = 24
        let halfHeight = bubbleSize.height / 2
        let topInset =
            dynamicTypeSize.isAccessibilitySize || controller.isWalkthrough
            ? proxy.safeAreaInsets.top : 0
        let bottomInset = dynamicTypeSize.isAccessibilitySize ? proxy.safeAreaInsets.bottom : 0
        // A card that points at nothing sits in the middle.
        let isCentered = controller.isWalkthrough && step.id == nil
        let targetedY =
            showsBelow
            ? min(rect.maxY + spacing + halfHeight, proxy.size.height - bottomInset - halfHeight)
            : max(rect.minY - spacing - halfHeight, topInset + halfHeight)

        let bubbleY = isCentered ? proxy.size.height / 2 : targetedY

        let content = VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm) {
            HStack {
                Text("\(controller.stepNumber) of \(controller.totalStepCount)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(chrome.faintText)
                Spacer()
                if controller.canGoBack {
                    textButton("Back", identifier: "coachmark-back") { controller.goBack() }
                }
                if !(controller.isWalkthrough && controller.isLastStep) {
                    textButton("Skip", identifier: "coachmark-skip") {
                        controller.skipCoachmarks()
                    }
                }
            }
            Text(step.title)
                .font(.headline)
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Text(hasTarget ? step.message : (step.fallbackMessage ?? step.message))
                .font(.subheadline)
                .foregroundStyle(DesignTokens.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            // A step that waits for a tap offers Next only if its control is missing.
            if step.advancesOnTap && hasTarget {
                Text("Tap the highlight")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(chrome.mark)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                Button {
                    controller.advance()
                } label: {
                    Text(step.buttonTitle ?? (controller.isLastStep ? "Done" : "Next"))
                        .frame(maxWidth: .infinity)
                }
                .depthProminentButton()
                .tint(DesignTokens.Colors.accent)
                .foregroundStyle(DesignTokens.Colors.onAccent)
                .frame(minHeight: 44)
                .accessibilityIdentifier("coachmark-next")
            }
        }
        .padding(DesignTokens.Spacing.md)

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Keep Next/Skip reachable when the explanation is taller
                // than the available viewport; the spotlight still names its target.
                ScrollView { content }
                    .frame(
                        maxHeight: max(
                            44,
                            proxy.size.height - topInset - bottomInset - DesignTokens.Spacing.lg * 2
                        ))
            } else {
                content
            }
        }
        .frame(width: bubbleWidth, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.md).fill(chrome.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.md)
                .strokeBorder(DesignTokens.Colors.borderDefault, lineWidth: 1)
        )
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { bubbleSize = proxy.size }
                    .onChange(of: proxy.size) { _, newSize in bubbleSize = newSize }
            }
        )
        .position(x: bubbleX, y: bubbleY)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("coachmark-bubble")
        .accessibilitySortPriority(2)
    }

    private func textButton(_ title: String, identifier: String, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

/// The whole screen less `hole`, filled even-odd.
private struct SpotlightShape: Shape {
    let hole: CGRect?

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if let hole { path.addRect(hole) }
        return path
    }
}
