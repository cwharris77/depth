import SwiftUI

// One uniform's page, pushed from the archive. The full figure leads; below it, each
// verified combination (the same jersey with other pants, socks or helmet) is a chip
// that swaps the figure in place. Combinations never become archive entries of their own.
struct UniformKitDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.depthChrome) private var chrome
    let kit: UniformListing
    /// The design's own figure first, then its extra combinations.
    let options: [UniformCombination]
    /// Jumps to this kit's team on the Depth Charts tab.
    let onOpenDepthChart: () -> Void

    @State private var selectedKey = UniformArchive.canonicalCombinationKey
    /// The combination whose figure is on screen. It trails `selectedKey` until the new
    /// figure has loaded, so a swap goes figure to figure instead of through a placeholder.
    @State private var shownKey = UniformArchive.canonicalCombinationKey
    @State private var figures: [String: UIImage] = [:]

    private var selected: UniformCombination? {
        options.first { $0.key == selectedKey } ?? options.first
    }

    private var shown: UniformCombination? {
        options.first { $0.key == shownKey } ?? options.first
    }

    private var dates: String {
        kit.isCurrent ? kit.rotationDates : kit.presentation.dates
    }

    @State private var showingReport = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: DesignTokens.Spacing.lg) {
                    titleBlock
                    if options.count > 1 {
                        combinationPicker
                    }
                    openDepthChartButton
                    Button {
                        showingReport = true
                    } label: {
                        Text("Report a Uniform Issue")
                            .underline()
                            .foregroundStyle(DesignTokens.Colors.textPrimary)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("uniform-report-issue")
                    .padding(.vertical, DesignTokens.Spacing.sm)
                }
                .padding(.horizontal, DesignTokens.Spacing.screenMargin)
                .padding(.bottom, DesignTokens.Spacing.xl)
            }
        }
        .depthGround()
        .navigationTitle(kit.teamAbbrev)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingReport) {
            FeedbackForm(
                title: "Report a Uniform Issue",
                context: [
                    "category": "Uniform", "team": kit.teamName, "uniform": kit.name,
                    "season": dates,
                ])
        }
        .accessibilityIdentifier("uniform-kit-detail")
        .task(id: selectedKey) {
            guard let option = selected else { return }
            if figures[option.key] == nil, let image = await Self.loadFigure(option.fullURL) {
                figures[option.key] = image
            }
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? DesignTokens.Motion.feedback : DesignTokens.Motion.reveal)
            {
                shownKey = option.key
            }
        }
        .task {
            await UniformArt.prefetch(options.compactMap(\.fullURL))
        }
    }

    /// Reads through `URLSession.shared`, so a figure already prefetched or shown on the
    /// team page comes from the HTTP cache.
    private static func loadFigure(_ url: URL?) async -> UIImage? {
        guard let url,
            let data = try? await UniformArtworkLoader.shared.load(url)
        else { return nil }
        return UIImage(data: data)
    }

    private var hero: some View {
        ZStack {
            // Keyed by combination so a swap crossfades the old figure out and the new
            // one in rather than snapping. A figure that failed to load falls back to the
            // thumb, which retries and shows its placeholder.
            Group {
                if let image = shown.flatMap({ figures[$0.key] }) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: 130, height: 130 * 2.7)
                } else {
                    UniformThumb(url: shown?.fullURL, size: 130)
                }
            }
            .id(shown?.key)
            .transition(.opacity)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DesignTokens.Spacing.md)
        .background { heroGround }
        .accessibilityElement()
        .accessibilityLabel(
            [
                kit.presentation.title,
                selected.flatMap {
                    $0.key == UniformArchive.canonicalCombinationKey
                        ? nil : "with \($0.label.lowercased())"
                },
            ]
            .compactMap { $0 }.joined(separator: ", ")
        )
        .accessibilityAddTraits(.isImage)
    }

    /// The kit's own colors, its contrast color behind the figure and its body color
    /// at the edges, fading into the page below.
    ///
    /// The uniform look puts the figure on one flat panel instead, a step lighter than the
    /// team's dark color so a jersey in that color still separates from it.
    @ViewBuilder private var heroGround: some View {
        if let look = chrome.look {
            Color(hex: look.highlight)
        } else {
            classicHeroGround
        }
    }

    private var classicHeroGround: some View {
        let ground = UniformArchive.heroGround(kit.colors)
        return RadialGradient(
            colors: [Color(hex: ground.center), Color(hex: ground.edge)],
            center: .center, startRadius: 0, endRadius: 260
        )
        .mask {
            LinearGradient(
                stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom)
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs + 2) {
            HStack(spacing: DesignTokens.Spacing.sm - 1) {
                UniformTeamRail(colors: kit.colors)
                Text(kit.teamName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(chrome.mutedText)
            }
            Text(kit.presentation.title)
                .font(.title.bold())
                .foregroundStyle(DesignTokens.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: DesignTokens.Spacing.sm) {
                Text(dates)
                    .monospacedDigit()
                    .foregroundStyle(DesignTokens.Colors.textSecondary)
                Text("·").foregroundStyle(chrome.faintestText)
                    .accessibilityHidden(true)
                Text(kit.presentation.status)
                    .foregroundStyle(chrome.mutedText)
                if let kind = kit.presentation.kindLabel {
                    Text("·").foregroundStyle(chrome.faintestText)
                        .accessibilityHidden(true)
                    Text(kind)
                        .foregroundStyle(chrome.mutedText)
                }
            }
            .font(.subheadline)
        }
        .padding(.top, DesignTokens.Spacing.xs)
    }

    private var combinationPicker: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.sm + 2) {
            Text("WORN WITH")
                .font(.caption2.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(chrome.faintText)
                .accessibilityAddTraits(.isHeader)
            DepthFlowLayout(spacing: DesignTokens.Spacing.sm) {
                ForEach(options) { option in
                    chip(option)
                }
            }
        }
    }

    private func chip(_ option: UniformCombination) -> some View {
        let isSelected = option.key == selected?.key
        return Button {
            withAnimation(reduceMotion ? DesignTokens.Motion.feedback : DesignTokens.Motion.reveal)
            {
                selectedKey = option.key
            }
        } label: {
            Text(option.label)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(
                    isSelected ? chrome.chipText : DesignTokens.Colors.textSecondary
                )
                .padding(.horizontal, DesignTokens.Spacing.md - 2)
                .frame(minHeight: 44)
                .background(
                    isSelected
                        ? chrome.chipFill
                        : DesignTokens.Colors.surfaceChip,
                    in: Capsule()
                )
                .overlay {
                    Capsule().strokeBorder(
                        isSelected ? chrome.chipBorder : .clear,
                        lineWidth: 1)
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("uniform-combination-\(option.key)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var openDepthChartButton: some View {
        UniformActionButton(title: "Open depth chart", action: onOpenDepthChart)
            .accessibilityIdentifier("uniform-kit-open-depth-chart")
    }
}
