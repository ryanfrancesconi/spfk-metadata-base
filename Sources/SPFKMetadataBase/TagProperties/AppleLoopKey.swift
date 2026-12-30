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
                tags[.initialKey] = AppleLoopKey.musicalKey(signature: value, type: strings[AppleLoopKey.keyType.rawValue])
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
}
