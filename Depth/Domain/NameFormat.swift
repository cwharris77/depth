import Foundation

private let nameSuffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "v"]

// Keep the final surname word and any generational suffixes together on compact labels.
func formatLastName(_ full: String, includingSuffix: Bool = true) -> String {
    let parts = full.split(whereSeparator: \.isWhitespace)
    guard !parts.isEmpty else { return full }
    var surnameIndex = parts.count - 1
    while surnameIndex > 0, nameSuffixes.contains(parts[surnameIndex].lowercased()) {
        surnameIndex -= 1
    }
    return includingSuffix
        ? parts[surnameIndex...].joined(separator: " ") : String(parts[surnameIndex])
}
