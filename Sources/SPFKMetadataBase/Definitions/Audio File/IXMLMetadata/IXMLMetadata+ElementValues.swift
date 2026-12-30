// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKBase
import SPFKXML

extension IXMLMetadata {
    /// The text of every element without children in the parsed document, by path from `BWFXML`
    /// (`BWFXML/USER/FXNAME`). A repeated sibling is numbered from 1: `BWFXML/TRACK_LIST/TRACK[2]/NAME`.
    public var elementValues: [String: String] {
        guard let document = try? Self.document(xml: source),
              let path = Self.bwfxmlPath(in: document.root)
        else { return [:] }

        let root = document.root[path]
        var values: [String: String] = [:]
        Self.collect(root, path: root.name, into: &values)
        return values
    }

    /// The `BWFXML` element, as `root` itself or a child of it.
    static func bwfxmlPath(in root: MarkupElement) -> IndexPath? {
        guard root.name != IXMLElement.bwfxml.rawValue else { return [] }
        return root.indices(named: IXMLElement.bwfxml.rawValue).first.map { [$0] }
    }

    /// Each child element with its position in `children` and its path segment: its name, numbered
    /// from 1 when a sibling shares it.
    static func pathSegments(of element: MarkupElement) -> [(segment: String, index: Int, child: MarkupElement)] {
        let children = element.children.enumerated().compactMap { index, node in
            if case let .element(child) = node { (index, child) } else { nil }
        }
        let counts = Dictionary(children.map { ($0.1.name, 1) }, uniquingKeysWith: +)
        var seen: [String: Int] = [:]

        return children.map { index, child in
            let n = (seen[child.name] ?? 0) + 1
            seen[child.name] = n
            return ((counts[child.name] ?? 0) > 1 ? "\(child.name)[\(n)]" : child.name, index, child)
        }
    }

    private static func collect(_ element: MarkupElement, path: String, into values: inout [String: String]) {
        guard element.hasElements else {
            values[path] = element.text ?? ""
            return
        }

        for (segment, _, child) in pathSegments(of: element) {
            collect(child, path: "\(path)/\(segment)", into: &values)
        }
    }
}
