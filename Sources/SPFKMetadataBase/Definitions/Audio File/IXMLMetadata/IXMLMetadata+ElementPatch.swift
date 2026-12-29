// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

@preconcurrency import AEXML
import Foundation
import SPFKBase

/// Named element changes applied to an iXML document, by ``IXMLMetadata/elementValues`` paths.
///
/// Every path resolves against the document as given, before any change. A set may create a missing
/// leaf and its missing ancestors, but never an indexed element (`TRACK[3]` when there are two).
public struct IXMLElementPatch: Sendable {
    public struct Refusal: Sendable, Hashable {
        public let path: String
        public let reason: String

        public init(path: String, reason: String) {
            self.path = path
            self.reason = reason
        }
    }

    public struct Failure: Error, Sendable {
        public let refusals: [Refusal]
    }

    /// Leaf text by path.
    public var set: [String: String]

    /// Elements to remove with their subtrees. An absent path is a no-op.
    public var remove: [String]

    public init(set: [String: String] = [:], remove: [String] = []) {
        self.set = set
        self.remove = remove
    }

    /// The patched document, serialized; `xml` itself when nothing changes. `""` is a new document.
    ///
    /// Any change re-serializes the whole document, which drops comments and CDATA.
    public func applied(to xml: String) throws(Failure) -> String {
        let document: AEXMLDocument

        if xml.trimmed.isEmpty {
            document = AEXMLDocument()
            document.addChild(name: IXMLElement.bwfxml.rawValue)
        } else {
            do {
                document = try IXMLMetadata.document(xml: xml)
            } catch {
                throw Failure(refusals: [Refusal(path: IXMLElement.bwfxml.rawValue, reason: "the document is not well-formed XML: \(error.localizedDescription)")])
            }
        }

        guard let root = IXMLMetadata.bwfxmlRoot(of: document) else {
            throw Failure(refusals: [Refusal(path: IXMLElement.bwfxml.rawValue, reason: "the document has no BWFXML element")])
        }

        var refusals: [Refusal] = []
        var sets: [(Target, String)] = []
        var removals: [AEXMLElement] = []

        for (path, value) in set.sorted(by: { $0.key < $1.key }) {
            do throws(Refused) {
                if remove.contains(where: { path == $0 || path.hasPrefix("\($0)/") }) { throw Refused("both set and removed") }
                if let parent = set.keys.first(where: { path.hasPrefix("\($0)/") }) { throw Refused("its ancestor \(parent) is also set") }
                guard value.isNotEmpty else { throw Refused("empty; use remove to remove it") }

                let target = try Self.resolve(path, root: root)
                try target.checkSettable()
                sets.append((target, value))
            } catch {
                refusals.append(Refusal(path: path, reason: error.reason))
            }
        }

        for path in remove {
            do throws(Refused) {
                guard case let .existing(element) = try Self.resolve(path, root: root) else { continue }
                guard element !== root else { throw Refused("BWFXML can't be removed") }
                removals.append(element)
            } catch {
                refusals.append(Refusal(path: path, reason: error.reason))
            }
        }

        guard refusals.isEmpty else { throw Failure(refusals: refusals) }
        guard sets.isNotEmpty || removals.isNotEmpty else { return xml }

        for (target, value) in sets {
            target.element().value = value
        }

        for element in removals {
            element.removeFromParent()
        }

        return document.serialized
    }
}

// MARK: - Resolution

extension IXMLElementPatch {
    private struct Refused: Error {
        let reason: String

        init(_ reason: String) {
            self.reason = reason
        }
    }

    private enum Target {
        case existing(AEXMLElement)

        /// `names` are created under `parent`; `isIndexed` when one of them is numbered.
        case missing(parent: AEXMLElement, names: [String], isIndexed: Bool)

        func checkSettable() throws(Refused) {
            switch self {
            case let .existing(element):
                guard element.children.isEmpty else { throw Refused("has child elements; set its leaves") }

            case let .missing(parent, names, isIndexed):
                guard !isIndexed else { throw Refused("no such element; a patch never creates a numbered element") }
                guard parent.children.isNotEmpty || (parent.value ?? "").isEmpty else {
                    throw Refused("\(parent.name) holds text, so it can't take child elements")
                }
                guard names.allSatisfy({ $0.wholeMatch(of: /[A-Za-z_][A-Za-z0-9._-]*/) != nil }) else {
                    throw Refused("not an element name")
                }
            }
        }

        /// The target element, creating it and its missing ancestors. An ancestor another set
        /// already created is reused.
        func element() -> AEXMLElement {
            switch self {
            case let .existing(element):
                return element

            case let .missing(parent, names, _):
                return names.reduce(parent) { current, name in
                    current.children.first { $0.name == name } ?? current.addChild(name: name)
                }
            }
        }
    }

    private static func resolve(_ path: String, root: AEXMLElement) throws(Refused) -> Target {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard segments.first == root.name, segments.allSatisfy(\.isNotEmpty) else {
            throw Refused("not a path from \(root.name)")
        }

        var current = root

        for (index, segment) in segments.enumerated().dropFirst() {
            if let match = IXMLMetadata.pathSegments(of: current).first(where: { $0.segment == segment }) {
                current = match.child
                continue
            }

            if current.children.filter({ $0.name == segment }).count > 1 {
                throw Refused("\(segment) is repeated; number it \(segment)[n]")
            }

            let names = Array(segments[index...])
            return .missing(parent: current, names: names, isIndexed: names.contains { $0.contains("[") })
        }

        return .existing(current)
    }
}
