import SwiftUI

// Local image/text sharing:
// renders `ShareCardView` off-screen with `ImageRenderer` and hands the result to the
// native share sheet. No public link, URL, or backend write — the content is derived only
// from the already-loaded live snapshot. A renderer failure (returns `nil`) falls back to
// text-only sharing rather than hiding the entry point or crashing.
struct DepthChartShareButton<ShareLabel: View>: View {
    let snapshot: TeamSnapshot
    @ViewBuilder let label: () -> ShareLabel

    @Environment(\.displayScale) private var displayScale

    private var shareTitle: String {
        "\(snapshot.team.city) \(snapshot.team.name) depth chart · \(AppBuildInfo.displayName)"
    }

    private func share() {
        let itemRenderer = ImageRenderer(
            content: ShareCardView(team: snapshot.team, starters: featuredStarters(from: snapshot))
        )
        itemRenderer.scale = displayScale
        // The activity sheet crops its preview thumbnail independently of the
        // transferred image. Give that thumbnail a square, padded composition while the
        // actual shared item stays the original 600×315 card.
        let previewRenderer = ImageRenderer(
            content: ShareCardPreviewView(
                team: snapshot.team,
                starters: featuredStarters(from: snapshot)
            )
        )
        previewRenderer.scale = displayScale
        SystemShareSheet.present(
            title: shareTitle, image: itemRenderer.uiImage, preview: previewRenderer.uiImage
        ) {
            DepthEnvironment.appEvents.record(.shareCompleted)
        }
    }

    var body: some View {
        Button(action: share) {
            label()
        }
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityIdentifier("share-depth-chart")
    }
}

extension DepthChartShareButton where ShareLabel == Label<Text, Image> {
    init(snapshot: TeamSnapshot) {
        self.init(snapshot: snapshot) { Label("Share", systemImage: "square.and.arrow.up") }
    }
}
