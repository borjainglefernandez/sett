import Testing
import UIKit
@testable import Sett
@testable import SettCore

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

    @Test("new realm artwork is bundled and selectable")
    func newRealmArtworkIsBundled() {
        let additions: [ChamberBackground] = [
            .abyss, .frostforge, .verdant, .barrens, .obsidian,
        ]

        for realm in additions {
            #expect(realm.hasArt)
            #expect(ChamberBackground.available.contains(realm))
        }
    }

    @Test("every realm ships a bounded picker thumbnail")
    func realmPickerThumbnailsAreBundledAndBounded() throws {
        for realm in ChamberBackground.allCases {
            let image = try #require(UIImage(named: realm.thumbnailAssetName),
                                     "Missing \(realm.thumbnailAssetName)")
            let pixels = try #require(image.cgImage)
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
            guard let image = UIImage(named: "Badge_\(definition.key)") else { continue }
            let pixels = try #require(image.cgImage)
            #expect(max(pixels.width, pixels.height) <= 384,
                    "Badge_\(definition.key) is oversized")
        }
    }
}
