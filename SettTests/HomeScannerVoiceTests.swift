import CoreGraphics
import SwiftUI
import Testing
import UIKit
@testable import Sett
@testable import SettCore

@Suite("Home scouter patron reactions")
struct HomeScannerVoiceTests {
    @Test("every patron responds to every measured Home state")
    func everyPatronCoversEveryState() {
        let contexts: [HomeReadingContext] = [
            .climbed, .slipped, .streakAtRisk, .restDay, .firstSessionBack, .steady,
        ]

        for patron in CharacterKey.allCases {
            let push = MotivationQuotes.line(for: .push, patron: patron, seed: 41)
            #expect(MotivationQuotes.pushByPatron[patron]?.contains(push) == true)
            var reactions = Set<String>()
            for context in contexts {
                let line = MotivationQuotes.homeLine(for: context, patron: patron, seed: 41)
                #expect(!line.isEmpty)
                #expect(line != "READING STABLE.")
                #expect(!MotivationQuotes.push.contains(line))
                #expect(MotivationQuotes.pushByPatron[patron]?.contains(line) == false)
                reactions.insert(line)
            }
            #expect(reactions.count == contexts.count, "\(patron) reused a fallback Home line")
        }
    }

    @Test("selection is deterministic and reacts to state")
    func deterministicAndResponsive() {
        let first = MotivationQuotes.homeLine(for: .climbed, patron: .luma, seed: 9_001)
        let again = MotivationQuotes.homeLine(for: .climbed, patron: .luma, seed: 9_001)
        let slipped = MotivationQuotes.homeLine(for: .slipped, patron: .luma, seed: 9_001)

        #expect(first == again)
        #expect(first != slipped)
    }
}

@Suite("Scanner protected readout geometry")
struct ScannerGeometryTests {
    @Test("every workout chassis contains the complete protected readout")
    func everyWorkoutChassisContainsProtectedReadout() {
        let canvas = CGRect(origin: .zero, size: ScannerLayoutMode.workoutCanvas)
        let readout = ScannerLayoutMode.full.readoutRect(in: canvas)

        #expect(readout == ScannerLayoutMode.workoutReadout)
        #expect(CharacterKey.allCases.count == 8)

        for character in CharacterKey.allCases {
            let skin = ScouterSkin.skin(for: character)
            let glass = ScannerGlassShape(skin: skin, layout: .full).path(in: canvas)

            for point in interiorGrid(in: readout) {
                #expect(glass.contains(point), "\(character.rawValue) workout glass missed \(point)")
            }
        }
    }

    @Test("every compact chassis contains the complete protected readout")
    func everyCompactChassisContainsProtectedReadout() {
        let canvas = CGRect(origin: .zero, size: ScannerLayoutMode.compactReference)
        let readout = ScannerLayoutMode.compact.readoutRect(in: canvas)

        #expect(readout == ScannerLayoutMode.compactReadout)

        for character in CharacterKey.allCases {
            let skin = ScouterSkin.skin(for: character)
            let glass = ScannerGlassShape(skin: skin, layout: .compact).path(in: canvas)

            for point in interiorGrid(in: readout) {
                #expect(glass.contains(point), "\(character.rawValue) compact glass missed \(point)")
            }
        }
    }

    @Test("each character owns a categorical chassis and rail")
    func categoricalIdentityIsUnique() {
        let skins = CharacterKey.allCases.map(ScouterSkin.skin(for:))

        #expect(skins.map(\.character) == CharacterKey.allCases)
        #expect(Set(skins.map { $0.chassis.rawValue }).count == CharacterKey.allCases.count)
        #expect(Set(skins.map { $0.rail.rawValue }).count == CharacterKey.allCases.count)
        #expect(skins.allSatisfy { (8...12).contains($0.compactSegmentCount) })
    }

    @Test("Orin has a native compass with a visible dial and cardinal marks")
    func nativeCompassChassis() {
        let skin = ScouterSkin.skin(for: .orin)
        let canvas = CGRect(origin: .zero, size: ScannerLayoutMode.workoutCanvas)
        #expect(skin.chassisAssetName == nil)
        #expect(skin.chassis == .compassDial)
        #expect(skin.rail == .cardinalTicks)
        #expect(!ScouterLensShape(skin: skin).path(in: canvas).isEmpty)
        #expect(!ScannerChassisDetailShape(skin: skin).path(in: canvas).isEmpty)
    }

