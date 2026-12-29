import Foundation
import SPFKAudioBase
import Testing

@testable import SPFKMetadataBase

// MARK: - BEXTDescription Codable round-trip and dictionary tests

struct BEXTCodableTests {
    @Test func codableRoundTripV0() throws {
        var original = BEXTDescription()
        original.version = 0
        original.sequenceDescription = "Test Description"
        original.originator = "Test Originator"
        original.originatorReference = "REF123"
        original.originationDate = "2025-01-15"
        original.originationTime = "14:30:00"
        original.codingHistory = "A=PCM,F=44100,W=16,M=stereo"
        original.timeReferenceLow = 44100
        original.timeReferenceHigh = 0

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BEXTDescription.self, from: data)

        #expect(decoded.version == 0)
        #expect(decoded.sequenceDescription == "Test Description")
        #expect(decoded.originator == "Test Originator")
        #expect(decoded.originatorReference == "REF123")
        #expect(decoded.originationDate == "2025-01-15")
        #expect(decoded.originationTime == "14:30:00")
        #expect(decoded.codingHistory == "A=PCM,F=44100,W=16,M=stereo")
        #expect(decoded.timeReferenceLow == 44100)
        #expect(decoded.timeReferenceHigh == 0)
        // version 0: no UMID
        #expect(decoded.umid == nil)
    }

    @Test func codableRoundTripV1() throws {
        var original = BEXTDescription()
        original.version = 1
        original.umid = "TESTUMID123"
        original.originator = "Logic Pro"

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BEXTDescription.self, from: data)

        #expect(decoded.version == 1)
        #expect(decoded.umid == "TESTUMID123")
        #expect(decoded.originator == "Logic Pro")
    }

    @Test func codableRoundTripV2() throws {
        var original = BEXTDescription()
        original.version = 2
        original.umid = "UMID"
        original.loudnessDescription.loudnessIntegrated = -23.0
        original.loudnessDescription.loudnessRange = -14.0
        original.loudnessDescription.maxTruePeakLevel = -1.0
        original.loudnessDescription.maxMomentaryLoudness = -20.0
        original.loudnessDescription.maxShortTermLoudness = -18.0

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BEXTDescription.self, from: data)

        #expect(decoded.version == 2)
        #expect(decoded.loudnessDescription.loudnessIntegrated == -23.0)
        #expect(decoded.loudnessDescription.loudnessRange == -14.0)
        #expect(decoded.loudnessDescription.maxTruePeakLevel == -1.0)
        #expect(decoded.loudnessDescription.maxMomentaryLoudness == -20.0)
        #expect(decoded.loudnessDescription.maxShortTermLoudness == -18.0)
    }

    /// Raising the version is the file writer's job, so a copy keeps fields the version predates.
    @Test func codableKeepsFieldsTheVersionDoesNotAnnounce() throws {
        var original = BEXTDescription()
        original.version = 0
        original.umid = "TESTUMID123"
        original.loudnessDescription.loudnessIntegrated = -23.0

        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(original)
        let decoded = try PropertyListDecoder().decode(BEXTDescription.self, from: data)

        #expect(decoded == original)
    }

    @Test func codableEmpty() throws {
        let original = BEXTDescription()
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(BEXTDescription.self, from: data)

        #expect(decoded.version == 0)
        #expect(decoded.sequenceDescription == nil)
        #expect(decoded.originator == nil)
    }
}

// MARK: - BEXTDescription.validated()

struct BEXTValidatedTests {
    @Test func validatedClearsAllZeroUmid() {
        var desc = BEXTDescription()
        desc.umid = "0000000000"
        let validated = desc.validated()
        #expect(validated.umid == "")
    }

    @Test func validatedClearsAllZeroDate() {
        var desc = BEXTDescription()
        desc.originationDate = "0000000000"
        let validated = desc.validated()
        #expect(validated.originationDate == "")
    }

    @Test func validatedClearsAllZeroTime() {
        var desc = BEXTDescription()
        desc.originationTime = "00000000"
        let validated = desc.validated()
        #expect(validated.originationTime == "")
    }

