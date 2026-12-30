// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-metadata-base

import Foundation
import SPFKBase
import SPFKXML

/// Structured UCS fields extracted from the iXML `<USER>` container.
///
/// Soundminer and other UCS-aware tools embed these in the BWFXML USER element:
/// ```xml
/// <USER>
///     <CATEGORY>EXPLOSIONS</CATEGORY>
///     <SUBCATEGORY>DESIGNED</SUBCATEGORY>
///     <CATID>EXPLDsgn</CATID>
/// </USER>
/// ```
public struct UCSUserFields: Sendable, Equatable {
    public var category: String?
    public var subCategory: String?
    public var catID: String?

    public var isEmpty: Bool {
        category == nil && subCategory == nil && catID == nil
    }

    public init(category: String? = nil, subCategory: String? = nil, catID: String? = nil) {
        self.category = category
        self.subCategory = subCategory
        self.catID = catID
    }
}

extension IXMLMetadata {
    // MARK: - UCS Read

    /// Nil when there is no user content or it holds no UCS field.
    public var ucsFields: UCSUserFields? {
        guard let userContent, let doc = try? Self.document(xml: userContent) else { return nil }

        let root = doc.root
        let fields = UCSUserFields(
            category: root.first("CATEGORY")?.text,
            subCategory: root.first("SUBCATEGORY")?.text,
            catID: root.first("CATID")?.text
        )

        return fields.isEmpty ? nil : fields
    }

    // MARK: - UCS Write

    /// Merges into ``userContent``, creating it if needed; other vendors' elements are kept.
    /// Content that does not parse is left as it is and the fields are not written.
    public mutating func setUCSFields(_ ucs: UCSUserFields) {
        // CATEGORYFULL is derived: "CATEGORY-SUBCATEGORY" (e.g. "AMBIENCE-FOREST")
        let categoryFull: String? = ucs.category.flatMap { cat in
            ucs.subCategory.map { sub in "\(cat)-\(sub)" }
        }

        let content = Self.container(.user, content: userContent, setting: [
            ("CATEGORY", ucs.category),
            ("SUBCATEGORY", ucs.subCategory),
            ("CATID", ucs.catID),
            ("CATEGORYFULL", categoryFull),
        ])

        if let content { userContent = content }
    }
}
