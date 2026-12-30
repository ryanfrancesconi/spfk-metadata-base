// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase
import SPFKXML

/// Writes an ``IXMLMetadata``'s modeled properties into a `BWFXML` element.
struct IXMLElementWriter {
    let metadata: IXMLMetadata

    /// Whether a modeled element that reads as nil is removed. When false it is left as it is.
    let removesEmptyElements: Bool

    func apply(to root: inout MarkupElement) {
        set(&root, .ixmlVersion, metadata.version)
        set(&root, .project, metadata.project)
        set(&root, .scene, metadata.scene)
        set(&root, .take, metadata.take)
        set(&root, .tape, metadata.tape)
        set(&root, .familyUID, metadata.familyUID)
        set(&root, .familyName, metadata.familyName)
        set(&root, .fileUID, metadata.fileUID)
        set(&root, .note, metadata.note)
        set(&root, .circled, metadata.circled)
        set(&root, .wildTrack, metadata.wildTrack)

        update(container: .speed, in: &root) { speed in
            set(&speed, .masterSpeed, metadata.masterSpeed)
            set(&speed, .currentSpeed, metadata.currentSpeed)
            set(&speed, .timecodeRate, metadata.timecodeRate)
            set(&speed, .timecodeFlag, metadata.timecodeFlag)
            set(&speed, .fileSampleRate, metadata.fileSampleRate)
            set(&speed, .audioBitDepth, metadata.audioBitDepth)
            set(&speed, .digitizerSampleRate, metadata.digitizerSampleRate)
            set(&speed, .timestampSamplesSinceMidnightHi, metadata.timestampSamplesSinceMidnightHi)
            set(&speed, .timestampSamplesSinceMidnightLo, metadata.timestampSamplesSinceMidnightLo)
            set(&speed, .timestampSampleRate, metadata.timestampSampleRate)
        }

        updateTrackList(in: &root)
        updateLoudness(in: &root)

        update(container: .bext, in: &root) { bext in
            set(&bext, .bextVersion, metadata.bextVersion)
            set(&bext, .bextDescription, metadata.bextDescriptionText)
            set(&bext, .bextOriginator, metadata.bextOriginator)
            set(&bext, .bextOriginatorReference, metadata.bextOriginatorReference)
            set(&bext, .bextOriginationDate, metadata.bextOriginationDate)
            set(&bext, .bextOriginationTime, metadata.bextOriginationTime)
            set(&bext, .bextTimeReferenceLow, metadata.bextTimeReferenceLow)
            set(&bext, .bextTimeReferenceHigh, metadata.bextTimeReferenceHigh)
            set(&bext, .bextCodingHistory, metadata.bextCodingHistory)
            set(&bext, .bextUMID, metadata.bextUMID)
        }

        update(container: .history, in: &root) { history in
            set(&history, .originalFilename, metadata.originalFilename)
            set(&history, .parentFilename, metadata.parentFilename)
            set(&history, .parentUID, metadata.parentUID)
        }

        updateRaw(.user, in: &root, metadata.userContent)
        updateRaw(.steinberg, in: &root, metadata.steinbergContent)
        updateRaw(.aswg, in: &root, metadata.aswgContent)

        update(container: .location, in: &root) { location in
            set(&location, .locationGPS, metadata.locationGPS)
            set(&location, .locationAltitude, metadata.locationAltitude)
            set(&location, .locationTime, metadata.locationTime)
        }

        // Text beside elements is not a value, nor is what is left of it once they are removed.
        if removesEmptyElements, !root.hasElements {
            root.text = nil
        }
    }
}

// MARK: - Elements

extension IXMLElementWriter {
    /// A control character XML cannot hold is left out here, or a value holding one would never
    /// equal the text written for it.
    private func set(_ parent: inout MarkupElement, _ key: IXMLElement, _ value: String?) {
        guard let value = value?.removingC0ControlsExceptLineBreaksAndTabs, !value.isEmpty else {
            if removesEmptyElements || parent[key]?.text != nil {
                parent.removeAll(named: key.rawValue)
            }
            return
        }

        parent.updateOrAdd(key.rawValue) { $0.text = value }
    }