    @Test func validatedClearsZeroTimeRef() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 0
        desc.timeReferenceHigh = 0
        let validated = desc.validated()
        #expect(validated.timeReferenceLow == nil)
        #expect(validated.timeReferenceHigh == nil)
    }

    @Test func validatedPreservesNonZero() {
        var desc = BEXTDescription()
        desc.umid = "SPONGEFORK"
        desc.originationDate = "2025-01-01"
        desc.originationTime = "12:00:00"
        desc.timeReferenceLow = 44100
        desc.timeReferenceHigh = 1

        let validated = desc.validated()
        #expect(validated.umid == "SPONGEFORK")
        #expect(validated.originationDate == "2025-01-01")
        #expect(validated.originationTime == "12:00:00")
        #expect(validated.timeReferenceLow == 44100)
        #expect(validated.timeReferenceHigh == 1)
    }
}

// MARK: - BEXTDescription timeReference

struct BEXTTimeReferenceTests {
    @Test func timeReferenceGetSet() {
        var desc = BEXTDescription()
        desc.timeReference = 88200

        #expect(desc.timeReferenceLow == 88200)
        #expect(desc.timeReferenceHigh == 0)
        #expect(desc.timeReference == 88200)
    }

    /// 25 hours at 48 kHz exceeds a UInt32, so the low word rolls over into the high one.
    @Test func timeReferenceOverflowsIntoTheHighWord() {
        var desc = BEXTDescription()

        let value: UInt64 = 25 * 60 * 60 * 48000
        desc.timeReference = value

        #expect(desc.timeReferenceHigh == 1)
        #expect(desc.timeReferenceLow == 25_032_704)
        #expect(desc.timeReference == value)
    }

    @Test func timeReferenceNil() {
        var desc = BEXTDescription()
        #expect(desc.timeReference == nil)

        desc.timeReference = 100
        #expect(desc.timeReference == 100)

        desc.timeReference = nil
        #expect(desc.timeReferenceLow == nil)
        #expect(desc.timeReferenceHigh == nil)
    }

    @Test func timeReferencePartialNilLow() {
        var desc = BEXTDescription()
        desc.timeReferenceHigh = 1
        // low is nil, so timeReference should be nil
        #expect(desc.timeReference == nil)
    }

    @Test func timeReferencePartialNilHigh() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 1000
        // high is nil, so timeReference should be nil
        #expect(desc.timeReference == nil)
    }

    @Test func timeReferenceInSeconds() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 88200
        desc.timeReferenceHigh = 0
        desc.sampleRate = 44100

        #expect(desc.timeReferenceInSeconds == 2.0)
    }

    @Test func timeReferenceInSecondsNilWithoutSampleRate() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 88200
        desc.timeReferenceHigh = 0

        #expect(desc.timeReferenceInSeconds == nil)
    }

    @Test func timeReferenceInSecondsNilWithZeroSampleRate() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 88200
        desc.timeReferenceHigh = 0
        desc.sampleRate = 0

        #expect(desc.timeReferenceInSeconds == nil)
    }

    @Test func timeReferenceString() {
        var desc = BEXTDescription()
        desc.timeReferenceLow = 172_800_000
        desc.timeReferenceHigh = 0
        desc.sampleRate = 48000

        let str = desc.timeReferenceString
        #expect(str != nil)
        #expect(str!.contains("1:00:00"))
    }

    @Test func timeReferenceStringNil() {
        let desc = BEXTDescription()
        #expect(desc.timeReferenceString == nil)
    }
}

// MARK: - BEXTDescription.Key

struct BEXTKeyTests {
    @Test func initFromDisplayName() {
        for key in BEXTDescription.Key.allCases {
            let recovered = BEXTDescription.Key(displayName: key.displayName)
            #expect(recovered == key, "Failed round-trip for \(key)")
        }
    }

    @Test func initFromDisplayNameNil() {
        #expect(BEXTDescription.Key(displayName: "Nonexistent") == nil)
    }

