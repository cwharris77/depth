import SwiftUI

/// The end zone lettering and marks, as vector shapes in `EndZoneSpec`'s art units.
enum EndZoneArt {
    /// Every shape by name. Empty when the file is missing or unreadable, which leaves the
    /// plain end zone.
    static let paths: [String: Path] = {
        guard let url = Bundle.main.url(forResource: "EndZoneArt", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let source = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return source.compactMapValues(path(from:))
    }()

    static func path(from source: String) -> Path? {
        TeamArtFile.path(from: source).map(Path.init)
    }

    /// The team's spec, or nil unless every shape it names is there to draw.
    static func spec(teamId: String?) -> EndZoneSpec? {
        guard let teamId, let spec = EndZoneSpec.byTeam[teamId] else { return nil }
        let layers = EndZoneSpec.End.allCases.flatMap { spec.paint(for: $0).layers }
        return layers.allSatisfy { paths[$0.art] != nil } ? spec : nil
    }
}
