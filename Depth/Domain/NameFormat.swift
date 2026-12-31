import Foundation

private let nameSuffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "v"]

private let surnameParticles: Set<String> = [
    "st", "st.", "van", "von", "vander", "de", "der", "den", "del", "da", "di", "du", "la", "le",
]

// Keep the surname, its leading particles and any generational suffixes together on compact
// labels.
func formatLastName(_ full: String, includingSuffix: Bool = true) -> String {
    let parts = full.split(whereSeparator: \.isWhitespace)
    guard !parts.isEmpty else { return full }
    var surnameIndex = parts.count - 1
    while surnameIndex > 0, nameSuffixes.contains(parts[surnameIndex].lowercased()) {
        surnameIndex -= 1
    }
    var surnameStart = surnameIndex
    // The first word is the first name, even when it reads like a particle.
    while surnameStart > 1, surnameParticles.contains(parts[surnameStart - 1].lowercased()) {
        surnameStart -= 1
    }
    let end = includingSuffix ? parts.count - 1 : surnameIndex
    return parts[surnameStart...end].joined(separator: " ")
}
