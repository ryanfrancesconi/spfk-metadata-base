// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import CoreImage
import Foundation
import SPFKAudioBase
import SPFKUtils
import SPFKVideo

/// Top-level metadata container for an audio file.
///
/// Aggregates tag properties, audio format info, BEXT data, iXML, markers, and embedded artwork
/// into a single `Codable`, `Sendable` type. Use `init(parsing:)` to read all metadata from a URL,
/// and `save(dirtyFlags:)` to write changes back (both in `SPFKMetadata`).
public struct MetaAudioFileDescription: Hashable, Sendable {
    /// The file URL this description was parsed from or will be saved to.
    public var url: URL

    #if os(macOS)
    /// Finder-level file properties (size, dates, tags) captured at parse time.
    public var urlProperties: URLProperties
    #endif

    /// The detected audio file format, or `nil` if the format could not be determined.
    public var fileType: AudioFileType?

    /// Channel count, sample rate, bit depth, duration, and related format details.
    public var audioFormat: AudioFormatProperties?

    /// Video stream technical properties (resolution, frame rate, codec, pixel aspect ratio,
    /// rotation). `nil` for pure-audio files.
    public var videoTrack: VideoTrackProperties?

    /// Every selectable audio track, in stored order. Empty for a file whose tracks have not been
    /// read, and one element for the ordinary single-track case - a caller offering a choice needs
    /// two or more.
    ///
    /// Read alongside ``videoTrack`` and by the same container-agnostic route, so a `.mkv` lists
    /// its tracks as readily as an `.mp4`.
    public var audioTracks: [AudioTrackDescription] = []

    /// The `VideoTrackProperties.currentParserVersion` the track readers last ran at, including a
    /// run that found nothing; nil when they never have. A store re-reads a row stamped behind it.
    public var trackReaderVersion: Int?

    /// The `currentTagReaderVersion` (spfk-metadata) the tags were last read at; nil when they were
    /// read before it existed. A store re-reads what an older reader may have read as empty.
    public var tagReaderVersion: Int?

    /// QuickTime user-data (GPS, capture device, creation date). `nil` for files with no
    /// QuickTime user-data.
    public var quickTimeUserData: QuickTimeUserData?

    /// ID3 / RIFF INFO tags and custom TXXX tags read from or to be written to the file.
    public var tagProperties: TagProperties = .init()

    /// Broadcast Wave Extension (BWF) chunk data. Only present for WAV/FLAC files that contain a BEXT chunk.
    public var bextDescription: BEXTDescription?

    /// A WAV's INFO fields no ``TagKey`` maps; nil when they were not read.
    public var riffInfoFields: RIFFInfoFields?

    /// Raw iXML chunk string extracted from WAV/FLAC files. `nil` for other formats or files without iXML.
    public var iXMLMetadata: String?

    /// The file's embedded XMP packet, if any.
    public var xmpMetadata: String?

    /// Ordered collection of audio markers (RIFF cue points, ID3 chapters, or AVFoundation chapters).
    public var markerCollection: AudioMarkerDescriptionCollection = .init()

    /// Embedded artwork and its thumbnail. The full `CGImage` is excluded from `Codable` serialization.
    public var artwork: ArtworkDescription = .init()

    /// Whether the file can be opened by `AVAudioFile` for playback.
    ///
    /// Set to `false` during parsing when the file's container structure is malformed in a way that
    /// AVFoundation reports 0 frames (e.g. WAV with wrong RIFF chunk size), even though TagLib can
    /// still read metadata. Persisted so the UI can show a warning on files loaded from saved playlists
    /// without re-probing on every decode.
    public var isAVPlayable: Bool = true

    /// Whether a decoder outside AVFoundation can read this file's audio.
    ///
    /// Set at parse from the container's own codec identifier rather than its extension. Persisted
    /// alongside ``isAVPlayable`` so a saved playlist does not re-probe.
    public var isDecodable: Bool = false

    /// Whether the content is DRM-protected. Set at parse from the asset, since `isAVPlayable`
    /// stays true for such a file and only a player finds out.
    public var isProtected: Bool = false

    /// The components the parse could not read. Encoded only when there are any, so a
    /// description stored without the key decodes as read.
    public var readStatus = MetadataReadStatus()

