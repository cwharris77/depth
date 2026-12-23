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

    /// Reads absolute `M`, `L`, `C` and `Z` commands, one letter per command. Nil for
    /// anything else.
    static func path(from source: String) -> Path? {
        var path = Path()
        let scanner = Scanner(string: source)
        func points(_ count: Int) -> [CGPoint]? {
            var result: [CGPoint] = []
            for _ in 0..<count {
                guard let x = scanner.scanDouble(), let y = scanner.scanDouble() else { return nil }
                result.append(CGPoint(x: x, y: y))
            }
            return result
        }
        while !scanner.isAtEnd {
            switch scanner.scanCharacter() {
            case "M":
                guard let p = points(1) else { return nil }
                path.move(to: p[0])
            case "L":
                guard let p = points(1) else { return nil }
                path.addLine(to: p[0])
            case "C":
                guard let p = points(3) else { return nil }
                path.addCurve(to: p[2], control1: p[0], control2: p[1])
            case "Z": path.closeSubpath()
            default: return nil
            }
        }
        return path.isEmpty ? nil : path
    }

    /// The team's spec, or nil unless every shape it names is there to draw.
    static func spec(teamId: String?) -> EndZoneSpec? {
        guard let teamId, let spec = EndZoneSpec.byTeam[teamId] else { return nil }
        let layers = EndZoneSpec.End.allCases.flatMap { spec.paint(for: $0).layers }
        return layers.allSatisfy { paths[$0.art] != nil } ? spec : nil
    }
}
