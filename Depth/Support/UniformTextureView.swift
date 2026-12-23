import SwiftUI

/// The uniform look's page ground. The top carries the team's color, lit from the leading
/// corner, and the team's art where `art` names a surface; it fades into the plain page color
/// below.
struct UniformTextureView: View {
    let look: TeamLook

    /// How far down the lit band reaches, fade included.
    var bandHeight: CGFloat = 400
    /// Nil leaves the color alone.
    var art: ArtSurface?

    var body: some View {
        Color(hex: look.page)
            .overlay(alignment: .top) {
                TeamArtView(
                    look: look, surface: art,
                    ground: .lit(
                        highlight: look.highlight, surface: look.surface, page: look.page)
                )
                .frame(height: bandHeight)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.5), .init(color: .clear, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// A team's art for one surface over its ground, or the ground alone for a team without art.
struct TeamArtView: View {
    @Environment(\.displayScale) private var displayScale
    let look: TeamLook
    let surface: ArtSurface?
    let ground: TeamArtRenderer.Ground

    var body: some View {
        GeometryReader { proxy in
            if let image = image(size: proxy.size) {
                Image(uiImage: image).resizable()
            } else {
                plainGround
            }
        }
        .accessibilityHidden(true)
    }

    /// A small patch covered edge to edge: a uniform card or half of Compare's scorebug.
    static func card(_ look: TeamLook) -> TeamArtView {
        TeamArtView(look: look, surface: .uniformCard, ground: .flat(look.surface))
    }

    private func image(size: CGSize) -> UIImage? {
        guard let surface, let teamId = look.teamId else { return nil }
        let canvas = surface.canvas
        // The header band and the player card run on below their art.
        let artHeight =
            switch surface {
            case .header, .unitStats, .playerCard:
                min(size.height, size.width * canvas.height / canvas.width)
            case .uniformCard: size.height
            }
        return TeamArtRenderer.image(
            TeamArtRenderer.Request(
                teamId: teamId, surface: surface, ground: ground, surfaceHex: look.surface,
                size: size, artHeight: artHeight, scale: min(displayScale, 2)))
    }

    @ViewBuilder private var plainGround: some View {
        switch ground {
        case .flat(let hex): Color(hex: hex)
        case .lit(let highlight, let surface, let page):
            LinearGradient(
                stops: [
                    .init(color: Color(hex: highlight), location: 0),
                    .init(color: Color(hex: surface), location: 0.46),
                    .init(color: Color(hex: page), location: 1),
                ],
                startPoint: UnitPoint(x: -0.1, y: 0.18), endPoint: UnitPoint(x: 1.1, y: 0.82))
        }
    }
}
