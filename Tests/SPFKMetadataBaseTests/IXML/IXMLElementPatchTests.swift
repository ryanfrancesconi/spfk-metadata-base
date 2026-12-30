// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKMetadataBase
import Testing

/// Named element changes applied to an iXML document change only what they name.
@Suite
struct IXMLElementPatchTests {
    static let twoTracks = """
    <BWFXML><PROJECT>Film</PROJECT>\
    <TRACK_LIST><TRACK_COUNT>2</TRACK_COUNT><TRACK><NAME>Boom</NAME></TRACK><TRACK><NAME>Lav</NAME></TRACK></TRACK_LIST>\
    <VENDOR><MAKER>Acme</MAKER><BUILD><NUMBER>7</NUMBER></BUILD></VENDOR></BWFXML>
    """

    func values(_ xml: String) throws -> [String: String] {
        try IXMLMetadata(xml: xml).elementValues
    }

    /// The paths whose values differ between the two documents, those present in only one included.
    func changedPaths(_ before: String, _ after: String) throws -> Set<String> {
        let old = try values(before)
        let new = try values(after)
        return Set(old.keys).union(new.keys).filter { old[$0] != new[$0] }
    }

    func refusals(_ xml: String, _ patch: IXMLElementPatch) -> [IXMLElementPatch.Refusal] {
        do {
            _ = try patch.applied(to: xml)
            return []
        } catch {
            return error.refusals
        }
    }

    @Test func aTrackNameSetChangesOnlyThatPath() throws {
        let patched = try IXMLElementPatch(set: ["BWFXML/TRACK_LIST/TRACK[2]/NAME": "Boom 2"]).applied(to: Self.twoTracks)

        #expect(try changedPaths(Self.twoTracks, patched) == ["BWFXML/TRACK_LIST/TRACK[2]/NAME"])
        #expect(try values(patched)["BWFXML/TRACK_LIST/TRACK[2]/NAME"] == "Boom 2")
    }

    @Test func aMissingLeafIsCreatedWithItsMissingAncestors() throws {
        let patched = try IXMLElementPatch(set: [
            "BWFXML/USER/FXNAME": "Door",
            "BWFXML/USER/CATEGORY": "DOORS",
        ]).applied(to: Self.twoTracks)

        #expect(try changedPaths(Self.twoTracks, patched) == ["BWFXML/USER/FXNAME", "BWFXML/USER/CATEGORY"])
    }

