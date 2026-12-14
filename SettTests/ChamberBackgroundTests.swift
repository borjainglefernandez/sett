import Testing
import UIKit
@testable import Sett
@testable import SettCore

@Suite("Chamber realm catalog")
struct ChamberBackgroundTests {
    @Test("Progress only reaches 100 percent on completion")
    func unearnedProgress() {
        #expect(BadgeProgress(fraction: 0).displayPercent == 0)
        #expect(BadgeProgress(fraction: 0.999).displayPercent == 99)
        #expect(BadgeProgress(fraction: 1).displayPercent == 100)
    }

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

    @Test("new realm artwork is bundled and selectable")
    func newRealmArtworkIsBundled() {
        let additions: [ChamberBackground] = [
            .abyss, .frostforge, .verdant, .barrens, .obsidian,
        ]

        for realm in additions {
            #expect(realm.hasArt)
            #expect(ChamberBackground.available(unlocked: [realm.rawValue]).contains(realm))
        }
    }

    @Test("All 47 backgrounds round-trip, and only five are selectable at launch")
    func catalogAndSelection() throws {
        let config = try ProgressionConfig.load()
        let catalog = ChamberBackground.allCases
        #expect(catalog.count == 47)
        #expect(Set(catalog.map(\.rawValue)).count == 47)
        #expect(ChamberBackground.available(unlocked: RealmUnlocks.free) == ChamberBackground.starters)
        #expect(Set(ChamberBackground.journey.map(\.rawValue)) == RealmUnlocks.journey)
        for realm in catalog {
            #expect(ChamberBackground.resolve(realm.rawValue) == realm)
            #expect(realm.hasArt, "Missing \(realm.assetName)")
            if let patron = realm.patron, let rarity = realm.rarity {
                let key = try #require(PatronUnlocks.badgeKey(for: patron, rarity: rarity, track: .realm))
                let definition = try #require(config.badge(key))
                #expect(realm.unlockHint(config: config).contains(definition.name))
                #expect(realm.rawValue == RealmUnlocks.domainKey(for: patron, rarity: rarity))
            } else if !RealmUnlocks.free.contains(realm.rawValue) {
                #expect(realm.requirement != nil)
            }
        }
    }

    @Test("Picker thumbnails stay bounded for original and earned backgrounds")
    @MainActor
    func realmPickerThumbnailsAreBounded() async throws {
        for realm in ChamberBackground.allCases {
            let image = await realm.pickerThumbnail()
            let pixels = try #require(image?.cgImage, "Missing thumbnail for \(realm.rawValue)")
            #expect(max(pixels.width, pixels.height) <= 600)
        }
    }

    @Test("unknown persisted values keep the legacy nebula fallback")
    func unknownRealmFallback() {
        #expect(ChamberBackground.resolve("future-or-corrupt-value") == .nebula)
    }
}

@Suite("Rendered asset footprint")
struct RenderedAssetFootprintTests {
    @Test("exercise art is sized for its largest UI use")
    func exerciseArtIsBounded() throws {
        let extraNames = [
            "Lunges", "Leg Press", "Shrugs", "Upright Row", "Front Raise",
            "Back Extension", "Crunches", "Plank", "Hanging Leg Raise",
            "Russian Twist", "Farmers Carry",
        ]
        let movementNames = ExerciseGlyphKey.allCases.map(\.displayName) + extraNames
        var assets = Set(movementNames.compactMap(ExerciseArt.movementAsset(for:)))
        assets.formUnion(Muscle.allCases.compactMap(ExerciseArt.muscleAsset(for:)))

        for asset in assets {
            let image = try #require(UIImage(named: asset), "Missing \(asset)")
            let pixels = try #require(image.cgImage)
            #expect(max(pixels.width, pixels.height) <= 384, "\(asset) is oversized")
        }
    }

    @Test("patron and badge art stay within display-resolution budgets")
    func progressionArtIsBounded() throws {
        for character in CharacterKey.allCases {
            let image = try #require(UIImage(named: character.portraitAssetName))
            let pixels = try #require(image.cgImage)
            #expect(max(pixels.width, pixels.height) <= 512)
        }
        for form in 1 ... 3 {
            let name = VexethArtwork.assetName(for: form)
            let image = try #require(UIImage(named: name))
            let pixels = try #require(image.cgImage)
            #expect(max(pixels.width, pixels.height) <= 768)
        }

        let config = try ProgressionConfig.load()
        for definition in config.badges {
            let image = try #require(UIImage(named: "Badge_\(definition.key)"))
            let pixels = try #require(image.cgImage)
            #expect(pixels.width == 512 && pixels.height == 512,
                    "Incorrect size for Badge_\(definition.key)")
        }
    }
}
