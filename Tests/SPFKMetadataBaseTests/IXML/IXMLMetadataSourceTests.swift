// Copyright Ryan Francesconi. All Rights Reserved.

import Foundation
import Testing

@testable import SPFKMetadataBase

/// An iXML document nothing modeled changed in is handed back as it was read, and an edit changes
/// nothing else in it.
struct IXMLMetadataSourceTests {
    /// A comment, a CDATA section and a trailing line break: what the old re-serialization lost.
    private let chunk = """
    <?xml version="1.0" encoding="UTF-8"?>
    <BWFXML>
    <!-- Written by another recorder -->
    <PROJECT>Before</PROJECT>
    <USER><![CDATA[Scene 12 <take 3>]]></USER>
    </BWFXML>\r\n
    """

    private static let oldHeader = "<?xml version=\"1.0\" encoding=\"utf-8\" standalone=\"no\"?>\n"

    /// `chunk` as a library row held it before a parse kept the chunk's own text.
    private let oldForm = oldHeader
        + "<BWFXML>\n\t<PROJECT>Before</PROJECT>\n\t<USER>Scene 12 &lt;take 3&gt;</USER>\n</BWFXML>"

    /// Comments, CDATA sections and an indentation no writer of ours uses, at every level.
    private let laidOut = """
    <?xml version="1.0" encoding="UTF-8"?>
    <BWFXML>
      <!-- Recorder 7 -->
      <PROJECT>Before</PROJECT>
      <NOTE><![CDATA[a < b & c]]></NOTE>
      <CIRCLED/>

        <USER>
           <!-- vendor -->
           <TRACKTITLE>Old title</TRACKTITLE>
           <CATEGORY>OLDCAT</CATEGORY>
           <SUBCATEGORY>OLDSUB</SUBCATEGORY>
           <CATID>OLDId</CATID>
           <CATEGORYFULL>OLDCAT-OLDSUB</CATEGORYFULL>
           <NOTES><![CDATA[x & y]]></NOTES>
         </USER>
      <ASWG> <!-- aswg --> <songTitle>Old song</songTitle><vendor><![CDATA[<v>]]></vendor> </ASWG>
      <LOCATION/>
    </BWFXML>
    """

    @Test func uneditedDocumentIsReturnedAsRead() throws {
        #expect(try IXMLMetadata(xml: chunk).xml == chunk)
    }

    @Test func fieldSetToItsOwnValueIsReturnedAsRead() throws {
        var ixml = try IXMLMetadata(xml: chunk)
        ixml.project = "Before"
        #expect(ixml.xml == chunk)
    }

    @Test func editedDocumentIsRendered() throws {
        var ixml = try IXMLMetadata(xml: chunk)
        ixml.project = "After"

        let edited = ixml.xml
        #expect(edited != chunk)
        #expect(try IXMLMetadata(xml: edited).project == "After")
        #expect(try IXMLMetadata(xml: edited).userContent == IXMLMetadata(xml: chunk).userContent)
    }

    @Test func aFieldEditChangesNothingElse() throws {
        var ixml = try IXMLMetadata(xml: laidOut)
        ixml.project = "After"
        #expect(ixml.xml == laidOut.replacingOccurrences(of: "Before", with: "After"))
    }

    @Test func aUserFieldEditChangesNothingElse() throws {
        var ixml = try IXMLMetadata(xml: laidOut)
        var fields = try #require(ixml.userFields)
        fields.trackTitle = "New title"
        ixml.setUserFields(fields)
        #expect(ixml.xml == laidOut.replacingOccurrences(of: "Old title", with: "New title"))
    }

    @Test func aUCSEditChangesNothingElse() throws {
        var ixml = try IXMLMetadata(xml: laidOut)
        ixml.setUCSFields(UCSUserFields(category: "NEWCAT", subCategory: "NEWSUB", catID: "NEWId"))
        #expect(ixml.xml == laidOut.replacingOccurrences(of: "OLD", with: "NEW"))
    }

    @Test func anASWGEditChangesNothingElse() throws {
        var ixml = try IXMLMetadata(xml: laidOut)
        var fields = try #require(ixml.aswgFields)
        fields.songTitle = "New song"
        ixml.setASWGFields(fields)
        #expect(ixml.xml == laidOut.replacingOccurrences(of: "Old song", with: "New song"))
    }

