// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

@preconcurrency import AEXML
import Foundation
import SPFKBase

extension IXMLMetadata {
    /// The text of every element without children in the parsed document, by path from `BWFXML`
    /// (`BWFXML/USER/FXNAME`). A repeated sibling is numbered from 1: `BWFXML/TRACK_LIST/TRACK[2]/NAME`.
    public var elementValues: [String: String] {
        let root = document.root.name == IXMLElement.bwfxml.rawValue ? document.root : document.root[IXMLElement.bwfxml.rawValue]
        guard root.error == nil else { return [:] }

        var values: [String: String] = [:]
        Self.collect(root, path: root.name, into: &values)
        return values
    }

    private static func collect(_ element: AEXMLElement, path: String, into values: inout [String: String]) {
        guard element.children.isNotEmpty else {
            values[path] = element.value ?? ""
            return
        }

        let counts = Dictionary(element.children.map { ($0.name, 1) }, uniquingKeysWith: +)
        var seen: [String: Int] = [:]

        for child in element.children {
            let n = (seen[child.name] ?? 0) + 1
            seen[child.name] = n
            let name = (counts[child.name] ?? 0) > 1 ? "\(child.name)[\(n)]" : child.name
            collect(child, path: "\(path)/\(name)", into: &values)
        }
    }
}
