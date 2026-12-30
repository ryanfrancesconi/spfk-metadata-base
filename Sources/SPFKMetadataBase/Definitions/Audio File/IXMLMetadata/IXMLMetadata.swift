// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase
import SPFKBase
import SPFKXML

/// iXML (BWFXML) chunk metadata, per http://www.gallery.co.uk/ixml/. Parse with ``init(xml:)``;
/// ``xml`` writes the modeled properties back into the parsed document.
///
/// Two are equal when their documents hold the same values, whatever their comments and layout.
public struct IXMLMetadata: Equatable, Sendable {
    public static func == (lhs: IXMLMetadata, rhs: IXMLMetadata) -> Bool {
        lhs.values == rhs.values
    }

    /// The text parsed from. ``xml`` applies the modeled values to a fresh parse of it, so unmodeled
    /// elements survive, and returns it as it is while no modeled value differs.
    let source: String

    // MARK: - Top-Level Properties

    /// iXML specification version (e.g., "1.52").
    public var version: String?

    public var project: String?

    public var scene: String?

    public var take: String?

    public var tape: String?

    /// Unique family identifier (groups related files from the same recording).
    public var familyUID: String?

    /// Family name (human-readable group name).
    public var familyName: String?

    public var fileUID: String?

    /// Free-form note or comment about the recording.
    public var note: String?

    /// Whether the take was circled (selected as a good take). `"TRUE"` or `"FALSE"`.
    public var circled: String?

    /// Whether the recording is a wild track (not synced to picture). `"TRUE"` or `"FALSE"`.
    public var wildTrack: String?

    // MARK: - SPEED Container

    /// Master speed (e.g., "23.976" for film).
    public var masterSpeed: String?

    public var currentSpeed: String?

    /// Timecode rate (e.g., "24", "25", "2997ND", "2997DF", "30").
    public var timecodeRate: String?

    /// Timecode flag (e.g., "NDF" for non-drop, "DF" for drop frame).
    public var timecodeFlag: String?

    /// File sample rate in Hz (e.g., "48000").
    public var fileSampleRate: String?

    /// Audio bit depth (e.g., "24").
    public var audioBitDepth: String?

    public var digitizerSampleRate: String?

    /// Timestamp high word (samples since midnight).
    public var timestampSamplesSinceMidnightHi: String?

    /// Timestamp low word (samples since midnight).
    public var timestampSamplesSinceMidnightLo: String?

    public var timestampSampleRate: String?

    // MARK: - TRACK_LIST Container

    public var tracks: [Track]?

    // MARK: - LOUDNESS Container

    public var loudnessDescription: LoudnessDescription?

    // MARK: - BEXT Container

    /// The BEXT chunk's fields, as mirrored in iXML.
    public var bextVersion: String?
    public var bextDescriptionText: String?
    public var bextOriginator: String?
    public var bextOriginatorReference: String?
    public var bextOriginationDate: String?
    public var bextOriginationTime: String?
    public var bextTimeReferenceLow: String?
    public var bextTimeReferenceHigh: String?
    public var bextCodingHistory: String?
    public var bextUMID: String?

    // MARK: - HISTORY Container

    public var originalFilename: String?

    public var parentFilename: String?

    public var parentUID: String?

    // MARK: - USER Container

    /// The container's raw XML; ``userFields`` and ``ucsFields`` parse it.
    public var userContent: String?

    // MARK: - ASWG Container

    /// The container's raw XML; ``aswgFields`` parses it.
    public var aswgContent: String?

    // MARK: - STEINBERG Container

    public var steinbergContent: String?

    // MARK: - LOCATION Container

    public var locationGPS: String?

    public var locationAltitude: String?

    public var locationTime: String?

    // MARK: - Initialization

    public init() {
        source = Self.emptyDocument.serialized
    }

    /// Throws when the string is not well-formed XML.
    public init(xml: String) throws {
        try self.init(document: Self.document(xml: xml), source: xml)
    }

    static var emptyDocument: MarkupDocument {
        MarkupDocument(root: MarkupElement(name: IXMLElement.bwfxml.rawValue))
    }

    /// A `&` that begins no entity is read as text, as some catalogers write it unescaped.
    static func document(xml: String) throws -> MarkupDocument {
        try MarkupDocument(xml: xml, escapesStrayAmpersands: true)
    }

    /// Expects a `<BWFXML>` root.
    public init(document: MarkupDocument) {
        self.init(document: document, source: document.serialized)
    }

