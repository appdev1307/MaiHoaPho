//
//  Catalog.swift
//  MaiHoaPho
//
//  Content catalog (catalog.json): which books, chapters, sections ("Cục")
//  and parts ("Phần") exist, and which of them need MaiHoaPho Pro.
//
//  treeLevel 3: Chương > Cục > Phần   (Mai Hoa Phổ, Quất Trung Bí)
//  treeLevel 1: flat list of games    (Những nước cờ hay)
//               -> 1 chapter, 1 section, every part has a "title"
//
//  Pro: "pro": true on a book or a section locks its parts for non-Pro users,
//  except the first "freeParts" parts of every section (free preview).
//  A section value overrides the book value.
//

import Foundation

struct Catalog: Codable {
    let version: Int
    let books: [CatalogBook]
}

struct CatalogBook: Codable {
    let id: String
    let title: String
    let treeLevel: Int
    let pro: Bool?
    let freeParts: Int?
    let chapters: [CatalogChapter]
}

struct CatalogChapter: Codable {
    let title: String
    let sections: [CatalogSection]
}

struct CatalogSection: Codable {
    let title: String
    let pro: Bool?
    let freeParts: Int?
    let parts: [CatalogPart]
}

struct CatalogPart: Codable {
    let file: String        // content file name (no extension), unique in the whole catalog
    let title: String?      // used by treeLevel 1 books
}

extension CatalogBook {
    var sections: [CatalogSection] {
        return chapters.flatMap { $0.sections }
    }

    var parts: [CatalogPart] {
        return sections.flatMap { $0.parts }
    }

    // Pro rule for one section (section value overrides book value)
    func isProSection(_ section: CatalogSection) -> Bool {
        return section.pro ?? pro ?? false
    }

    func freeParts(of section: CatalogSection) -> Int {
        return section.freeParts ?? freeParts ?? 0
    }
}

extension Catalog {
    var allFiles: [String] {
        return books.flatMap { $0.parts.map { $0.file } }
    }
}
