// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation

/// The form a parsed iXML document was once held in, by the XML library used then: a fixed header,
/// tab indentation, sorted attributes, and no comments, CDATA sections or text beside elements.
///
/// Reproduces that library's text exactly, its reading of a declared encoding included.
final class FormerIXMLWriter: NSObject {
    private struct OpenElement {
        let name: String
        var text = ""
        var hasElements = false
    }

    private var output = #"<?xml version="1.0" encoding="utf-8" standalone="no"?>"# + "\n"
    private var open: [OpenElement] = []

    /// Whether `held` is that form of `stored`. An earlier version of it left tabs and carriage
    /// returns unescaped.
    static func matches(_ held: String, stored: String) -> Bool {
        text(of: stored)?.unescapingTabsAndReturns == held.unescapingTabsAndReturns
    }

    /// Nil when `xml` is not well-formed, once each `&` that begins no entity is read as text.
    private static func text(of xml: String) -> String? {
        if let text = parse(xml) { return text }

        let escaped = xml.replacingOccurrences(
            of: #"&(?![A-Za-z_][A-Za-z0-9._-]*;|#[0-9]+;|#x[0-9A-Fa-f]+;)"#,
            with: "&amp;",
            options: .regularExpression
        )

        return escaped == xml ? nil : parse(escaped)
    }

    private static func parse(_ xml: String) -> String? {
        let writer = FormerIXMLWriter()
        let parser = XMLParser(data: Data(xml.utf8))
        parser.delegate = writer
        return parser.parse() ? writer.output : nil
    }

    private var indentation: String {
        String(repeating: "\t", count: open.count)
    }
}

extension FormerIXMLWriter: XMLParserDelegate {
    func parser(
        _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
        qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
    ) {
        if let parent = open.last {
            output += parent.hasElements ? "\n" : ">\n"
            open[open.count - 1].hasElements = true
        }

        output += "\(indentation)<\(elementName)"

        for (key, value) in attributeDict.sorted(by: { $0.key < $1.key }) {
            output += " \(key)=\"\(value.escaped)\""
        }

        open.append(OpenElement(name: elementName))
    }

    /// CDATA arrives here too, since no callback of its own is implemented.
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard !open.isEmpty else { return }
        open[open.count - 1].text += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        guard let element = open.popLast() else { return }

        if element.hasElements {
            output += "\n\(indentation)</\(element.name)>"
        } else if element.text.isEmpty {
            output += " />"
        } else {
            output += ">\(element.text.escaped)</\(element.name)>"
        }
    }
}

extension String {
    fileprivate var escaped: String {
        [("&", "&amp;"), ("<", "&lt;"), (">", "&gt;"), ("'", "&apos;"), ("\"", "&quot;"), ("\n", "&#10;"), ("\r", "&#13;"), ("\t", "&#9;")]
            .reduce(self) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .literal) }
    }

    fileprivate var unescapingTabsAndReturns: String {
        replacingOccurrences(of: "&#9;", with: "\t", options: .literal)
            .replacingOccurrences(of: "&#13;", with: "\r", options: .literal)
    }
}