    private init(document: MarkupDocument, source: String) {
        self.source = source

        guard let path = Self.modeledPath(in: document.root) else {
            Log.error("Failed to find BWFXML root element")
            return
        }

        let root = document.root[path]

        version = root[.ixmlVersion]?.text
        project = root[.project]?.text
        scene = root[.scene]?.text
        take = root[.take]?.text
        tape = root[.tape]?.text
        familyUID = root[.familyUID]?.text
        familyName = root[.familyName]?.text
        fileUID = root[.fileUID]?.text
        note = root[.note]?.text
        circled = root[.circled]?.text
        wildTrack = root[.wildTrack]?.text

        if let speed = root[.speed] {
            masterSpeed = speed[.masterSpeed]?.text
            currentSpeed = speed[.currentSpeed]?.text
            timecodeRate = speed[.timecodeRate]?.text
            timecodeFlag = speed[.timecodeFlag]?.text
            fileSampleRate = speed[.fileSampleRate]?.text
            audioBitDepth = speed[.audioBitDepth]?.text
            digitizerSampleRate = speed[.digitizerSampleRate]?.text
            timestampSamplesSinceMidnightHi = speed[.timestampSamplesSinceMidnightHi]?.text
            timestampSamplesSinceMidnightLo = speed[.timestampSamplesSinceMidnightLo]?.text
            timestampSampleRate = speed[.timestampSampleRate]?.text
        }

        if let trackList = root[.trackList] {
            tracks = Self.parseTracks(trackList: trackList)
        }

        if let loudness = root[.loudness] {
            loudnessDescription = Self.parseLoudness(element: loudness)
        }

        if let bext = root[.bext] {
            bextVersion = bext[.bextVersion]?.text
            bextDescriptionText = bext[.bextDescription]?.text
            bextOriginator = bext[.bextOriginator]?.text
            bextOriginatorReference = bext[.bextOriginatorReference]?.text
            bextOriginationDate = bext[.bextOriginationDate]?.text
            bextOriginationTime = bext[.bextOriginationTime]?.text
            bextTimeReferenceLow = bext[.bextTimeReferenceLow]?.text
            bextTimeReferenceHigh = bext[.bextTimeReferenceHigh]?.text
            bextCodingHistory = bext[.bextCodingHistory]?.text
            bextUMID = bext[.bextUMID]?.text
        }

        if let history = root[.history] {
            originalFilename = history[.originalFilename]?.text
            parentFilename = history[.parentFilename]?.text
            parentUID = history[.parentUID]?.text
        }

        if let user = root[.user], user.hasElements {
            userContent = user.serialized
        }

        if let aswg = root[.aswg], aswg.hasElements {
            aswgContent = aswg.serialized
        }

        if let steinberg = root[.steinberg], steinberg.hasElements {
            steinbergContent = steinberg.serialized
        }

        if let location = root[.location] {
            locationGPS = location[.locationGPS]?.text
            locationAltitude = location[.locationAltitude]?.text
            locationTime = location[.locationTime]?.text
        }
    }
}

// MARK: - Private Helpers

extension IXMLMetadata {
    /// The `BWFXML` element the properties are read from: a child of the root, else the root itself.
    static func modeledPath(in root: MarkupElement) -> IndexPath? {
        let name = IXMLElement.bwfxml.rawValue
        if let index = root.indices(named: name).first { return [index] }
        return root.name == name ? [] : nil
    }

    static func parseTracks(trackList: MarkupElement) -> [Track]? {
        let tracks = trackList.elements(named: IXMLElement.track.rawValue).map { element in
            Track(
                channelIndex: element[.channelIndex]?.text,
                interleaveIndex: element[.interleaveIndex]?.text,
                name: element[.name]?.text,
                function: element[.function]?.text
            )
        }

        return tracks.isEmpty ? nil : tracks
    }

    /// Values are stored untrimmed, so a number is parsed from the trimmed text.
    static func number<T: LosslessStringConvertible>(_ value: String?) -> T? {
        value.flatMap { T($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    static func parseLoudness(element: MarkupElement) -> LoudnessDescription? {
        let integrated: Float64? = number(element[.loudnessValue]?.text)
        let range: Float64? = number(element[.loudnessRange]?.text)
        let truePeak: Float32? = number(element[.maxTruePeakLevel]?.text)
        let momentary: Float64? = number(element[.maxMomentary]?.text)
        let shortTerm: Float64? = number(element[.maxShortTerm]?.text)

        let desc = LoudnessDescription(
            loudnessIntegrated: integrated,
            loudnessRange: range,
            maxTruePeakLevel: truePeak,
            maxMomentaryLoudness: momentary,
            maxShortTermLoudness: shortTerm
        )

        return desc == LoudnessDescription() ? nil : desc
    }
}
