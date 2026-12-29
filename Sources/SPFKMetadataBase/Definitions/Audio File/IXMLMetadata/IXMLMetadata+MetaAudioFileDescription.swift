// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

@preconcurrency import AEXML
import Foundation
import SPFKAudioBase
import SPFKBase

extension IXMLMetadata {
    /// The IXML_VERSION written into a document this package creates.
    public static let currentVersion = "1.52"

    /// Fills SPEED, TRACK_LIST, BEXT, LOUDNESS, HISTORY and USER from the file's format, tags and BEXT.
    public init(from description: MetaAudioFileDescription) {
        self.init()

        version = Self.currentVersion

        let userFieldTags: [(WritableKeyPath<IXMLUserFields, String?>, TagKey)] = [
            (\.trackTitle, .title),
            (\.description, .comment),
            (\.keywords, .keywords),
            (\.artist, .artist),
            (\.cdTitle, .album),
            (\.publisher, .label),
        ]

        var user = IXMLUserFields()
        for (keyPath, tag) in userFieldTags {
            if let value = description.tag(for: tag), value.isNotEmpty {
                user[keyPath: keyPath] = value
            }
        }
        if !user.isEmpty {
            setUserFields(user)
        }

        if let format = description.audioFormat {
            fileSampleRate = "\(Int(format.sampleRate))"

            if let bits = format.bitsPerChannel {
                audioBitDepth = "\(bits)"
            }

            if format.channelCount > 0 {
                tracks = (1 ... Int(format.channelCount)).map {
                    Track(channelIndex: "\($0)", interleaveIndex: "\($0)")
                }
            }
        }

        if let bext = description.bextDescription {
            bextVersion = "\(bext.version)"
            bextDescriptionText = bext.sequenceDescription
            bextOriginator = bext.originator
            bextOriginatorReference = bext.originatorReference
            bextOriginationDate = bext.originationDate
            bextOriginationTime = bext.originationTime

            if let value = bext.timeReferenceLow {
                bextTimeReferenceLow = "\(value)"
            }
            if let value = bext.timeReferenceHigh {
                bextTimeReferenceHigh = "\(value)"
            }

            bextCodingHistory = bext.codingHistory
            bextUMID = bext.umid

            // BEXT v2 carries loudness.
            let loudness = bext.loudnessDescription.validated()
            if loudness != LoudnessDescription() {
                loudnessDescription = loudness
            }
        }

        originalFilename = description.url.lastPathComponent
    }
}