    /// USER text and comments, which ``IXMLMetadata/userContent`` leaves out, stay when a field is added.
    @Test func addedContainerElementsTakeTheDocumentsIndentation() throws {
        let xml = "<BWFXML>\n  <SCENE>1</SCENE>\n  <USER>\n    <!-- vendor -->\n  </USER>\n</BWFXML>"
        var ixml = try IXMLMetadata(xml: xml)
        ixml.setUCSFields(UCSUserFields(catID: "AMBForst"))
        ixml.locationGPS = "1,2"

        #expect(ixml.xml == """
        <BWFXML>
          <SCENE>1</SCENE>
          <USER>
            <!-- vendor -->
            <CATID>AMBForst</CATID>
          </USER>
          <LOCATION>
            <GPS>1,2</GPS>
          </LOCATION>
        </BWFXML>
        """)
    }

    @Test func anEmptiedContainerIsRemovedUnlessItHoldsAComment() throws {
        var ixml = try IXMLMetadata(xml: "<BWFXML><SPEED><FILE_SAMPLE_RATE>48000</FILE_SAMPLE_RATE></SPEED><LOCATION><!-- roof --><GPS>1,2</GPS></LOCATION></BWFXML>")
        ixml.fileSampleRate = nil
        ixml.locationGPS = nil
        #expect(ixml.xml == "<BWFXML><LOCATION><!-- roof --></LOCATION></BWFXML>")
    }

    /// Each pair holds the same values, so a row holding one is not changed against the other.
    @Test(arguments: [
        ("<BWFXML><NOTE>a &lt; b</NOTE></BWFXML>", "<?xml version=\"1.0\"?><BWFXML>\n\t<!-- c --><NOTE><![CDATA[a < b]]></NOTE>\n</BWFXML>"),
        ("<BWFXML><X>1</X></BWFXML>", "<BWFXML><X>1</X><NOTE></NOTE><SPEED/><LOCATION><!-- c --></LOCATION></BWFXML>"),
        ("<BWFXML><V><X>1</X></V></BWFXML>", "<BWFXML><V>beside<X>1</X></V></BWFXML>"),
        ("<BWFXML><TRACK_LIST><TRACK_COUNT>1</TRACK_COUNT><TRACK><NAME>A</NAME></TRACK></TRACK_LIST></BWFXML>",
         "<BWFXML><TRACK_LIST><TRACK_COUNT>9</TRACK_COUNT><TRACK><NAME>A</NAME></TRACK></TRACK_LIST></BWFXML>"),
    ])
    func documentsHoldingTheSameValuesAreEqual(one: String, other: String) throws {
        #expect(try IXMLMetadata(xml: one) == IXMLMetadata(xml: other))
    }

    @Test func whitespaceIsAValue() throws {
        #expect(try IXMLMetadata(xml: "<BWFXML><X> </X></BWFXML>") != IXMLMetadata(xml: "<BWFXML><X>  </X></BWFXML>"))
    }

    @Test func uneditedTextMatchesExactly() {
        #expect(IXMLMetadata.isUnedited(chunk, stored: chunk))
        #expect(IXMLMetadata.isUnedited(nil, stored: nil))
        #expect(IXMLMetadata.isUnedited("", stored: nil))
        #expect(!IXMLMetadata.isUnedited(nil, stored: chunk))
        #expect(!IXMLMetadata.isUnedited(chunk.replacingOccurrences(of: "Before", with: "After"), stored: chunk))
    }

    @Test func commentOrWhitespaceEditIsAnEdit() {
        #expect(!IXMLMetadata.isUnedited(chunk.replacingOccurrences(of: "<!-- Written by another recorder -->\n", with: ""), stored: chunk))
        #expect(!IXMLMetadata.isUnedited(chunk.replacingOccurrences(of: "\r\n", with: ""), stored: chunk))
    }

    @Test func reserializedFormOfTheStoredTextIsUnedited() throws {
        #expect(IXMLMetadata.isUnedited(oldForm, stored: chunk))
        #expect(try IXMLMetadata(xml: chunk) == IXMLMetadata(xml: oldForm))
    }

    /// Captured from the XML library that wrote these rows, version 4.8.0.
    @Test(arguments: [
        (
            "<?xml version=\"1.0\"?><!-- before --><?pi before?><BWFXML z=\"1\" a=\"x &amp; &quot;y&quot; 'z' &lt;&#10;&#9;&#13;\"><EMPTY/><EMPTY2></EMPTY2><SPACE> </SPACE><NOTE>a &amp; b &lt;c&gt; 'd' \"e\"\nf\tg&#13;h</NOTE><MIX>dropped<B>kept</B>dropped<?pi inner?></MIX><SPLIT>one<!-- c -->two<![CDATA[ & three]]></SPLIT><ONLY><!-- c --></ONLY><NEST><DEEP><LEAF k=\"v\">x</LEAF></DEEP></NEST></BWFXML><!-- after -->",
            "<BWFXML a=\"x &amp; &quot;y&quot; &apos;z&apos; &lt;&#10;&#9;&#13;\" z=\"1\">\n\t<EMPTY />\n\t<EMPTY2 />\n\t<SPACE> </SPACE>\n\t<NOTE>a &amp; b &lt;c&gt; &apos;d&apos; &quot;e&quot;&#10;f&#9;g&#13;h</NOTE>\n\t<MIX>\n\t\t<B>kept</B>\n\t</MIX>\n\t<SPLIT>onetwo &amp; three</SPLIT>\n\t<ONLY />\n\t<NEST>\n\t\t<DEEP>\n\t\t\t<LEAF k=\"v\">x</LEAF>\n\t\t</DEEP>\n\t</NEST>\n</BWFXML>"
        ),
        ("<BWFXML></BWFXML>", "<BWFXML />"),
        (
            "<BWFXML><NOTE>Arcs & Zaps</NOTE><RAW><![CDATA[a & b]]></RAW></BWFXML>",
            "<BWFXML>\n\t<NOTE>Arcs &amp; Zaps</NOTE>\n\t<RAW>a &amp;amp; b</RAW>\n</BWFXML>"
        ),
        (
            "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><BWFXML><NOTE>Caf\u{E9}</NOTE></BWFXML>",
            "<BWFXML>\n\t<NOTE>Caf\u{C3}\u{A9}</NOTE>\n</BWFXML>"
        ),
    ])
    func olderRowsAreUnedited(stored: String, oldForm: String) {
        #expect(IXMLMetadata.isUnedited(Self.oldHeader + oldForm, stored: stored))
    }

    /// All but the first come back in another form: sorted attributes and `<X/>`, a CDATA section as
    /// plain text, less whitespace after text beside elements.
    @Test(arguments: [
        "<BWFXML>\n<PROJECT>Before</PROJECT>\n</BWFXML>\r\n",
        "<?xml version=\"1.0\"?><BWFXML b=\"1\" a=\"2\"><!-- c --><PROJECT>Before</PROJECT><X></X></BWFXML>\n",
        "<BWFXML>\n<PROJECT><![CDATA[Before]]></PROJECT>\n</BWFXML>",
    ])
    func aFieldEditedAndSetBackIsUnedited(stored: String) throws {
        var ixml = try IXMLMetadata(xml: stored)
        ixml.project = "After"
        ixml = try IXMLMetadata(xml: ixml.xml)
        ixml.project = "Before"

        #expect(IXMLMetadata.isUnedited(ixml.xml, stored: stored))
    }

    /// An added element goes after the text, and removing it takes the whitespace before it.
    @Test func aFieldAddedAndRemovedBesideTextIsUnedited() throws {
        let stored = "<BWFXML>\n\t<NOTE>2</NOTE>beside\n\t</BWFXML>"
        var ixml = try IXMLMetadata(xml: stored)
        ixml.project = "Added"
        ixml = try IXMLMetadata(xml: ixml.xml)
        ixml.project = nil

        #expect(IXMLMetadata.isUnedited(ixml.xml, stored: stored))
        #expect(!IXMLMetadata.isUnedited(ixml.xml.replacingOccurrences(of: "beside", with: "other"), stored: stored))
    }

    /// Library rows re-serialized before that library's 4.8 hold tabs and carriage returns unescaped.
    @Test(arguments: ["\t", "\r"])
    func reserializedFormWithUnescapedWhitespaceIsUnedited(character: String) throws {
        let stored = "<BWFXML><!-- c --><NOTE>a&#\(character.unicodeScalars.first?.value ?? 0);b</NOTE></BWFXML>"
        let held = "<?xml version=\"1.0\" encoding=\"utf-8\" standalone=\"no\"?>\n<BWFXML>\n\t<NOTE>a\(character)b</NOTE>\n</BWFXML>"

        #expect(IXMLMetadata.isUnedited(held, stored: stored))
        #expect(!IXMLMetadata.isUnedited(held.replacingOccurrences(of: "b</NOTE>", with: "c</NOTE>"), stored: stored))
    }

    @Test func unparseableStoredTextMatchesOnlyExactly() {
        let malformed = "<BWFXML><PROJECT>Before</PROJECT>"
        #expect(IXMLMetadata.isUnedited(malformed, stored: malformed))
        #expect(!IXMLMetadata.isUnedited(malformed + " ", stored: malformed))
    }

    /// Validating the raw text indents it, which changes no value, so a save leaves the chunk alone.
    @Test func indentedTextIsUnedited() throws {
        for stored in [chunk, "<BWFXML><NOTE><![CDATA[a & b]]></NOTE><!-- c --><LOCATION><LOCATION_GPS>1,2</LOCATION_GPS></LOCATION></BWFXML>\r\n"] {
            let indented = try IXMLMetadata.document(xml: stored).prettyPrinted
            try #require(indented != stored)
            #expect(IXMLMetadata.isUnedited(indented, stored: stored))

            #expect(!IXMLMetadata.isUnedited(indented.replacingOccurrences(of: "<!--", with: "<!-- new"), stored: stored))

            var ixml = try IXMLMetadata(xml: indented)
            let note = ixml.note
            ixml.note = "Changed"
            #expect(!IXMLMetadata.isUnedited(ixml.xml, stored: stored))

            ixml = try IXMLMetadata(xml: ixml.xml)
            ixml.note = note
            #expect(IXMLMetadata.isUnedited(ixml.xml, stored: stored))
        }
    }
}
