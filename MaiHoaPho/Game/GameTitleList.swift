//
//  GameTitleList.swift
//  MaiHoaPho
//
//  Created by ngoctam on 12/15/18.
//  Copyright © 2018 ngoctam. All rights reserved.
//
//  Facade over the book title lists. GameSetting.GameIndexSelected
//  follows the order of GameSetting.GameCaption:
//      0 - Mai Hoa Phổ        -> GameMaiHoaPhoTitleList
//      1 - Những nước cờ hay  -> GoodGameChinaTitleList
//      2 - Quất Trung Bí      -> QuatTrungBiTitleList
//

import Foundation
//import GoogleMobileAds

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

    // MARK: - Book selection
    private enum Book {
        case maiHoaPho
        case goodGame
        case quatTrungBi
    }

    private static var book: Book {
        switch GameSetting.GameIndexSelected {
        case 1:  return .goodGame
        case 2:  return .quatTrungBi
        default: return .maiHoaPho
        }
    }

    // MARK: - Pro lock
    // True if this title of the CURRENT book needs MaiHoaPho Pro
    static func isLocked(fileIndex: Int) -> Bool {
        if StoreManager.isPro {
            return false
        }
        switch book {
        case .quatTrungBi: return !QuatTrungBiTitleList.isFreePreview(fileIndex: fileIndex)
        default:           return false
        }
    }
    
    // MARK: - Forwarded data
    static var FileName:[String] {
        get {
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.FileName
            case .goodGame:    return GoodGameChinaTitleList.FileName
            case .quatTrungBi: return QuatTrungBiTitleList.FileName
            }
        }
    }

    static func getFileName() -> String {
        // Never load a locked title (e.g. Pro refunded, or a saved index from before)
        // Index 0 is always free (first part of the first "Cục").
        if isLocked(fileIndex: InternalIndex) {
            InternalIndex = 0
        }
        
        switch book {
        case .maiHoaPho:   return GameMaiHoaPhoTitleList.getFileName()
        case .goodGame:    return GoodGameChinaTitleList.getFileName()
        case .quatTrungBi: return QuatTrungBiTitleList.getFileName()
        }
    }

    static var subSectionNumbers: [Int]{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.subSectionNumbers
            case .goodGame:    return GoodGameChinaTitleList.SectionNumbers
            case .quatTrungBi: return QuatTrungBiTitleList.subSectionNumbers
            }
        }
    }

    static var subSectionName:[String]{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.subSectionName
            case .goodGame:    return GoodGameChinaTitleList.SectionName
            case .quatTrungBi: return QuatTrungBiTitleList.subSectionName
            }
        }
    }

    static var SectionNumbers: [Int]{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.SectionNumbers
            case .goodGame:    return GoodGameChinaTitleList.SectionNumbers
            case .quatTrungBi: return QuatTrungBiTitleList.SectionNumbers
            }
        }
    }

    static var SectionName:[String]{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.SectionName
            case .goodGame:    return GoodGameChinaTitleList.SectionName
            case .quatTrungBi: return QuatTrungBiTitleList.SectionName
            }
        }
    }

    static var ResetRequest: Bool{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.ResetRequest
            case .goodGame:    return GoodGameChinaTitleList.ResetRequest
            case .quatTrungBi: return QuatTrungBiTitleList.ResetRequest
            }
        }
    }

    static var InternalIndex: Int {
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.InternalIndex
            case .goodGame:    return GoodGameChinaTitleList.InternalIndex
            case .quatTrungBi: return QuatTrungBiTitleList.InternalIndex
            }
        }
        set (newvalue){
            switch book {
            case .maiHoaPho:   GameMaiHoaPhoTitleList.InternalIndex = newvalue
            case .goodGame:    GoodGameChinaTitleList.InternalIndex = newvalue
            case .quatTrungBi: QuatTrungBiTitleList.InternalIndex   = newvalue
            }
        }
    }

    static var lastTitleRow:Int{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.lastTitleRow
            case .goodGame:    return GoodGameChinaTitleList.lastTitleRow
            case .quatTrungBi: return QuatTrungBiTitleList.lastTitleRow
            }
        }
        set (newvalue){
            switch book {
            case .maiHoaPho:   GameMaiHoaPhoTitleList.lastTitleRow = newvalue
            case .goodGame:    GoodGameChinaTitleList.lastTitleRow = newvalue
            case .quatTrungBi: QuatTrungBiTitleList.lastTitleRow   = newvalue
            }
        }
    }

    static var lastTitleSection:Int{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.lastTitleSection
            case .goodGame:    return GoodGameChinaTitleList.lastTitleSection
            case .quatTrungBi: return QuatTrungBiTitleList.lastTitleSection
            }
        }
        set (newvalue){
            switch book {
            case .maiHoaPho:   GameMaiHoaPhoTitleList.lastTitleSection = newvalue
            case .goodGame:    GoodGameChinaTitleList.lastTitleSection = newvalue
            case .quatTrungBi: QuatTrungBiTitleList.lastTitleSection   = newvalue
            }
        }
    }

    static var TreeLevel: Int{
        get{
            switch book {
            case .maiHoaPho:   return GameMaiHoaPhoTitleList.TreeLevel
            case .goodGame:    return GoodGameChinaTitleList.TreeLevel
            case .quatTrungBi: return QuatTrungBiTitleList.TreeLevel
            }
        }
    }

}
