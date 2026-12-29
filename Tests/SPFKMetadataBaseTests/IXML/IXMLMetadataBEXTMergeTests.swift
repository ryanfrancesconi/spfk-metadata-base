// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKAudioBase
import SPFKBase
import Testing

@testable import SPFKMetadataBase

/// A file whose BEXT is iXML's `<BEXT>` element keeps both edits in one document.
struct IXMLMetadataBEXTMergeTests {
    private static let xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <BWFXML><SCENE>12</SCENE><!-- kept --><BEXT><BWF_VERSION>1</BWF_VERSION><BWF_ORIGINATOR>Recorder</BWF_ORIGINATOR>\
    <BWF_UMID>0000</BWF_UMID><BWF_TIME_REFERENCE_LOW>48000</BWF_TIME_REFERENCE_LOW><BWF_TIME_REFERENCE_HIGH>0</BWF_TIME_REFERENCE_HIGH>\
    <VENDOR>Unmodeled</VENDOR></BEXT><LOUDNESS><LOUDNESS_VALUE>-23.456</LOUDNESS_VALUE><VENDOR>Unmodeled</VENDOR></LOUDNESS></BWFXML>
    """

    private func stored(_ xml: String = xml) throws -> BEXTDescription {
        try #require(BEXTDescription(ixmlMetadata: IXMLMetadata(xml: xml)))
    }

    private func values(_ xml: String?) throws -> [String: String] {
        try IXMLMetadata(xml: #require(xml)).elementValues
    }

    /// Comments included: a save of another component must not re-serialize the chunk.
    @Test func anUneditedBEXTLeavesTheTextAlone() throws {
        let bext = try stored()
        #expect(try IXMLMetadata.merging(bext, stored: bext, into: Self.xml) == Self.xml)
        #expect(try IXMLMetadata.merging(bext.validated(), stored: bext, into: Self.xml) == Self.xml)
        #expect(try IXMLMetadata.merging(nil, stored: nil, into: nil) == nil)
        #expect(try IXMLMetadata.merging(nil, stored: nil, into: "not xml") == "not xml")
    }

    @Test func anEditChangesItsElementsAlone() throws {
        var bext = try stored()
        bext.originator = nil
        bext.sequenceDescription = "Line one\r\nLine two & more"
        bext.timeReferenceLow = 96000

        var expected = try values(Self.xml)
        expected["BWFXML/BEXT/BWF_ORIGINATOR"] = nil
        expected["BWFXML/BEXT/BWF_DESCRIPTION"] = "Line one\r\nLine two & more"
        expected["BWFXML/BEXT/BWF_TIME_REFERENCE_LOW"] = "96000"

        #expect(try values(IXMLMetadata.merging(bext, stored: stored(), into: Self.xml)) == expected)
    }

    @Test func loudnessChangesOnlyWithTheBEXTs() throws {
        var bext = try stored()
        bext.loudnessDescription.loudnessIntegrated = -14
        bext.loudnessDescription.loudnessRange = 5

        let edited = try values(IXMLMetadata.merging(bext, stored: stored(), into: Self.xml))
        #expect(edited["BWFXML/LOUDNESS/LOUDNESS_VALUE"] == "-14.00")
        #expect(edited["BWFXML/LOUDNESS/LOUDNESS_RANGE"] == "5.00")
        #expect(edited["BWFXML/LOUDNESS/VENDOR"] == "Unmodeled")

        // An edit made in the iXML, which the BEXT was not part of.
        let ixmlEdit = Self.xml.replacingOccurrences(of: "-23.456", with: "-16.00")
        #expect(try IXMLMetadata.merging(stored(), stored: stored(), into: ixmlEdit) == ixmlEdit)

        // A first BEXT, made without loudness, in a document that has some.
        let withoutBEXT = try #require(try IXMLMetadata.merging(nil, stored: stored(), into: Self.xml))
        let first = try values(IXMLMetadata.merging(BEXTDescription(), stored: nil, into: withoutBEXT))
        #expect(first["BWFXML/LOUDNESS/LOUDNESS_VALUE"] == "-23.456")
    }

    @Test func aClearedBEXTTakesItsElementAlone() throws {
        let expected = try values(Self.xml).filter { !$0.key.hasPrefix("BWFXML/BEXT/") }
        #expect(try values(IXMLMetadata.merging(nil, stored: stored(), into: Self.xml)) == expected)

        // A file that had none, given a document that holds one.
        #expect(try IXMLMetadata.merging(nil, stored: nil, into: Self.xml) == Self.xml)
    }

    /// iXML cleared or replaced by a document without the element does not take the BEXT with it.
    @Test(arguments: [nil, "", "<BWFXML><SCENE>13</SCENE></BWFXML>"])
    func theBEXTSurvivesADocumentWithoutIt(_ xml: String?) throws {
        let bext = try stored()
        let merged = try #require(try IXMLMetadata.merging(bext, stored: bext, into: xml))
        #expect(try stored(merged).validated().originator == "Recorder")
        #expect(try stored(merged).timeReference == 48000)
        #expect(try stored(merged).loudnessDescription.loudnessIntegrated == -23.46)
        #expect(merged.contains("<SCENE>13</SCENE>") == (xml?.isEmpty == false))
    }

    @Test func aDocumentThatDoesNotParseIsRefused() throws {
        let bext = try stored()
        #expect(throws: IXMLElementPatch.Failure.self) { try IXMLMetadata.merging(bext, stored: bext, into: "not xml") }
    }
}
