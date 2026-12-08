// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import Testing

@testable import SPFKMetadataBase

/// Each section's container path is where the parser reads that section's fields from, so a
/// document written against the published paths reads back field for field.
@Suite
struct IXMLSectionContainerPathTests {
    @Test(arguments: IXMLSection.allCases)
    func aValueAtTheContainerPathReadsBack(section: IXMLSection) throws {
        let descriptors = IXMLTagDescriptor.allDescriptors.filter { $0.section == section }
        let values = Dictionary(uniqueKeysWithValues: descriptors.map { ($0.xmlTag, Self.value(for: $0)) })

        let document = try IXMLMetadata(xml: Self.document(path: section.containerPath, values: values))

        let read = descriptors.filter { document.value(for: $0) == values[$0.xmlTag] }
        #expect(!read.isEmpty, "no \(section) field read back from \(section.containerPath)")
    }

    @Test func coreIsTheRoot() {
        #expect(IXMLSection.core.containerPath == "BWFXML")
        #expect(IXMLSection.user.containerPath == "BWFXML/USER")
    }

    private static func value(for descriptor: IXMLTagDescriptor) -> String {
        switch descriptor.editStyle {
        case .text: "v\(descriptor.xmlTag.count)"
        case .boolean: "TRUE"
        case .numeric: "12.00"
        case .date: "2026-01-02"
        }
    }

    /// The elements of `path` nested from the root, the values in the innermost.
    private static func document(path: String, values: [String: String]) -> String {
        let names = path.split(separator: "/").map(String.init)
        let fields = values.map { "<\($0.key)>\($0.value)</\($0.key)>" }.joined()

        let open = names.dropFirst().map { "<\($0)>" }.joined()
        let close = names.dropFirst().reversed().map { "</\($0)>" }.joined()
        return "<?xml version=\"1.0\" encoding=\"UTF-8\"?><BWFXML><IXML_VERSION>2.10</IXML_VERSION>\(open)\(fields)\(close)</BWFXML>"
    }
}