    @Test func isEditable() {
        #expect(BEXTDescription.Key.originator.isEditable)
        #expect(BEXTDescription.Key.description.isEditable)
        #expect(BEXTDescription.Key.umid.isEditable)
        #expect(BEXTDescription.Key.codingHistory.isEditable)
        #expect(!BEXTDescription.Key.version.isEditable)
    }
}

// MARK: - BEXTDescription dictionary subscript

struct BEXTDictionaryTests {
    @Test func subscriptGet() {
        var desc = BEXTDescription()
        desc.originator = "Test"
        #expect(desc[.originator] == "Test")
    }

    @Test func subscriptSet() {
        var desc = BEXTDescription()
        desc[.originator] = "New Originator"
        #expect(desc.originator == "New Originator")
    }

    @Test func dictionaryGetter() {
        var desc = BEXTDescription()
        desc.originator = "Originator"
        desc.originationDate = "2025-01-01"
        desc.version = 2

        let dict = desc.dictionary
        #expect(dict[.originator] == "Originator")
        #expect(dict[.originationDate] == "2025-01-01")
        #expect(dict[.version] == "2")
    }

    @Test func dictionaryGetterNilValues() {
        let desc = BEXTDescription()
        let dict = desc.dictionary

        // nil properties should have nil values
        #expect(dict[.originator] == nil as String?)
        #expect(dict[.umid] == nil as String?)
    }

    @Test func dictionarySetter() {
        var desc = BEXTDescription()
        desc.dictionary = [
            .originator: "Ryan",
            .originatorReference: "REF123",
            .originationDate: "2025-06-15",
            .originationTime: "10:30:00",
            .umid: "UMID_VALUE",
            .description: "A description",
            .version: "2",
        ]

        #expect(desc.originator == "Ryan")
        #expect(desc.originatorReference == "REF123")
        #expect(desc.originationDate == "2025-06-15")
        #expect(desc.originationTime == "10:30:00")
        #expect(desc.umid == "UMID_VALUE")
        #expect(desc.sequenceDescription == "A description")
        #expect(desc.version == 2)
    }

    @Test func setLoudnessViaDict() {
        var desc = BEXTDescription()
        desc.dictionary = [
            .loudnessIntegrated: "-14.0",
            .loudnessRange: "9.5",
            .maxTruePeakLevel: "-1.0",
            .maxMomentaryLoudness: "-10.0",
            .maxShortTermLoudness: "-12.0",
        ]

        #expect(desc.loudnessDescription.loudnessIntegrated == -14.0)
        #expect(desc.loudnessDescription.loudnessRange == 9.5)
        #expect(desc.loudnessDescription.maxTruePeakLevel == -1.0)
        #expect(desc.loudnessDescription.maxMomentaryLoudness == -10.0)
        #expect(desc.loudnessDescription.maxShortTermLoudness == -12.0)
    }

    @Test func setTimeReferenceViaDict() {
        var desc = BEXTDescription()
        desc.dictionary = [
            .timeReferenceSamples: "88200"
        ]

        #expect(desc.timeReference == 88200)
    }

    @Test func dictionaryGetLoudness() {
        var desc = BEXTDescription()
        desc.loudnessDescription.loudnessIntegrated = -23.0
        desc.loudnessDescription.loudnessRange = -14.0

        let dict = desc.dictionary
        #expect(dict[.loudnessIntegrated] != nil)
        #expect(dict[.loudnessRange] != nil)
    }

    @Test func dictionaryInitializer() {
        let dict: BEXTKeyDictionary = [
            .originator: "Test",
            .version: "1",
        ]

        let desc = BEXTDescription(dictionary: dict)
        #expect(desc.originator == "Test")
        #expect(desc.version == 1)
    }
}

// MARK: - Clearing BEXT fields

