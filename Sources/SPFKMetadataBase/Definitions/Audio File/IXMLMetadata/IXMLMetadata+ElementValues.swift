// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import AEXML
import Foundation
import SPFKBase

extension IXMLMetadata {
    /// The text of every element without children in the parsed document, by path from `BWFXML`
    /// (`BWFXML/USER/FXNAME`). A repeated sibling is numbered from 1: `BWFXML/TRACK_LIST/TRACK[2]/NAME`.
    public var elementValues: [String: String] {
        guard let document = try? Self.document(xml: source),
              let root = Self.bwfxmlRoot(of: document)
        else { return [:] }

        var values: [String: String] = [:]
        Self.collect(root, path: root.name, into: &values)
        return values
    }

    /// The `BWFXML` element, as the document's root or a child of it.
    static func bwfxmlRoot(of document: AEXMLDocument) -> AEXMLElement? {
        let root = document.root.name == IXMLElement.bwfxml.rawValue ? document.root : document.root[IXMLElement.bwfxml.rawValue]
        return root.error == nil ? root : nil
    }

    /// Each child with its path segment: its name, numbered from 1 when a sibling shares it.
    static func pathSegments(of element: AEXMLElement) -> [(segment: String, child: AEXMLElement)] {
        let counts = Dictionary(element.children.map { ($0.name, 1) }, uniquingKeysWith: +)
        var seen: [String: Int] = [:]

        return element.children.map { child in
            let n = (seen[child.name] ?? 0) + 1
            seen[child.name] = n
            return ((counts[child.name] ?? 0) > 1 ? "\(child.name)[\(n)]" : child.name, child)
        }
    }

    private static func collect(_ element: AEXMLElement, path: String, into values: inout [String: String]) {
        guard element.children.isNotEmpty else {
            values[path] = element.value ?? ""
            return
        }

        for (segment, child) in pathSegments(of: element) {
            collect(child, path: "\(path)/\(segment)", into: &values)
        }
    }
}
