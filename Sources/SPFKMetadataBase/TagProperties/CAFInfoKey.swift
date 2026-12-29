// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

/// The keys Apple defines for a CAF's `info` chunk, spelled as `AudioFile.h`'s
/// `kAFInfoDictionary_…` constants. An application's own key holds an uppercase character.
public enum CAFInfoKey: String, CaseIterable, Sendable {
    case album
    case approximateDuration = "approximate duration in seconds"
    case artist
    case channelLayout = "channel layout"
    case comments
    case composer
    case copyright
    case encodingApplication = "encoding application"
    case genre
    case isrc = "ISRC"
    case keySignature = "key signature"
    case lyricist
    case nominalBitRate = "nominal bit rate"
    case recordedDate = "recorded date"
    case sourceBitDepth = "source bit depth"
    case sourceEncoder = "source encoder"
    case subtitle
    case tempo
    case timeSignature = "time signature"
    case title
    case trackNumber = "track number"
    case year

    /// Nil for a key that describes the encoding rather than the content, which is not shown.
    public var tagKey: TagKey? {
        switch self {
        case .album: .album
        case .artist: .artist
        case .comments: .comment
        case .composer: .composer
        case .copyright: .copyright
        case .genre: .genre
        case .isrc: .isrc
        case .keySignature: .initialKey
        case .lyricist: .lyricist
        case .recordedDate, .year: .date
        case .subtitle: .subtitle
        case .tempo: .bpm
        case .timeSignature: .timeSignature
        case .title: .title
        case .trackNumber: .trackNumber
        case .approximateDuration, .channelLayout, .encodingApplication, .nominalBitRate, .sourceBitDepth, .sourceEncoder: nil
        }
    }
}

extension TagData {
    /// The tags of a CAF's `info` strings, a `recorded date` standing in for the `year` it extends.
    /// ``RIFFInfoFields/init(cafInfo:)`` holds the keys no tag maps.
    public init(cafInfo info: [String: String]) {
        self.init()

        for (name, value) in info where name != CAFInfoKey.recordedDate.rawValue {
            guard let tag = CAFInfoKey(rawValue: name)?.tagKey else { continue }
            tags[tag] = value.removingC0ControlsExceptLineBreaksAndTabs
        }

        if let recorded = info[CAFInfoKey.recordedDate.rawValue], recorded.hasPrefix(tags[.date] ?? "") {
            tags[.date] = recorded.removingC0ControlsExceptLineBreaksAndTabs
        }
    }
}

extension RIFFInfoFields {
    /// The keys of a CAF's `info` strings that Apple does not define, without the private ones
    /// (a leading period), which are not for display.
    public init(cafInfo info: [String: String]) {
        self.init()

        for (name, value) in info where Self.isCAFField(name) {
            set(field: name, value: value)
        }
    }

    static func isCAFField(_ name: String) -> Bool {
        !name.hasPrefix(".") && CAFInfoKey(rawValue: name) == nil
    }
}