    @Test("each raster chassis ships distinct high-resolution artwork")
    func productionChassisAssetsShip() throws {
        let skins = CharacterKey.allCases.filter { $0 != .orin }.map(ScouterSkin.skin(for:))
        let canvas = CGRect(origin: .zero, size: ScannerLayoutMode.workoutCanvas)
        let keepOut = ScannerLayoutMode.full.keepOutRect(in: canvas)
        var fingerprints = Set<UInt64>()
        #expect(Set(skins.compactMap(\.chassisAssetName)).count == skins.count)

        for skin in skins {
            let assetName = try #require(skin.chassisAssetName)
            let image = try #require(UIImage(named: assetName), "Missing \(assetName)")
            let cgImage = try #require(image.cgImage)
            #expect(cgImage.width == 1_032, "\(skin.character.rawValue) chassis width drifted")
            #expect(cgImage.height == 708, "\(skin.character.rawValue) chassis height drifted")

            let pixels = try #require(RGBA8Image(cgImage: cgImage))
            let imageKeepOut = CGRect(
                x: keepOut.minX * CGFloat(pixels.width) / canvas.width,
                y: keepOut.minY * CGFloat(pixels.height) / canvas.height,
                width: keepOut.width * CGFloat(pixels.width) / canvas.width,
                height: keepOut.height * CGFloat(pixels.height) / canvas.height
            )
            #expect(pixels.isTransparent(in: imageKeepOut),
                    "\(skin.character.rawValue) baked art entered the protected readout")
            #expect(pixels.alpha(x: 0.001, y: 0.001) == 0)
            #expect(pixels.alpha(x: 0.999, y: 0.001) == 0)
            #expect(pixels.alpha(x: 0.001, y: 0.999) == 0)
            #expect(pixels.alpha(x: 0.999, y: 0.999) == 0)
            #expect(pixels.opaquePixelCount > 1_000,
                    "\(skin.character.rawValue) chassis contains no visible hardware")
            #expect(pixels.chromaticOpaquePixelCount == 0,
                    "\(skin.character.rawValue) chassis contains chroma-key residue")
            fingerprints.insert(pixels.fingerprint)
        }

        #expect(fingerprints.count == skins.count,
                "Production chassis artwork must be unique per character")
    }

    @Test("decorative perimeter masks exclude both readout regions")
    func perimeterMasksExcludeReadouts() {
        for layout in [ScannerLayoutMode.full, .compact] {
            let size = layout == .full
                ? ScannerLayoutMode.workoutCanvas
                : ScannerLayoutMode.compactReference
            let canvas = CGRect(origin: .zero, size: size)
            let protectedContent = layout.keepOutRect(in: canvas)
            let perimeter = ScannerPerimeterMask(layout: layout).path(in: canvas)

            for point in interiorGrid(in: protectedContent) {
                #expect(!perimeter.contains(point), "\(layout) chrome entered the readout at \(point)")
            }
        }
    }

    @Test("functional telemetry rails remain below live content")
    func telemetryRailsRemainBelowContent() {
        for layout in [ScannerLayoutMode.full, .compact] {
            let size = layout == .full
                ? ScannerLayoutMode.workoutCanvas
                : ScannerLayoutMode.compactReference
            let canvas = CGRect(origin: .zero, size: size)
            let readout = layout.readoutRect(in: canvas)
            let rail = layout.railRect(in: canvas)

            #expect(rail.minY >= readout.maxY)
            #expect(canvas.contains(rail))
        }
    }
}

@Suite("Scanner telemetry contract")
struct ScannerTelemetryTests {
    @Test("workout without a ceiling is an honest empty baseline")
    func workoutBaseline() {
        let telemetry = ScannerTelemetry.workout(current: 420, previous: 390, ceiling: nil)

        #expect(telemetry.mode == .baseline)
        #expect(telemetry.scale == .workoutCeiling)
        #expect(telemetry.current == 0)
        #expect(telemetry.previous == nil)
        #expect(telemetry.target == nil)
        #expect(telemetry.transition == .none)
    }

    @Test("workout maps current and previous directly against the ceiling")
    func workoutTrackedMapping() {
        let telemetry = ScannerTelemetry.workout(current: 50, previous: 25, ceiling: 100)

        #expect(telemetry.mode == .tracked)
        #expect(telemetry.scale == .workoutCeiling)
        expectClose(telemetry.current, 0.5)
        expectClose(telemetry.previous, 0.25)
        expectClose(telemetry.target, 1)
        #expect(telemetry.transition == .none)
    }

