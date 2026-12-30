// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase

/// The strings of the Apple Loops chunk in a CAF, spelled as Logic Pro and GarageBand write them.
public enum AppleLoopKey: String, CaseIterable, Sendable {
    case beatCount = "beat count"
    case category
    case descriptors
    case genre
    case keySignature = "key signature"

    /// `major`, `minor`, or for a root that is not one of them `both`, `neither` or `any`.
    case keyType = "key type"

    case subcategory
    case timeSignature = "time signature"

    /// The custom tag showing a string no ``TagKey`` holds, in the uppercase a custom tag reads back
    /// from ID3 with.
    public var customTag: String? {
        switch self {
        case .beatCount, .category, .descriptors, .subcategory: rawValue.uppercased()
        case .genre, .keySignature, .keyType, .timeSignature: nil
        }
    }

    /// Nil for a custom tag, and for the ``keyType``, which is read into the key.
    public var tagKey: TagKey? {
        switch self {
        case .genre: .genre
        case .keySignature: .initialKey
        case .timeSignature: .timeSignature
        case .beatCount, .category, .descriptors, .keyType, .subcategory: nil
        }
    }
}

// MARK: - Read

extension TagData {
    /// The tags of an Apple Loop's strings. An empty string is no tag.
    public init(appleLoop strings: [String: String]) {
        self.init()

        for key in AppleLoopKey.allCases {
            guard let value = strings[key.rawValue]?.removingC0ControlsExceptLineBreaksAndTabs, !value.isEmpty else { continue }

            if key == .keySignature {
                guard let musicalKey = AppleLoopKey.musicalKey(signature: value, type: strings[AppleLoopKey.keyType.rawValue]) else { continue }
                setInitialKey(musicalKey, notation: .standard)
            } else if let tag = key.tagKey {
                tags[tag] = value
            } else if let name = key.customTag {
                customTags[name] = value
            }
        }
    }

    /// Adds each of an Apple Loop's tags with no value here.
    public mutating func fillMissing(fromAppleLoop loop: TagData) {
        tags.merge(loop.tags) { held, loop in held.isEmpty ? loop : held }

        for (name, value) in loop.customTags where customTag(ignoringCaseOf: name) == nil {
            customTags[name] = value
        }
    }

    /// Without each tag that only shows an Apple Loop's own string: one `stored`, the file's tags
    /// without the loop's, does not hold and no edit changed.
    public func removingUnedited(appleLoop loop: TagData, stored: TagData) -> TagData {
        var result = self

        for (key, value) in loop.tags where stored.tags[key]?.isEmpty != false && tags[key] == value {
            result.tags[key] = stored.tags[key]
        }

        for (name, value) in loop.customTags where stored.customTag(ignoringCaseOf: name) == nil && customTags[name] == value {
            result.customTags[name] = stored.customTags[name]
        }

        return result
    }

    /// Nil for an empty one.
    fileprivate func customTag(ignoringCaseOf name: String) -> String? {
        customTags.first { $0.key.uppercased() == name.uppercased() && !$0.value.isEmpty }?.value
    }
}

// MARK: - Write

extension AppleLoopKey {
    /// The strings of `strings`, an Apple Loop's, that an edit from `stored` to `tags` changes. Only
    /// keys the loop has are named, a removed tag as an empty string.
    ///
    /// Never the time signature or beat count, which the loop's tempo follows. A key that does not
    /// parse leaves the loop's as it is.
    public static func changes(to strings: [String: String], from stored: TagData, to tags: TagData) -> [String: String] {
        var changes: [String: String] = [:]

        for key in allCases where strings[key.rawValue] != nil {
            let value = key.value(in: tags)
            guard value != key.value(in: stored) else { continue }

            switch key {
            case .keySignature:
                changes.merge(keyStrings(for: value, storedType: strings[keyType.rawValue])) { $1 }
            case .beatCount, .keyType, .timeSignature:
                break
            case .category, .descriptors, .genre, .subcategory:
                changes[key.rawValue] = value ?? ""
            }
        }

        return changes.filter { strings[$0.key] != nil && strings[$0.key] != $0.value }
    }

    /// Whether an edit from `stored` to `tags` changes a value that `strings`, the loop's once saved,
    /// still state otherwise.
    public static func lacksEdit(in strings: [String: String], from stored: TagData, to tags: TagData) -> Bool {
        allCases.contains { key in
            guard let string = strings[key.rawValue], key != .keyType else { return false }

            let value = key.value(in: tags)
            guard value != key.value(in: stored) else { return false }
            guard key == .keySignature else { return string != value ?? "" }

            let wanted = keyStrings(for: value, storedType: strings[keyType.rawValue])
            return wanted.isEmpty || wanted.contains { strings[$0.key] != nil && strings[$0.key] != $0.value }
        }
    }

    private func value(in tags: TagData) -> String? {
        if let tagKey { return tags.tags[tagKey].flatMap { $0.isEmpty ? nil : $0 } }
        return customTag.flatMap { tags.customTag(ignoringCaseOf: $0) }
    }
}

// MARK: - Key

extension AppleLoopKey {
    private static let minor = "minor"
    private static let major = "major"

    /// A root of neither type is spelled alone. Nil when `signature` is not a note.
    fileprivate static func musicalKey(signature: String, type: String?) -> String? {
        // Apple's loops spell C flat backwards: those that hold MIDI state B minor's two sharps in it.
        guard var key = MusicalKeyValue.parse(signature == "Bc" ? "B" : signature) else { return nil }

        switch type {
        case minor: key.value.tonality = .minor
        case major: key.value.tonality = .major
        default: break
        }

        return key.string(in: .standard)
    }

    /// The signature and type that hold `value`, empty for a value that does not parse.
    private static func keyStrings(for value: String?, storedType: String?) -> [String: String] {
        guard let value, !OrganizeMusicalKeyPlanner.offKeyValues.contains(value.lowercased()) else {
            return [keySignature.rawValue: "", keyType.rawValue: "neither"]
        }

        guard let key = MusicalKeyValue.parse(value) else { return [:] }

        let root = MusicalKeyValue(name: key.value.name, tonality: .unknown)
        let type: String

        switch key.value.tonality {
        case .minor: type = minor
        case .major: type = major
        case .unknown: type = storedType.flatMap { [minor, major, ""].contains($0) ? nil : $0 } ?? "both"
        }

        return [keySignature.rawValue: root.string(in: .standard, flats: key.spellsWithFlats) ?? "", keyType.rawValue: type]
    }
}
