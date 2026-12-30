// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase
import Testing

@testable import SPFKMetadataBase

struct AppleLoopKeyTests {
    /// As Logic's own loops hold them.
    private static let strings = [
        "category": "Bass", "subcategory": "Synthetic Bass", "genre": "Dubstep", "descriptors": "Single,Electric",
        "time signature": "4/4", "beat count": "8", "key signature": "Ab", "key type": "minor", "theme": " ",
    ]

    private static let tags = TagData(
        tags: [.genre: "Dubstep", .timeSignature: "4/4", .initialKey: "Ab Minor"],
        customTags: ["CATEGORY": "Bass", "SUBCATEGORY": "Synthetic Bass", "DESCRIPTORS": "Single,Electric", "BEAT COUNT": "8"]
    )

    @Test func loopStringsReadAsTags() {
        #expect(TagData(appleLoop: Self.strings) == Self.tags)
        #expect(TagData(appleLoop: ["genre": "", "key signature": "", "key type": "neither"]).isEmpty)
    }

    /// The signatures and types found on real loops.
    @Test(arguments: [
        ("D", "major", "D Major"), ("Eb", "minor", "Eb Minor"), ("G#", "major", "G# Major"),
        ("F", "neither", "F"), ("G", "both", "G"), ("C", "any", "C"), ("B", nil, "B"),
        ("Bc", "minor", "B Minor"), ("H", "minor", nil), (nil, "minor", nil),
    ] as [(String?, String?, String?)])
    func aKeyIsSpelledFromItsSignatureAndType(signature: String?, type: String?, key: String?) {
        #expect(TagData(appleLoop: ["key signature": signature, "key type": type].compactMapValues(\.self)).tags[.initialKey] == key)
    }

    /// ID3 returns a custom tag in uppercase, so a file's own `Category` must not gain a second.
    @Test func aLoopFillsOnlyWhatIsMissing() {
        var tags = TagData(tags: [.genre: "House", .timeSignature: ""], customTags: ["Category": "Drums"])
        tags.fillMissing(fromAppleLoop: Self.tags)

        #expect(tags.tags == [.genre: "House", .timeSignature: "4/4", .initialKey: "Ab Minor"])
        #expect(tags.customTags == ["Category": "Drums", "SUBCATEGORY": "Synthetic Bass", "DESCRIPTORS": "Single,Electric", "BEAT COUNT": "8"])
    }

    @Test func onlyEditedTagsOutliveTheLoops() {
        let own = TagData(tags: [.genre: "Dubstep"])
        var tags = Self.tags
        tags.tags[.timeSignature] = "6/8"
        tags.customTags["CATEGORY"] = "Keyboards"

        #expect(tags.removingUnedited(appleLoop: Self.tags, stored: own) == TagData(
            tags: [.genre: "Dubstep", .timeSignature: "6/8"], customTags: ["CATEGORY": "Keyboards"]
        ))
    }
}