    /// Creates the container when `body` gives it an element, and removes it when `body` leaves it
    /// without any and it holds no comment.
    private func update(container key: IXMLElement, in root: inout MarkupElement, _ body: (inout MarkupElement) -> Void) {
        guard let existing = root[key] else {
            var element = MarkupElement(name: key.rawValue)
            body(&element)
            if element.hasElements { root.append(element) }
            return
        }

        var isLeftEmpty = false

        root.updateFirst(key.rawValue) { element in
            body(&element)
            isLeftEmpty = !element.hasElements && !element.holdsComment
        }

        if isLeftEmpty, removesEmptyElements || existing.hasElements {
            removeFirst(key, in: &root)
        }
    }

    /// Tracks map onto the existing TRACK elements by position, so a track's unmodeled children stay with it.
    private func updateTrackList(in root: inout MarkupElement) {
        let tracks = metadata.tracks?.isEmpty == true ? nil : metadata.tracks
        let existing = root[.trackList]

        guard removesEmptyElements || existing.flatMap(IXMLMetadata.parseTracks) != tracks else { return }

        guard let tracks else {
            removeFirst(.trackList, in: &root)
            return
        }

        root.updateOrAdd(IXMLElement.trackList.rawValue) { trackList in
            set(&trackList, .trackCount, "\(tracks.count)")

            let name = IXMLElement.track.rawValue
            let surplus = trackList.indices(named: name).dropFirst(tracks.count)
            trackList.remove(at: surplus.map { [$0] })

            let indices = trackList.indices(named: name)

            for (track, index) in zip(tracks, indices) {
                trackList.update(at: [index]) { set(&$0, track) }
            }

            for track in tracks.dropFirst(indices.count) {
                var element = MarkupElement(name: name)
                set(&element, track)
                trackList.append(element)
            }
        }
    }

    private func set(_ element: inout MarkupElement, _ track: IXMLMetadata.Track) {
        set(&element, .channelIndex, track.channelIndex)
        set(&element, .interleaveIndex, track.interleaveIndex)
        set(&element, .name, track.name)
        set(&element, .function, track.function)
    }

    private func updateLoudness(in root: inout MarkupElement) {
        guard root[.loudness].flatMap(IXMLMetadata.parseLoudness) != metadata.loudnessDescription else { return }

        guard let loudness = metadata.loudnessDescription, loudness != LoudnessDescription() else {
            removeFirst(.loudness, in: &root)
            return
        }

        let values: [(key: IXMLElement, value: Double?)] = [
            (.loudnessValue, loudness.loudnessIntegrated),
            (.loudnessRange, loudness.loudnessRange),
            (.maxTruePeakLevel, loudness.maxTruePeakLevel.map(Double.init)),
            (.maxMomentary, loudness.maxMomentaryLoudness),
            (.maxShortTerm, loudness.maxShortTermLoudness),
        ]

        var element = MarkupElement(name: IXMLElement.loudness.rawValue)
        for (key, value) in values {
            guard let value else { continue }
            element.append(MarkupElement(name: key.rawValue, text: String(format: "%.2f", value)))
        }

        root.updateOrAdd(element.name) { $0 = element }
    }

    /// A container held as raw XML. Content that does not parse leaves the existing element as it is.
    private func updateRaw(_ key: IXMLElement, in root: inout MarkupElement, _ content: String?) {
        guard let content else {
            // The content is nil for an element without child elements.
            if root[key]?.hasElements == true { removeFirst(key, in: &root) }
            return
        }

        guard let replacement = try? IXMLMetadata.document(xml: content).root else { return }

        root.updateOrAdd(key.rawValue) { element in
            if element.hasElements || element.children.isEmpty {
                element = replacement
            } else {
                // The content was read as nil, so it lacks the comments and text already here.
                element.attributes.merge(replacement.attributes) { _, new in new }
                replacement.elements.forEach { element.append($0) }
            }
        }
    }

    private func removeFirst(_ key: IXMLElement, in root: inout MarkupElement) {
        guard let index = root.indices(named: key.rawValue).first else { return }
        root.remove(at: [[index]])
    }
}

extension MarkupElement {
    fileprivate var holdsComment: Bool {
        children.contains { if case .comment = $0 { true } else { false } }
    }
}
