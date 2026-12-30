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

    // MARK: - Write

    private func changes(_ strings: [String: String] = strings, _ edit: (inout TagData) -> Void) -> [String: String] {
        let stored = TagData(appleLoop: strings)
        var tags = stored
        edit(&tags)
        return AppleLoopKey.changes(to: strings, from: stored, to: tags)
    }

    @Test func anEditNamesOnlyTheStringsItChanges() {
        #expect(changes { $0.tags[.title] = "Not a loop string" }.isEmpty)
        #expect(changes { $0.tags[.genre] = nil; $0.customTags["CATEGORY"] = "Drums" } == ["genre": "", "category": "Drums"])
        #expect(changes(["genre": "Funk"]) { $0.tags[.initialKey] = "C Minor"; $0.customTags["CATEGORY"] = "Drums" }.isEmpty)
    }

    /// The loop follows the project tempo from these two.
    @Test func theTempoStringsAreNeverChanged() {
        #expect(changes { $0.tags[.timeSignature] = nil; $0.customTags["BEAT COUNT"] = nil }.isEmpty)
        #expect(changes { $0.tags[.timeSignature] = "6/8"; $0.customTags["BEAT COUNT"] = "16" }.isEmpty)
    }

    private static let edits: [(@Sendable (inout TagData) -> Void, Bool, Bool)] = [
        ({ $0.tags[.title] = "Not a loop string" }, false, false),
        ({ $0.tags[.genre] = "House" }, true, false),
        ({ $0.tags[.genre] = nil }, true, false),
        ({ $0.customTags["CATEGORY"] = nil; $0.customTags["Category"] = "Drums" }, true, false),
        ({ $0.tags[.initialKey] = "8A" }, true, false),
        ({ $0.tags[.initialKey] = "Abm" }, false, false),
        ({ $0.tags[.initialKey] = "mostly C" }, true, true),
        ({ $0.tags[.timeSignature] = "6/8" }, true, true),
    ]

    /// What the user is told of: strings, before or after a save, that do not say what the edit does.
    @Test(arguments: edits)
    func aLoopLacksAnEditItsStringsDoNotState(edit: @Sendable (inout TagData) -> Void, before: Bool, after: Bool) {
        let stored = TagData(appleLoop: Self.strings)
        var tags = stored
        edit(&tags)

        #expect(AppleLoopKey.lacksEdit(in: Self.strings, from: stored, to: tags) == before)

        let saved = Self.strings.merging(changes(Self.strings, edit)) { $1 }
        #expect(AppleLoopKey.lacksEdit(in: saved, from: stored, to: tags) == after)
        #expect(!AppleLoopKey.lacksEdit(in: ["category": "Bass"], from: stored, to: TagData(tags: [.genre: "House"], customTags: ["CATEGORY": "Bass"])))
    }

    @Test(arguments: [
        ("F# Major", ["key signature": "F#", "key type": "major"]),
        ("Bbm", ["key signature": "Bb"]),
        ("8A", ["key signature": "A"]),
        ("D", ["key signature": "D", "key type": "both"]),
        ("o", ["key signature": "", "key type": "neither"]),
        (nil, ["key signature": "", "key type": "neither"]),
        ("mostly C", [:]),
    ] as [(String?, [String: String])])
    func anEditedKeyIsSplit(key: String?, strings: [String: String]) {
        #expect(changes { $0.tags[.initialKey] = key } == strings)
    }

    @Test func anEditedRootKeepsATypeThatIsNeither() {
        #expect(changes(["key signature": "F", "key type": "neither"]) { $0.tags[.initialKey] = "G" } == ["key signature": "G"])
    }
}