    #if os(macOS)
    public init(
        url: URL,
        urlProperties: URLProperties? = nil,
        fileType: AudioFileType? = nil,
        audioFormat: AudioFormatProperties? = nil,
        tagProperties: TagProperties? = nil,
        bextDescription: BEXTDescription? = nil,
        xmpMetadata: String? = nil,
        iXMLMetadata: String? = nil,
        markerCollection: AudioMarkerDescriptionCollection = .init()
    ) {
        self.url = url
        self.urlProperties = urlProperties ?? URLProperties(url: url)
        self.fileType = fileType
        self.audioFormat = audioFormat
        if let tagProperties { self.tagProperties = tagProperties }
        self.bextDescription = bextDescription
        self.xmpMetadata = xmpMetadata
        self.iXMLMetadata = iXMLMetadata
        self.markerCollection = markerCollection
    }
    #else
    public init(
        url: URL,
        fileType: AudioFileType? = nil,
        audioFormat: AudioFormatProperties? = nil,
        tagProperties: TagProperties? = nil,
        bextDescription: BEXTDescription? = nil,
        xmpMetadata: String? = nil,
        iXMLMetadata: String? = nil,
        markerCollection: AudioMarkerDescriptionCollection = .init()
    ) {
        self.url = url
        self.fileType = fileType
        self.audioFormat = audioFormat
        if let tagProperties { self.tagProperties = tagProperties }
        self.bextDescription = bextDescription
        self.xmpMetadata = xmpMetadata
        self.iXMLMetadata = iXMLMetadata
        self.markerCollection = markerCollection
    }
    #endif
}

extension MetaAudioFileDescription: Codable {
    enum CodingKeys: String, CodingKey {
        case url
        case urlProperties
        case fileType
        case audioFormat
        case videoTrack
        case audioTracks
        case trackReaderVersion
        case tagReaderVersion
        case quickTimeUserData
        case tagProperties
        case bextDescription
        case riffInfoFields
        case iXMLMetadata
        case xmpMetadata
        case markerCollection
        case artwork = "imageDescription"
        case isAVPlayable
        case isDecodable
        case isProtected
        case readFailures
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decode(URL.self, forKey: .url)
        #if os(macOS)
        urlProperties = try container.decodeIfPresent(URLProperties.self, forKey: .urlProperties) ?? URLProperties(url: url)
        #endif
        fileType = try container.decodeIfPresent(AudioFileType.self, forKey: .fileType)
        audioFormat = try container.decodeIfPresent(AudioFormatProperties.self, forKey: .audioFormat)
        videoTrack = try container.decodeIfPresent(VideoTrackProperties.self, forKey: .videoTrack)
        audioTracks = try container.decodeIfPresent([AudioTrackDescription].self, forKey: .audioTracks) ?? []
        trackReaderVersion = try container.decodeIfPresent(Int.self, forKey: .trackReaderVersion)
        tagReaderVersion = try container.decodeIfPresent(Int.self, forKey: .tagReaderVersion)
        quickTimeUserData = try container.decodeIfPresent(QuickTimeUserData.self, forKey: .quickTimeUserData)
        tagProperties = try container.decodeIfPresent(TagProperties.self, forKey: .tagProperties) ?? .init()
        bextDescription = try container.decodeIfPresent(BEXTDescription.self, forKey: .bextDescription)
        riffInfoFields = try container.decodeIfPresent(RIFFInfoFields.self, forKey: .riffInfoFields)
        iXMLMetadata = try container.decodeIfPresent(String.self, forKey: .iXMLMetadata)
        xmpMetadata = try container.decodeIfPresent(String.self, forKey: .xmpMetadata)
        markerCollection = try container.decodeIfPresent(AudioMarkerDescriptionCollection.self, forKey: .markerCollection) ?? .init()
        artwork = try container.decodeIfPresent(ArtworkDescription.self, forKey: .artwork) ?? .init()
        isAVPlayable = try container.decodeIfPresent(Bool.self, forKey: .isAVPlayable) ?? true
        // Absent on anything stored before this field, where the load gate asked the container
        // instead. Reproduced so a saved playlist keeps playing until the next parse replaces it
        // with the codec's answer.
        isDecodable = try container.decodeIfPresent(Bool.self, forKey: .isDecodable)
            ?? (fileType?.isMatroska == true)
        isProtected = try container.decodeIfPresent(Bool.self, forKey: .isProtected) ?? false

