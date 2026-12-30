import Foundation
import Testing
@testable import Depth

struct NameFormatTests {
    @Test("returns the final word for a plain two-word name")
    func plainTwoWordName() {
        #expect(formatLastName("Russell Wilson") == "Wilson")
    }

    @Test("keeps a hyphenated last name whole")
    func hyphenatedLastName() {
        #expect(formatLastName("Jaxon Smith-Njigba") == "Smith-Njigba")
    }

    @Test("treats a multi-word surname as the last name")
    func multiWordSurname() {
        #expect(formatLastName("Amon-Ra St. Brown") == "St. Brown")
        #expect(formatLastName("Greg Van Roten") == "Van Roten")
        #expect(formatLastName("Leighton Vander Esch") == "Vander Esch")
        #expect(formatLastName("Test Van De Berg Jr.") == "Van De Berg Jr.")
        #expect(formatLastName("Amon-Ra St. Brown", includingSuffix: false) == "St. Brown")
    }

    @Test("does not take a first name for part of the surname")
    func firstNameThatLooksLikeAParticle() {
        #expect(formatLastName("Van Jefferson") == "Jefferson")
    }

    @Test("keeps the surname and generational suffix together")
    func keepsGenerationalSuffix() {
        #expect(formatLastName("Odell Beckham Jr.") == "Beckham Jr.")
        #expect(formatLastName("Odell Beckham Jr") == "Beckham Jr")
        #expect(formatLastName("Michael Pittman III") == "Pittman III")
        #expect(formatLastName("Kenneth Walker II") == "Walker II")
        #expect(formatLastName("Marvin Harrison Jr.") != formatLastName("Marvin Harrison"))
        #expect(formatLastName("Willie Snead IV") == "Snead IV")
        #expect(formatLastName("Thomas \tTest Sr.") == "Test Sr.")
    }

    @Test("provides a surname-only label for narrow comparison columns")
    func omitsGenerationalSuffixWhenRequested() {
        #expect(formatLastName("Michael Pittman III", includingSuffix: false) == "Pittman")
    }

    @Test("falls back to the full string for a single-word name")
    func singleWordName() {
        #expect(formatLastName("Prime") == "Prime")
    }
}