struct BEXTClearingTests {
    private func populated() -> BEXTDescription {
        var bext = BEXTDescription()
        bext.version = 2
        bext.timeReference = 88200
        bext.loudnessDescription.loudnessIntegrated = -23
        bext.loudnessDescription.loudnessRange = 9.5
        bext.loudnessDescription.maxTruePeakLevel = -1
        bext.loudnessDescription.maxMomentaryLoudness = -10
        bext.loudnessDescription.maxShortTermLoudness = -12
        return bext
    }

    @Test(arguments: [nil, ""] as [String?])
    func emptyingANumericFieldClearsIt(value: String?) {
        let numericKeys = BEXTDescription.Key.allCases.filter(\.isNumeric)
        #expect(numericKeys.isNotEmpty)

        for key in numericKeys {
            var bext = populated()
            #expect(bext[key] != nil, "\(key)")

            bext[key] = value
            #expect(bext[key] == nil, "\(key)")
        }
    }

    @Test func emptyingTheTimeReferenceClearsBothWords() {
        var bext = populated()
        bext[.timeReferenceSamples] = ""

        #expect(bext.timeReferenceLow == nil)
        #expect(bext.timeReferenceHigh == nil)
    }

    @Test func textThatIsNotANumberKeepsTheOldValue() {
        var bext = populated()
        bext[.loudnessIntegrated] = "abc"

        #expect(bext.loudnessDescription.loudnessIntegrated == -23)
        #expect(!BEXTDescription.Key.loudnessIntegrated.accepts("abc"))
        #expect(BEXTDescription.Key.loudnessIntegrated.accepts(""))
        #expect(BEXTDescription.Key.loudnessIntegrated.accepts(nil))
        #expect(!BEXTDescription.Key.timeReferenceSamples.accepts("-1"))
        #expect(BEXTDescription.Key.originator.accepts("abc"))
    }

    @Test func clearingThroughMergeIsAChange() {
        var description = MetaAudioFileDescription(url: URL(fileURLWithPath: "/tmp/test.wav"), bextDescription: populated())

        let changed = description.merge(bext: [.loudnessIntegrated: ""])

        #expect(changed)
        #expect(description.bextDescription?.loudnessDescription.loudnessIntegrated == nil)
    }

    @Test func formattedTimeReferenceIsReadOnly() {
        #expect(!BEXTDescription.Key.timeReferenceString.isEditable)
    }

    /// A field whose combined form reads as nil must survive a write to another key.
    @Test func aSingleKeyWriteTouchesOnlyItsKey() {
        var bext = BEXTDescription()
        bext.timeReferenceLow = 5
        bext.timeReferenceHigh = nil

        bext[.originator] = "x"

        #expect(bext.timeReferenceLow == 5)
    }
}

// MARK: - BEXTKeyDictionary.init(labels:)

struct BEXTKeyDictionaryLabelsTests {
    @Test func labelsInitWithKnownKeys() {
        let dict = BEXTKeyDictionary(labels: [
            (label: "Originator", value: "Test Studio"),
            (label: "Description", value: "A test file"),
        ])

        #expect(dict[.originator] == "Test Studio")
        #expect(dict[.description] == "A test file")
    }

    @Test func labelsInitAlwaysSetsVersion() {
        let dict = BEXTKeyDictionary(labels: [
            (label: "Originator", value: "Studio"),
        ])

        #expect(dict[.version] == BEXTDescription.defaultVersionString)
    }

    @Test func labelsInitVersionNotOverridden() {
        // Even if a label provides a different version, the default should win
        // because version is set first and then the loop may overwrite it
        let dict = BEXTKeyDictionary(labels: [
            (label: "Version", value: "1"),
        ])

        // The loop finds Key.version via displayName and overwrites
        #expect(dict[.version] == "1")
    }

    @Test func labelsInitIgnoresUnknownKeys() {
        let dict = BEXTKeyDictionary(labels: [
            (label: "Originator", value: "Studio"),
            (label: "UNKNOWN_FIELD", value: "ignored"),
        ])

        #expect(dict.count == 2) // version + originator
        #expect(dict[.originator] == "Studio")
        #expect(dict[.version] == BEXTDescription.defaultVersionString)
    }

