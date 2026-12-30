// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKBase
import SPFKXML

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
    public func applied(to xml: String) throws(Failure) -> String {
        var document = IXMLMetadata.emptyDocument

        if !xml.trimmed.isEmpty {
            do {
                document = try IXMLMetadata.document(xml: xml)
            } catch {
                throw Failure(refusals: [Refusal(path: IXMLElement.bwfxml.rawValue, reason: "the document is not well-formed XML: \(error.localizedDescription)")])
            }
        }

        let root = document.root

        guard let base = IXMLMetadata.bwfxmlPath(in: root) else {
            throw Failure(refusals: [Refusal(path: IXMLElement.bwfxml.rawValue, reason: "the document has no BWFXML element")])
        }

        var refusals: [Refusal] = []
        var sets: [(Target, String)] = []
        var removals: [IndexPath] = []

        for (path, value) in set.sorted(by: { $0.key < $1.key }) {
            do throws(Refused) {
                if remove.contains(where: { path == $0 || path.hasPrefix("\($0)/") }) { throw Refused("both set and removed") }
                if let parent = set.keys.first(where: { path.hasPrefix("\($0)/") }) { throw Refused("its ancestor \(parent) is also set") }
                guard value.isNotEmpty else { throw Refused("empty; use remove to remove it") }

                let target = try Self.resolve(path, in: root, from: base)
                try target.checkSettable(in: root)
                sets.append((target, value))
            } catch {
                refusals.append(Refusal(path: path, reason: error.reason))
            }
        }

        for path in remove {
            do throws(Refused) {
                guard case let .existing(target) = try Self.resolve(path, in: root, from: base) else { continue }
                guard target != base else { throw Refused("BWFXML can't be removed") }
                removals.append(target)
            } catch {
                refusals.append(Refusal(path: path, reason: error.reason))
            }
        }

        guard refusals.isEmpty else { throw Failure(refusals: refusals) }

        // An added element moves no resolved path; a removal does, so removals come last.
        for (target, value) in sets {
            target.set(value, in: &document.root)
        }

        document.root.remove(at: removals)

        return document.root == root ? xml : IXMLMetadata.serialized(document, from: xml)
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

    /// Positions from the document's root.
    private enum Target {
        case existing(IndexPath)

        /// `names` are created under `parent`; `isIndexed` when one of them is numbered.
        case missing(parent: IndexPath, names: [String], isIndexed: Bool)

        func checkSettable(in root: MarkupElement) throws(Refused) {
            switch self {
            case let .existing(path):
                guard !root[path].hasElements else { throw Refused("has child elements; set its leaves") }

            case let .missing(path, names, isIndexed):
                let parent = root[path]
                guard !isIndexed else { throw Refused("no such element; a patch never creates a numbered element") }
                guard parent.hasElements || (parent.trimmedText ?? "").isEmpty else {
                    throw Refused("\(parent.name) holds text, so it can't take child elements")
                }
                guard names.allSatisfy({ $0.wholeMatch(of: /[A-Za-z_][A-Za-z0-9._-]*/) != nil }) else {
                    throw Refused("not an element name")
                }
            }
        }

        /// Creates the element and its missing ancestors. An ancestor another set already created
        /// is reused.
        func set(_ value: String, in root: inout MarkupElement) {
            switch self {
            case let .existing(path):
                root.update(at: path) { $0.text = value }

            case let .missing(parent, names, _):
                root.update(at: parent) { Self.set(value, at: names[...], in: &$0) }
            }
        }

        private static func set(_ value: String, at names: ArraySlice<String>, in element: inout MarkupElement) {
            guard let name = names.first else {
                element.text = value
                return
            }

            element.updateOrAdd(name) { set(value, at: names.dropFirst(), in: &$0) }
        }
    }

    private static func resolve(_ path: String, in root: MarkupElement, from base: IndexPath) throws(Refused) -> Target {
        var current = root[base]
        var position = base

        let segments = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard segments.first == current.name, segments.allSatisfy(\.isNotEmpty) else {
            throw Refused("not a path from \(current.name)")
        }

        for (index, segment) in segments.enumerated().dropFirst() {
            if let match = IXMLMetadata.pathSegments(of: current).first(where: { $0.segment == segment }) {
                current = match.child
                position.append(match.index)
                continue
            }

            if current.indices(named: segment).count > 1 {
                throw Refused("\(segment) is repeated; number it \(segment)[n]")
            }

            let names = Array(segments[index...])
            return .missing(parent: position, names: names, isIndexed: names.contains { $0.contains("[") })
        }

        return .existing(position)
    }
}