        readStatus = try container.decodeIfPresent(MetadataReadStatus.self, forKey: .readFailures) ?? MetadataReadStatus()
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(url, forKey: .url)
        #if os(macOS)
        try container.encode(urlProperties, forKey: .urlProperties)
        #endif
        try container.encodeIfPresent(fileType, forKey: .fileType)
        try container.encodeIfPresent(audioFormat, forKey: .audioFormat)
        try container.encodeIfPresent(videoTrack, forKey: .videoTrack)

        if audioTracks.isEmpty == false {
            try container.encode(audioTracks, forKey: .audioTracks)
        }
        try container.encodeIfPresent(trackReaderVersion, forKey: .trackReaderVersion)
        try container.encodeIfPresent(tagReaderVersion, forKey: .tagReaderVersion)
        try container.encodeIfPresent(quickTimeUserData, forKey: .quickTimeUserData)
        try container.encode(tagProperties, forKey: .tagProperties)
        try container.encodeIfPresent(bextDescription, forKey: .bextDescription)
        try container.encodeIfPresent(riffInfoFields, forKey: .riffInfoFields)
        try container.encodeIfPresent(iXMLMetadata, forKey: .iXMLMetadata)
        try container.encodeIfPresent(xmpMetadata, forKey: .xmpMetadata)
        try container.encode(markerCollection, forKey: .markerCollection)
        try container.encode(artwork, forKey: .artwork)
        try container.encode(isAVPlayable, forKey: .isAVPlayable)
        try container.encode(isDecodable, forKey: .isDecodable)
        try container.encode(isProtected, forKey: .isProtected)

        if readStatus.failed.isEmpty == false {
            try container.encode(readStatus, forKey: .readFailures)
        }
    }
}

// MARK: - Comparison

extension MetaAudioFileDescription {
    /// `==` plus the marker fields it cannot see.
    ///
    /// `AudioMarkerDescription.==` is identity by `markerID`, so the synthesized `==` reports two
    /// descriptions equal when a marker was renamed, recolored or moved. Anything deciding whether
    /// a value still needs writing has to ask this instead.
    public func hasContentChanges(from other: MetaAudioFileDescription) -> Bool {
        self != other || markerCollection.hasContentChanges(from: other.markerCollection)
    }

    /// Whether the fields a `.tags` save writes differ: tags, INFO fields, BEXT and iXML. INFO
    /// fields differ only when both sides read them, so a first read is not an edit.
    public func hasMetadataChanges(from other: MetaAudioFileDescription) -> Bool {
        tagProperties != other.tagProperties
            || infoFieldsDiffer(from: other)
            || bextDescription != other.bextDescription
            || iXMLMetadata != other.iXMLMetadata
    }

    private func infoFieldsDiffer(from other: MetaAudioFileDescription) -> Bool {
        if riffInfoFields?.tagsToMirror?.isNotEmpty == true { return true }
        guard let fields = riffInfoFields?.fields, let otherFields = other.riffInfoFields?.fields else { return false }
        return fields != otherFields
    }
}

// MARK: - Convenience functions

extension MetaAudioFileDescription {
    /// Returns the value of a standard tag, or `nil` if not present.
    public func tag(for tagKey: TagKey) -> String? {
        tagProperties.tag(for: tagKey)
    }

    /// Returns the value of a custom (TXXX) tag by its string key, or `nil` if not present.
    public func customTag(for key: String) -> String? {
        tagProperties.customTag(for: key)
    }

    /// Sets a standard tag value. Removal goes through ``tagProperties`` with a `nil` value.
    public mutating func set(tag key: TagKey, value: String) {
        tagProperties.set(tag: key, value: value)
    }

    /// Sets a custom (TXXX) tag value by its string key.
    public mutating func set(customTag key: String, value: String) {
        tagProperties.set(customTag: key, value: value)
    }

    /// Merges a BEXT key dictionary into the current BEXT description,
    /// creating a new `BEXTDescription` if one doesn't already exist.
    /// Returns `true` if the description actually changed.
    @discardableResult
    public mutating func merge(bext dictionary: BEXTKeyDictionary) -> Bool {
        let old = bextDescription

        if bextDescription == nil {
            bextDescription = BEXTDescription()
        }

        for item in dictionary {
            bextDescription?[item.key] = item.value
        }

        return bextDescription != old
    }
}

extension MetaAudioFileDescription: MediaFilePlayability {}