    @Test func aNumberedElementThatDoesNotExistIsRefused() {
        #expect(refusals(Self.twoTracks, IXMLElementPatch(set: ["BWFXML/TRACK_LIST/TRACK[3]/NAME": "Plant"])) == [
            .init(path: "BWFXML/TRACK_LIST/TRACK[3]/NAME", reason: "no such element; a patch never creates a numbered element"),
        ])
    }

    @Test func removingAnElementDropsItsSubtree() throws {
        let patched = try IXMLElementPatch(remove: ["BWFXML/VENDOR", "BWFXML/ABSENT"]).applied(to: Self.twoTracks)

        #expect(try changedPaths(Self.twoTracks, patched) == ["BWFXML/VENDOR/MAKER", "BWFXML/VENDOR/BUILD/NUMBER"])
        #expect(!patched.contains("VENDOR"))
    }

    /// Every path resolves against the document as given, so a removal does not renumber a set.
    @Test func pathsResolveBeforeAnyChange() throws {
        let patched = try IXMLElementPatch(
            set: ["BWFXML/TRACK_LIST/TRACK[2]/NAME": "Lav 2"],
            remove: ["BWFXML/TRACK_LIST/TRACK[1]"]
        ).applied(to: Self.twoTracks)

        #expect(try values(patched)["BWFXML/TRACK_LIST/TRACK/NAME"] == "Lav 2")
    }

    @Test func aValueKeepsAmpersandsBracketsAndEdgeSpaces() throws {
        let value = "  Tom & Jerry <take 2>  "
        let patched = try IXMLElementPatch(set: ["BWFXML/NOTE": value]).applied(to: Self.twoTracks)

        #expect(try values(patched)["BWFXML/NOTE"] == value)
    }

    @Test func refusedChanges() {
        let refused = refusals(Self.twoTracks, IXMLElementPatch(
            set: [
                "BWFXML/PROJECT": "",
                "BWFXML/VENDOR": "x",
                "BWFXML/TRACK_LIST/TRACK/NAME": "x",
                "BWFXML/TRACK_LIST/TRACK_COUNT/SUB": "x",
                "BWFXML/USER/BAD NAME": "x",
                "USER/FXNAME": "x",
                "BWFXML/VENDOR/MAKER": "x",
            ],
            remove: ["BWFXML/VENDOR"]
        ))

        #expect(Dictionary(uniqueKeysWithValues: refused.map { ($0.path, $0.reason) }) == [
            "BWFXML/PROJECT": "empty; use remove to remove it",
            "BWFXML/VENDOR": "both set and removed",
            "BWFXML/VENDOR/MAKER": "both set and removed",
            "BWFXML/TRACK_LIST/TRACK/NAME": "TRACK is repeated; number it TRACK[n]",
            "BWFXML/TRACK_LIST/TRACK_COUNT/SUB": "TRACK_COUNT holds text, so it can't take child elements",
            "BWFXML/USER/BAD NAME": "not an element name",
            "USER/FXNAME": "not a path from BWFXML",
        ])

        #expect(refusals(Self.twoTracks, IXMLElementPatch(remove: ["BWFXML"])) == [.init(path: "BWFXML", reason: "BWFXML can't be removed")])
    }

    @Test func anElementWithChildrenIsRefused() {
        #expect(refusals(Self.twoTracks, IXMLElementPatch(set: ["BWFXML/TRACK_LIST": "x"])) == [
            .init(path: "BWFXML/TRACK_LIST", reason: "has child elements; set its leaves"),
        ])
    }

    @Test func anEmptyDocumentStartsANewOne() throws {
        let patched = try IXMLElementPatch(set: ["BWFXML/USER/FXNAME": "Door"]).applied(to: "")
        #expect(try values(patched) == ["BWFXML/USER/FXNAME": "Door"])
    }

    @Test func aPatchChangingNothingReturnsTheDocumentAsGiven() throws {
        let xml = "<BWFXML><!-- kept --><PROJECT>Film</PROJECT></BWFXML>"
        #expect(try IXMLElementPatch(remove: ["BWFXML/ABSENT"]).applied(to: xml) == xml)
    }

    private let laidOut = """
    <BWFXML>
      <!-- Recorder 7 -->
      <PROJECT>Film</PROJECT>
      <NOTE><![CDATA[a < b]]></NOTE>
      <VENDOR>
         <MAKER>Acme</MAKER>
         <BUILD><NUMBER>7</NUMBER></BUILD>
      </VENDOR>
    </BWFXML>
    """

    @Test func aPatchChangesNothingElse() throws {
        let patched = try IXMLElementPatch(set: ["BWFXML/PROJECT": "Series"]).applied(to: laidOut)
        #expect(patched == laidOut.replacingOccurrences(of: "Film", with: "Series"))
    }

    @Test func settingAValueToItselfReturnsTheDocumentAsGiven() throws {
        let xml = laidOut + "\r\n"
        #expect(try IXMLElementPatch(set: ["BWFXML/NOTE": "a < b"]).applied(to: xml) == xml)
    }

    /// The set adds an element beside the one removed, which may not move the removal.
    @Test func aSetAndARemovalUnderOneParent() throws {
        let patched = try IXMLElementPatch(
            set: ["BWFXML/VENDOR/BUILD/NUMBER": "8", "BWFXML/VENDOR/MODEL": "X"],
            remove: ["BWFXML/VENDOR/MAKER"]
        ).applied(to: laidOut)

        #expect(patched == laidOut
            .replacingOccurrences(of: "     <MAKER>Acme</MAKER>\n", with: "")
            .replacingOccurrences(of: "7</NUMBER></BUILD>", with: "8</NUMBER></BUILD>\n     <MODEL>X</MODEL>"))
    }

    @Test(arguments: [["BWFXML/VENDOR/BUILD", "BWFXML/VENDOR"], ["BWFXML/VENDOR", "BWFXML/VENDOR/BUILD/NUMBER", "BWFXML/VENDOR/BUILD"]])
    func aRemovalInsideAnother(paths: [String]) throws {
        let patched = try IXMLElementPatch(remove: paths).applied(to: laidOut)
        #expect(try values(patched) == ["BWFXML/PROJECT": "Film", "BWFXML/NOTE": "a < b"])
    }
}
