// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase

extension IXMLMetadata {
    /// `xml` with its `<BEXT>` element holding `bext`, for a file whose only BEXT is that element.
    /// `xml` itself when it already does; every other element is kept.
    ///
    /// `stored` is the BEXT in the file: a nil `bext` removes the element only when `stored` is not
    /// nil too. The loudness is in the separate `<LOUDNESS>` element, which changes only when
    /// `bext`'s differs from `stored`'s or `xml` has none.
    public static func merging(
        _ bext: BEXTDescription?, stored: BEXTDescription?, into xml: String?
    ) throws(IXMLElementPatch.Failure) -> String? {
        let bext = bext?.validated()
        let stored = stored?.validated()
        let current = xml.flatMap { try? IXMLMetadata(xml: $0) }
        let held = current.flatMap(BEXTDescription.init(ixmlMetadata:))?.validated()

        var patch = IXMLElementPatch()

        if let bext {
            let heldValues = held.map(elementValues(of:)) ?? [:]
            let values = elementValues(of: bext)

            for element in bextElements where values[element] != heldValues[element] {
                patch.change(element, in: .bext, to: values[element])
            }
        } else if held != nil, stored != nil {
            patch.remove.append("\(IXMLElement.bwfxml.rawValue)/\(IXMLElement.bext.rawValue)")
        }

        let heldLoudness = current?.loudnessDescription

        if let bext, heldLoudness == nil || bext.loudnessDescription != stored?.loudnessDescription ?? LoudnessDescription() {
            let heldValues = elementValues(of: heldLoudness ?? LoudnessDescription())
            let values = elementValues(of: bext.loudnessDescription)

            for element in loudnessElements where values[element] != heldValues[element] {
                patch.change(element, in: .loudness, to: values[element])
            }
        }

        guard !patch.set.isEmpty || !patch.remove.isEmpty else { return xml }

        if xml?.isEmpty ?? true {
            patch.set["\(IXMLElement.bwfxml.rawValue)/\(IXMLElement.ixmlVersion.rawValue)"] = currentVersion
        }

        return try patch.applied(to: xml ?? "")
    }

    private static let bextElements: [IXMLElement] = [
        .bextVersion, .bextDescription, .bextOriginator, .bextOriginatorReference, .bextOriginationDate,
        .bextOriginationTime, .bextTimeReferenceLow, .bextTimeReferenceHigh, .bextCodingHistory, .bextUMID,
    ]

    private static let loudnessElements: [IXMLElement] = [
        .loudnessValue, .loudnessRange, .maxTruePeakLevel, .maxMomentary, .maxShortTerm,
    ]

    /// An empty field is an absent one.
    private static func elementValues(of bext: BEXTDescription) -> [IXMLElement: String] {
        let values: [IXMLElement: String?] = [
            .bextVersion: "\(bext.version)",
            .bextDescription: bext.sequenceDescription,
            .bextOriginator: bext.originator,
            .bextOriginatorReference: bext.originatorReference,
            .bextOriginationDate: bext.originationDate,
            .bextOriginationTime: bext.originationTime,
            .bextTimeReferenceLow: bext.timeReferenceLow.map { "\($0)" },
            .bextTimeReferenceHigh: bext.timeReferenceHigh.map { "\($0)" },
            .bextCodingHistory: bext.codingHistory,
            .bextUMID: bext.umid,
        ]

        return values.compactMapValues { $0 }.filter { !$0.value.isEmpty }
    }

    /// Two decimal places, as ``xml`` writes them.
    private static func elementValues(of loudness: LoudnessDescription) -> [IXMLElement: String] {
        let values: [IXMLElement: Double?] = [
            .loudnessValue: loudness.loudnessIntegrated,
            .loudnessRange: loudness.loudnessRange,
            .maxTruePeakLevel: loudness.maxTruePeakLevel.map(Double.init),
            .maxMomentary: loudness.maxMomentaryLoudness,
            .maxShortTerm: loudness.maxShortTermLoudness,
        ]

        return values.compactMapValues { $0.map { String(format: "%.2f", $0) } }
    }
}

extension IXMLElementPatch {
    fileprivate mutating func change(_ element: IXMLElement, in container: IXMLElement, to value: String?) {
        let path = [.bwfxml, container, element].map(\.rawValue).joined(separator: "/")

        if let value {
            set[path] = value
        } else {
            remove.append(path)
        }
    }
}
