import Testing
@testable import Sett

@Suite("Chamber realm catalog")
struct ChamberBackgroundTests {
    @Test("legacy realm raw values and assets remain stable")
    func legacyRealmsRemainStable() {
        let legacy: [(String, String)] = [
            ("nebula", "TimeChamberHero"),
            ("white", "ChamberWhite"),
            ("volcanic", "ChamberVolcanic"),
            ("storm", "ChamberStorm"),
            ("aurora", "ChamberAurora"),
            ("sanctuary", "ChamberSanctuary"),
        ]

        for (rawValue, assetName) in legacy {
            let realm = ChamberBackground.resolve(rawValue)
            #expect(realm.rawValue == rawValue)
            #expect(realm.assetName == assetName)
        }
    }

    @Test("new realms resolve to their generated asset names")
    func newRealmAssets() {
        let additions: [(String, String, String)] = [
            ("abyss", "Realm_abyss", "The Abyss"),
            ("frostforge", "Realm_frostforge", "Frostforge"),
            ("verdant", "Realm_verdant", "Verdant Ruin"),
            ("barrens", "Realm_barrens", "Dust Barrens"),
            ("obsidian", "Realm_obsidian", "Obsidian Sanctum"),
        ]

        for (rawValue, assetName, title) in additions {
            let realm = ChamberBackground.resolve(rawValue)
            #expect(realm.rawValue == rawValue)
            #expect(realm.assetName == assetName)
            #expect(realm.title == title)
        }
    }

    @Test("unknown persisted values keep the legacy nebula fallback")
    func unknownRealmFallback() {
        #expect(ChamberBackground.resolve("future-or-corrupt-value") == .nebula)
    }
}
