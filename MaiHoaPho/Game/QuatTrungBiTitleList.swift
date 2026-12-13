//
//  QuatTrungBiTitleList.swift
//  MaiHoaPho
//
//  Title list for the book "Quất Trung Bí".
//  Same 3-level tree as GameMaiHoaPhoTitleList:
//      1. Chapter (Chương)
//      2. Sub-chapter (Cục)
//      3. Part (Phần)
//  Content files: File/QuatTrungBi
//

import Foundation

class QuatTrungBiTitleList {

    private static let mTreeLevel = 3
    static var TreeLevel: Int {
        get {
            return mTreeLevel
        }
    }

    // MARK: - Chapters
    private static let mSectionNames = [
        "Đắc Tiên",
    ]

    // Number of "Cục" in each chapter
    private static let mSectionNumbers = [
        3,                      // Đắc Tiên
    ]

    // MARK: - Sub-chapters (Cục)
    private static let msubSectionName = [
        "Thuận Pháo Hoành Xa Phá Trực Xa Phí Mã Cục",
        "Thuận Pháo Hoành Xa Phá Trực Xa Tiện Thượng Mã Khí Mã Cục",
        "Thuận Pháo Hoành Xa Phá Trực Xa Bất Thực Khí Mã Cục",      // 3 - Đắc Tiên
    ]

    // Number of parts (files) in each "Cục" - must sum to mFileName.count
    private static let msubSectionNumbers = [
        13,                     // Phí Mã Cục
        8,                      // Tiện Thượng Mã Khí Mã Cục
        3,                      // Bất Thực Khí Mã Cục                            // 24
    ]

    // MARK: - Content files (same order as above)
    private static let mFileName = [
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p1",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p2",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p3",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p4",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p5",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p6",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p7",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p8",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p9",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p10",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p11",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p12",
        "thuan_phao_hoanh_xa_pha_truc_xa_phi_ma_cuc_p13",                   // 13
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p1",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p2",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p3",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p4",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p5",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p6",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p7",
        "thuan_phao_hoanh_xa_pha_truc_xa_tien_thuong_ma_khi_ma_cuc_p8",     // 8 -> 21
        "thuan_phao_hoanh_xa_pha_truc_xa_bat_thuc_khi_ma_cuc_p1",
        "thuan_phao_hoanh_xa_pha_truc_xa_bat_thuc_khi_ma_cuc_p2",
        "thuan_phao_hoanh_xa_pha_truc_xa_bat_thuc_khi_ma_cuc_p3",           // 3 -> 24
    ]

    // MARK: - Public data accessors (same API as GameMaiHoaPhoTitleList)
    static var SectionName: [String] {
        get {
            return mSectionNames
        }
    }

    static var SectionNumbers: [Int] {
        get {
            return mSectionNumbers
        }
    }

    static var subSectionName: [String] {
        get {
            return msubSectionName
        }
    }

    static var subSectionNumbers: [Int] {
        get {
            return msubSectionNumbers
        }
    }

    static var FileName: [String] {
        get {
            return mFileName
        }
    }

    // MARK: - Selection state
    private static var _resetRequest = false
    static var ResetRequest: Bool {
        get {
            return _resetRequest
        }
    }

    private static var mInternalIndex = 0
    static var InternalIndex: Int {
        get {
            return mInternalIndex
        }
        set (newvalue) {
            if mInternalIndex != newvalue {
                _resetRequest = true
            }

            if newvalue >= mFileName.count {
                mInternalIndex = mFileName.count - 1
            }
            else if newvalue < 0 {
                mInternalIndex = 0
            }
            else {
                mInternalIndex = newvalue
            }
        }
    }

    // Row in the title list = "Cục" header rows + part rows
    private static var maxListRow: Int {
        return msubSectionName.count + mFileName.count - 1
    }

    private static var _lastTitleRow = 0
    static var lastTitleRow: Int {
        get {
            return _lastTitleRow
        }
        set (newvalue) {
            if newvalue > maxListRow {
                _lastTitleRow = maxListRow
            }
            else if newvalue < 0 {
                _lastTitleRow = 0
            }
            else {
                _lastTitleRow = newvalue
            }
        }
    }

    private static var _lastTitleSection = 0
    static var lastTitleSection: Int {
        get {
            return _lastTitleSection
        }
        set (newvalue) {
            if newvalue >= mSectionNames.count {
                _lastTitleSection = mSectionNames.count - 1
            }
            else if newvalue < 0 {
                _lastTitleSection = 0
            }
            else {
                _lastTitleSection = newvalue
            }
        }
    }

    // MARK: - Pro lock
    // Free preview without Pro: the first part ("Phần 1") of every "Cục"
    static func isFreePreview(fileIndex: Int) -> Bool {
        var start = 0
        for count in msubSectionNumbers {
            if fileIndex == start {
                return true
            }
            start += count
        }
        return false
    }
    
    static func getFileName() -> String {
        _resetRequest = false // Clear reset request
        if mInternalIndex >= mFileName.count {
            return mFileName[mFileName.count - 1]
        }
        else {
            return mFileName[mInternalIndex]
        }
    }
}