    @Test("workout fills at the ceiling and clamps readings beyond it")
    func workoutCeilingAndClamping() {
        let atCeiling = ScannerTelemetry.workout(current: 100, previous: nil, ceiling: 100)
        let beyondCeiling = ScannerTelemetry.workout(current: 150, previous: -20, ceiling: 100)

        expectClose(atCeiling.current, 1)
        expectClose(atCeiling.target, 1)
        #expect(atCeiling.previous == nil)
        #expect(beyondCeiling.current == 1)
        #expect(beyondCeiling.previous == 0)
        expectClose(beyondCeiling.target, 1)
    }

    @Test("Home maps readings within the same form")
    func homeSameFormMapping() {
        let telemetry = ScannerTelemetry.home(currentPL: 3_500, previousPL: 2_750)

        #expect(telemetry.mode == .tracked)
        #expect(telemetry.scale == .formProgress)
        expectClose(telemetry.current, 0.5)
        expectClose(telemetry.previous, 0.25)
        #expect(telemetry.target == 1)
        #expect(telemetry.transition == .none)
    }

    @Test("Home marks an upward form crossing at the leading edge")
    func homeAscendedTransition() {
        let telemetry = ScannerTelemetry.home(currentPL: 2_100, previousPL: 1_900)

        expectClose(telemetry.current, 1.0 / 30.0)
        #expect(telemetry.previous == 0)
        #expect(telemetry.target == 1)
        #expect(telemetry.transition == .ascended)
    }

    @Test("Home marks a downward form crossing at the trailing edge")
    func homeRecalibratedTransition() {
        let telemetry = ScannerTelemetry.home(currentPL: 1_900, previousPL: 2_100)

        expectClose(telemetry.current, 0.95)
        #expect(telemetry.previous == 1)
        #expect(telemetry.target == 1)
        #expect(telemetry.transition == .recalibrated)
    }
}

private func interiorGrid(in rect: CGRect) -> [CGPoint] {
    let inset = rect.insetBy(dx: 0.5, dy: 0.5)
    return (0...12).flatMap { xStep in
        (0...6).map { yStep in
            CGPoint(
                x: inset.minX + inset.width * CGFloat(xStep) / 12,
                y: inset.minY + inset.height * CGFloat(yStep) / 6
            )
        }
    }
}

private func expectClose(_ actual: Double?, _ expected: Double, tolerance: Double = 0.000_001) {
    #expect(actual != nil)
    if let actual {
        #expect(abs(actual - expected) <= tolerance)
    }
}

private struct RGBA8Image {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    init?(cgImage: CGImage) {
        width = cgImage.width
        height = cgImage.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &buffer,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        pixels = buffer
    }

    func alpha(x: Double, y: Double) -> UInt8 {
        let px = min(width - 1, max(0, Int((x * Double(width - 1)).rounded())))
        let py = min(height - 1, max(0, Int((y * Double(height - 1)).rounded())))
        return pixels[(py * width + px) * 4 + 3]
    }

    var opaquePixelCount: Int {
        stride(from: 3, to: pixels.count, by: 4).reduce(into: 0) { count, index in
            if pixels[index] > 220 { count += 1 }
        }
    }

    var chromaticOpaquePixelCount: Int {
        stride(from: 0, to: pixels.count, by: 4).reduce(into: 0) { count, index in
            guard pixels[index + 3] > 220 else { return }
            let channels = [pixels[index], pixels[index + 1], pixels[index + 2]]
            if Int(channels.max() ?? 0) - Int(channels.min() ?? 0) > 12 {
                count += 1
            }
        }
    }

    var fingerprint: UInt64 {
        pixels.enumerated().reduce(UInt64(14_695_981_039_346_656_037)) { hash, item in
            (hash ^ UInt64(item.element)) &* 1_099_511_628_211
        }
    }

    func isTransparent(in rect: CGRect) -> Bool {
        let minX = max(0, Int(rect.minX.rounded(.down)))
        let maxX = min(width, Int(rect.maxX.rounded(.up)))
        let minY = max(0, Int(rect.minY.rounded(.down)))
        let maxY = min(height, Int(rect.maxY.rounded(.up)))

        for y in minY ..< maxY {
            for x in minX ..< maxX where pixels[(y * width + x) * 4 + 3] != 0 {
                return false
            }
        }
        return true
    }
}