    @Test func labelsInitEmpty() {
        let dict = BEXTKeyDictionary(labels: [])

        // Should only contain the default version
        #expect(dict.count == 1)
        #expect(dict[.version] == BEXTDescription.defaultVersionString)
    }

    @Test func labelsInitAllEditableKeys() {
        let editableKeys = BEXTDescription.Key.allCases.filter(\.isEditable)
        let labels = editableKeys.map { (label: $0.displayName, value: "test_\($0.displayName)") }

        let dict = BEXTKeyDictionary(labels: labels)

        for key in editableKeys {
            #expect(dict[key] == "test_\(key.displayName)")
        }
    }

    @Test func labelsInitRoundTripViaBEXTDescription() {
        let dict = BEXTKeyDictionary(labels: [
            (label: "Originator", value: "Test"),
            (label: "Origination Date", value: "2025-01-15"),
            (label: "UMID", value: "TESTUMID"),
        ])

        let desc = BEXTDescription(dictionary: dict)

        #expect(desc.originator == "Test")
        #expect(desc.originationDate == "2025-01-15")
        #expect(desc.umid == "TESTUMID")
        #expect(desc.version == 2)
    }
}

// MARK: - BEXT through iXML

/// A container that keeps BEXT only as iXML's `<BEXT>` and `<LOUDNESS>` elements loses whatever this
/// round trip does.
struct BEXTThroughIXMLTests {
    private func roundTrip(_ bext: BEXTDescription) throws -> BEXTDescription? {
        var description = MetaAudioFileDescription(url: URL(fileURLWithPath: "/tmp/bext.wav"), fileType: .wav)
        description.bextDescription = bext
        return try BEXTDescription(ixmlMetadata: IXMLMetadata(xml: IXMLMetadata(from: description).xml))
    }

    @Test func everyFieldSurvives() throws {
        var bext = BEXTDescription()
        bext.version = 2
        bext.sequenceDescription = " Take 1 <A & B>\r\nsecond line "
        bext.umid = "060A2B340101010501010D4313000000"
        bext.codingHistory = "A=PCM,F=48000,W=24,M=stereo\r\nA=ANALOGUE,T=desk\r\n"
        bext.originator = "Ölé"
        bext.originatorReference = "REF"
        bext.originationDate = "2026-12-29"
        bext.originationTime = "13:59:02"
        bext.timeReferenceLow = 0
        bext.timeReferenceHigh = 3
        bext.loudnessDescription = LoudnessDescription(
            loudnessIntegrated: -23.17, loudnessRange: 7.05, maxTruePeakLevel: -1.23, maxMomentaryLoudness: -18.4, maxShortTermLoudness: -20
        )

        #expect(try roundTrip(bext) == bext)
    }

    enum LoneField: CaseIterable {
        case umid, originatorReference, loudnessRange, version

        var bext: BEXTDescription {
            var bext = BEXTDescription()
            switch self {
            case .umid: bext.umid = "060A2B34"
            case .originatorReference: bext.originatorReference = "REF"
            case .loudnessRange: bext.loudnessDescription.loudnessRange = 4.5
            case .version: bext.version = 1
            }
            return bext
        }
    }

    @Test(arguments: LoneField.allCases)
    func aFieldAloneSurvives(_ field: LoneField) throws {
        #expect(try roundTrip(field.bext) == field.bext)
    }

    /// Another app's loudness is not a BEXT chunk.
    @Test func loudnessWithoutBEXTIsNotOne() throws {
        let ixml = try IXMLMetadata(xml: "<BWFXML><LOUDNESS><LOUDNESS_VALUE>-23</LOUDNESS_VALUE></LOUDNESS></BWFXML>")
        #expect(BEXTDescription(ixmlMetadata: ixml) == nil)
    }

    /// XML cannot hold it, and one in a document leaves the whole chunk unreadable.
    @Test func aControlCharacterDoesNotSpoilTheDocument() throws {
        var bext = BEXTDescription()
        bext.originator = "Rec\u{1}order"
        #expect(try roundTrip(bext)?.originator == "Recorder")
    }
}
