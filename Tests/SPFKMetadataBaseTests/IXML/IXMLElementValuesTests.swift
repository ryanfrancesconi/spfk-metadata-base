// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKMetadataBase
import Testing

/// Every leaf element of a document by path, so two documents can be compared element by element.
@Suite
struct IXMLElementValuesTests {
    @Test func leavesAreKeyedByPathAndRepeatedSiblingsNumbered() throws {
        let xml = """
        <BWFXML><PROJECT>Film</PROJECT><USER><FXNAME>Door</FXNAME></USER>\
        <TRACK_LIST><TRACK><NAME>Boom</NAME></TRACK><TRACK><NAME>Lav</NAME></TRACK></TRACK_LIST>\
        <VENDOR><EMPTY/></VENDOR></BWFXML>
        """

        let values = try IXMLMetadata(xml: xml).elementValues
        #expect(values == [
            "BWFXML/PROJECT": "Film",
            "BWFXML/USER/FXNAME": "Door",
            "BWFXML/TRACK_LIST/TRACK[1]/NAME": "Boom",
            "BWFXML/TRACK_LIST/TRACK[2]/NAME": "Lav",
            "BWFXML/VENDOR/EMPTY": "",
        ])
    }
}
