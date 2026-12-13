//
//  GameTitleList.swift
//  MaiHoaPho
//
//  Created by ngoctam on 12/15/18.
//  Copyright © 2018 ngoctam. All rights reserved.
//
//  Facade over the content catalog (ContentStore.shared.catalog).
//  GameSetting.GameIndexSelected = index of the book in catalog.books.
//
//  The API is the same as before (FileName, SectionName, subSectionNumbers...),
//  so GameListViewController / SubGameBoardViewController need no change.
//
//  Per-book state (current game) is stored by FILE NAME in UserDefaults,
//  so it stays correct when a new catalog adds/reorders parts.
//

import Foundation

class GameTitleList{
    private static var mInitialAdsNum = 0;
    static var InitialAdsNum: Int{
        get{
            return mInitialAdsNum;
        }
        set(newvalue){
            mInitialAdsNum = newvalue;
        }
    }

    // MARK: - Data model logic
    private static let mAdTest = false
    static var AdTest: Bool{
        get {
            return mAdTest
        }
    }

    // MARK: - Current book
    private static var catalog: Catalog {
        return ContentStore.shared.catalog
    }

    private static var book: CatalogBook {
        let books = catalog.books
        let index = GameSetting.GameIndexSelected
        return books[(index >= 0 && index < books.count) ? index : 0]
    }

    // MARK: - Forwarded data (same API as before)
    static var TreeLevel: Int {
        return book.treeLevel
    }

    static var FileName: [String] {
        return book.parts.map { $0.file }
    }

    // Level 3: chapter names. Level 1: one row title per game.
    static var SectionName: [String] {
        if book.treeLevel == 3 {
            return book.chapters.map { $0.title }
        }
        return book.parts.map { $0.title ?? $0.file }
    }

    // Level 3: number of "Cục" in each chapter. Level 1: [number of games].
    static var SectionNumbers: [Int] {
        if book.treeLevel == 3 {
            return book.chapters.map { $0.sections.count }
        }
        return [book.parts.count]
    }

    // Level 3: "Cục" names (all chapters). Level 1: game titles.
    static var subSectionName: [String] {
        if book.treeLevel == 3 {
            return book.sections.map { $0.title }
        }
        return SectionName
    }

    // Level 3: number of parts in each "Cục". Level 1: [number of games].
    static var subSectionNumbers: [Int] {
        if book.treeLevel == 3 {
            return book.sections.map { $0.parts.count }
        }
        return SectionNumbers
    }

    // MARK: - Per-book state
    private static var resetRequests: [String: Bool] = [:]

    private static func stateKey(_ bookId: String) -> String {
        return "MaiHoaPho.book.\(bookId).file"
    }

    static var ResetRequest: Bool {
        return resetRequests[book.id] ?? false
    }

    // Index of the current game in FileName
    static var InternalIndex: Int {
        get {
            let files = FileName
            if let saved = UserDefaults.standard.string(forKey: stateKey(book.id)),
               let index = files.firstIndex(of: saved) {
                return index
            }
            return 0
        }
        set (newvalue) {
            let files = FileName
            guard !files.isEmpty else { return }
            let index = min(max(newvalue, 0), files.count - 1)
            if index != InternalIndex {
                resetRequests[book.id] = true
            }
            UserDefaults.standard.set(files[index], forKey: stateKey(book.id))
        }
    }

    // Settings saved by older app versions (index based) -> file based state
    static func migrateLegacyIndex(bookId: String, index: Int) {
        guard UserDefaults.standard.string(forKey: stateKey(bookId)) == nil,
              let legacyBook = catalog.books.first(where: { $0.id == bookId }) else { return }
        let files = legacyBook.parts.map { $0.file }
        guard index >= 0, index < files.count else { return }
        UserDefaults.standard.set(files[index], forKey: stateKey(bookId))
    }

    static func getFileName() -> String {
        // Never load a locked title (e.g. Pro refunded). Index 0 is always free.
        if isLocked(fileIndex: InternalIndex) {
            InternalIndex = 0
        }
        resetRequests[book.id] = false

        let files = FileName
        let index = InternalIndex
        return files.isEmpty ? "" : files[min(index, files.count - 1)]
    }

    // MARK: - Position of the current game in the title list (for highlighting)
    // Computed from InternalIndex, so it is always a valid row of the current catalog.
    // Setters are kept for compatibility with GameListViewController and ignored.
    private static var listPosition: (section: Int, row: Int) {
        let target = InternalIndex
        if book.treeLevel != 3 {
            return (0, target)
        }
        var fileIndex = 0
        for (chapterIndex, chapter) in book.chapters.enumerated() {
            var row = 0
            for section in chapter.sections {
                row += 1   // "Cục" header row
                for _ in section.parts {
                    if fileIndex == target {
                        return (chapterIndex, row)
                    }
                    fileIndex += 1
                    row += 1
                }
            }
        }
        return (0, 0)
    }

    static var lastTitleRow: Int {
        get { return listPosition.row }
        set { }
    }

    static var lastTitleSection: Int {
        get { return listPosition.section }
        set { }
    }

    // MARK: - Pro lock
    // True if this title of the CURRENT book needs MaiHoaPho Pro
    static func isLocked(fileIndex: Int) -> Bool {
        if StoreManager.isPro {
            return false
        }
        var start = 0
        for section in book.sections {
            let count = section.parts.count
            if fileIndex < start + count {
                guard book.isProSection(section) else { return false }
                return (fileIndex - start) >= book.freeParts(of: section)
            }
            start += count
        }
        return false
    }

    // Number of parts that need Pro in the whole catalog (for the Pro screen)
    static var proPartCount: Int {
        var count = 0
        for b in catalog.books {
            for section in b.sections where b.isProSection(section) {
                count += max(0, section.parts.count - b.freeParts(of: section))
            }
        }
        return count
    }
}
