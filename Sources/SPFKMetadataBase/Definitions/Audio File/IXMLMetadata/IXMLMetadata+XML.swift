// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKBase
import SPFKXML

extension IXMLMetadata {
    /// ``source`` with the modeled properties applied: nil and empty values remove their element,
    /// and everything else, comments and layout included, is kept in place. LOUDNESS is kept as read
    /// unless ``loudnessDescription`` changed; a changed one is rebuilt from the model, to two decimal
    /// places and without the element's unmodeled children.
    ///
    /// ``source`` itself while the result would not differ from it.
    public var xml: String {
        var document = parsedSource() ?? Self.emptyDocument
        let original = document.root
        document.root = applied(to: original, removesEmptyElements: false)

        return document.root == original ? source : Self.serialized(document, from: source)
    }

    /// Whether `held` still holds the chunk text `stored`, so a save need not write it. Nil and empty
    /// are the same absent chunk.
    ///
    /// What an edit that was set back leaves is unedited: `stored` re-serialized, a CDATA section as
    /// plain text, other whitespace around text beside elements. So is `stored` indented by
    /// `MarkupDocument.prettyPrinted`, which validating the raw text does. A change to a comment, or
    /// any other to the whitespace between elements or at the ends, is an edit.
    public static func isUnedited(_ held: String?, stored: String?) -> Bool {
        let held = held?.isEmpty == true ? nil : held
        let stored = stored?.isEmpty == true ? nil : stored

        guard held != stored else { return true }
        guard let held, let stored else { return false }

        // A persisted library row may hold iXML in the form of ``FormerIXMLWriter``. This line and
        // that type can be removed once no such rows remain.
        if FormerIXMLWriter.matches(held, stored: stored) { return true }

        guard let heldForm = editComparisonForm(held), let storedForm = editComparisonForm(stored) else { return false }
        if heldForm == storedForm { return true }

        guard let indented = try? document(xml: stored).prettyPrinted else { return false }
        return heldForm == editComparisonForm(indented)
    }

    private static func editComparisonForm(_ xml: String) -> String? {
        guard var document = try? document(xml: xml) else { return nil }
        document.root = document.root.editComparisonForm
        return serialized(document, from: xml)
    }

    /// `document` as text, ending in the whitespace `source` ends in, which is outside the document.
    static func serialized(_ document: MarkupDocument, from source: String) -> String {
        let end = source.unicodeScalars.reversed().prefix { CharacterSet.whitespacesAndNewlines.contains($0) }
        return document.serialized + String(String.UnicodeScalarView(end.reversed()))
    }

    /// What the document holds, for comparing: the modeled properties applied, and comments, layout
    /// and modeled elements without a value left out.
    var values: MarkupElement {
        applied(to: (parsedSource() ?? Self.emptyDocument).root.values, removesEmptyElements: true).values
    }

    private func applied(to root: MarkupElement, removesEmptyElements: Bool) -> MarkupElement {
        guard let path = Self.modeledPath(in: root) else { return root }

        let writer = IXMLElementWriter(metadata: self, removesEmptyElements: removesEmptyElements)
        var root = root
        root.update(at: path) { writer.apply(to: &$0) }
        return root
    }

    /// A fresh parse of ``source``, or nil when it has no BWFXML element.
    private func parsedSource() -> MarkupDocument? {
        guard let document = try? Self.document(xml: source), Self.modeledPath(in: document.root) != nil else { return nil }
        return document
    }

    /// The XML of a container held as text, such as ``userContent``, with `fields` set in it. Nil
    /// `content` is a new container; nil is returned when it does not parse.
    static func container(
        _ key: IXMLElement, content: String?, setting fields: [(name: String, value: String?)]
    ) -> String? {
        var document: MarkupDocument

        if let content {
            do {
                document = try self.document(xml: content)
            } catch {
                Log.error("\(key.rawValue) content does not parse, fields not written:", error)
                return nil
            }
        } else {
            document = MarkupDocument(root: MarkupElement(name: key.rawValue))
            document.declaration = nil
        }

        for (name, value) in fields {
            if value == nil {
                document.root.updateFirst(name) { $0.text = nil }
            } else {
                document.root.updateOrAdd(name) { $0.text = value }
            }
        }

        return document.serialized
    }
}

extension MarkupElement {
    /// The element names, attributes and text alone. Text beside child elements is not a value.
    fileprivate var values: MarkupElement {
        let elements = elements
        guard !elements.isEmpty else { return MarkupElement(name: name, attributes: attributes, text: text) }
        return MarkupElement(name: name, attributes: attributes, children: elements.map { .element($0.values) })
    }

    /// The element without what setting a value back may leave different.
    fileprivate var editComparisonForm: MarkupElement {
        var element = self

        guard hasElements else {
            element.children = children.filter { $0.directText == nil } + (text.map { [.text($0)] } ?? [])
            return element
        }

        element.children = children.map { node in
            if case let .element(child) = node { return .element(child.editComparisonForm) }
            guard let characters = node.directText else { return node }

            let trimmed = characters.trimmingCharacters(in: .whitespacesAndNewlines)
            return .text(trimmed.isEmpty ? characters : trimmed)
        }
        return element
    }
}

extension MarkupNode {
    /// The text of a text node or a CDATA section.
    fileprivate var directText: String? {
        switch self {
        case let .text(string), let .cdata(string): string
        default: nil
        }
    }
}
