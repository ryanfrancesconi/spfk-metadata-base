// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation

extension BEXTDescription {
    /// From iXML's `<BEXT>` element, for a file with no BEXT chunk of its own: a CAF, or a FLAC
    /// Sequoia wrote. Nil when the element has nothing recognizable. The loudness is the separate
    /// `<LOUDNESS>` element's, which alone is not a BEXT chunk.
    public init?(ixmlMetadata: IXMLMetadata) {
        let fields = [
            ixmlMetadata.bextVersion,
            ixmlMetadata.bextDescriptionText,
            ixmlMetadata.bextOriginator,
            ixmlMetadata.bextOriginatorReference,
            ixmlMetadata.bextOriginationDate,
            ixmlMetadata.bextOriginationTime,
            ixmlMetadata.bextTimeReferenceLow,
            ixmlMetadata.bextTimeReferenceHigh,
            ixmlMetadata.bextCodingHistory,
            ixmlMetadata.bextUMID,
        ]

        guard fields.contains(where: { $0 != nil }) else { return nil }

        self.init()

        if let v: Int16 = IXMLMetadata.number(ixmlMetadata.bextVersion) {
            version = v
        }

        sequenceDescription = ixmlMetadata.bextDescriptionText
        originator = ixmlMetadata.bextOriginator
        originatorReference = ixmlMetadata.bextOriginatorReference
        originationDate = ixmlMetadata.bextOriginationDate
        originationTime = ixmlMetadata.bextOriginationTime
        codingHistory = ixmlMetadata.bextCodingHistory
        umid = ixmlMetadata.bextUMID

        if let low: UInt64 = IXMLMetadata.number(ixmlMetadata.bextTimeReferenceLow) {
            timeReferenceLow = low
        }

        if let high: UInt64 = IXMLMetadata.number(ixmlMetadata.bextTimeReferenceHigh) {
            timeReferenceHigh = high
        }

        if let loudness = ixmlMetadata.loudnessDescription {
            loudnessDescription = loudness
        }
    }
}
