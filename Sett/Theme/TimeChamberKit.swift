import SwiftUI
import UIKit
import SettCore

// MARK: - The Time Chamber kit (session design language — "training in space")
//
// The session used to be pure-black "incognito." It is now the Hyperbolic Time
// Chamber reimagined as a cosmic training void: a deep-space backdrop, a scouter
// HUD around the numbers, and an AURA that ignites and shifts color as you log —
// the powering-up "transformation" ladder. Colour and motion live HERE (out in
// the rest of the app the Dark Chamber rules still hold: gold = power level only).
// Everything has a Reduce-Motion fallback; the numbers never lose legibility.

// MARK: - Aura tier — the transformation ladder

/// A training-realm aura: the colour + energy the chamber shows for a given
/// reading. Drives the background tint, the aura ring, the ki field, and the
/// transformation burst. Higher tiers = brighter, faster, more particles.
enum AuraTier: Equatable {
    case dormant   // resting / no reading yet — faint embers
    case base      // holding the line (green win)
    case ascended  // beat the reference — amber ascension
    case radiant   // personal best — red overload (the full transformation)
    case defended  // held under fire on a cut — warm amber, never cold
    case fatigued  // output down — cool steel, dimmed
    case calm      // warm-up / off the record / stalled — quiet

    /// Primary aura hue — the classic scouter ramp: green holding, amber when you
    /// beat last time, RED when you crack a ceiling (the scouter overloading).
    var color: Color {
        switch self {
        case .dormant, .base, .calm: TimeChamber.scouterGreen
        case .ascended, .defended: TimeChamber.scouterAmber
        case .radiant: TimeChamber.scouterRed
        case .fatigued: TimeChamber.scouterSteel
        }
    }

    /// A hotter/lighter companion hue for gradients and cores.
    var secondary: Color {
        switch self {
        case .dormant, .base, .calm: TimeChamber.scouterGreenPale
        case .ascended, .defended: TimeChamber.scouterAmberPale
        case .radiant: TimeChamber.scouterRedPale
        case .fatigued: TimeChamber.iceBlue
        }
    }

    /// 0…1 — glow strength, particle density, ring flare.
    var intensity: Double {
        switch self {
        case .dormant: 0.30
        case .calm: 0.38
        case .fatigued: 0.45
        case .defended: 0.55
        case .base: 0.60
        case .ascended: 0.85
        case .radiant: 1.0
        }
    }

    /// Rotational energy of the aura arcs (deg/sec of the fastest arc).
    var spin: Double {
        switch self {
        case .dormant, .calm: 18
        case .fatigued: 22
        case .defended: 30
        case .base: 34
        case .ascended: 58
        case .radiant: 84
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [secondary, color], startPoint: .top, endPoint: .bottom)
    }

    /// Whether this tier is a "win" worth a brighter transformation flash.
    var isTransformation: Bool { self == .ascended || self == .radiant }

    // MARK: Form — separates a held WIN from idle, and orders the ladder.
    // (No new hues: every value stays on the green→amber→red ramp; gold untouched.)

    /// Ordering on the transformation ladder — higher = more powered-up. Lets callers
    /// detect an UPWARD tier change (AuraTier isn't Comparable) to fire a spool-up.
    /// Distinct integers, monotonic with `intensity`.
    var rank: Int {
        switch self {
        case .dormant: 0
        case .calm: 1
        case .fatigued: 2
        case .defended: 3
        case .base: 4
        case .ascended: 5
        case .radiant: 6
        }
    }

    /// 0…1 — how COMPLETE the energy ring reads. A sustained charge closes the halo
    /// (fuller arcs); a resting/quiet tier shows only a thin, broken filament. This is
    /// what separates a HELD win (.base) from the idle .dormant chamber — all green,
    /// but the win's ring is visibly fuller. Consumed by the lens ring trims.
    var ringCompleteness: Double {
        switch self {
        case .dormant:  0.34
        case .calm:     0.46
        case .fatigued: 0.52
        case .defended: 0.74
        case .base:     0.82
        case .ascended: 0.94
        case .radiant:  1.0
        }
    }

    /// 0…1 — rim / hairline brightness. Idle rim is a faint outline; a held win lights
    /// the rim to a solid charged phosphor. Same hue, brighter & more solid.
    var rimOpacity: Double {
        switch self {
        case .dormant:  0.30
        case .calm:     0.40
        case .fatigued: 0.48
        case .defended: 0.66
        case .base:     0.78
        case .ascended: 0.92
        case .radiant:  1.0
        }
    }

    /// How far the base hue is pushed toward its pale companion — a brighter "charged"
    /// phosphor. Green→pale-green is still green, so the ramp holds.
    var phosphorMix: Double {
        switch self {
        case .dormant:  0.0
        case .calm:     0.06
        case .fatigued: 0.08
        case .defended: 0.16
        case .base:     0.22
        case .ascended: 0.20
        case .radiant:  0.30
        }
    }

    /// The rim / core phosphor tone: the tier hue brightened toward its pale companion
    /// by `phosphorMix`. Stays on the green→amber→red ramp, just brighter for a charge.
    var phosphor: Color { color.mix(with: secondary, by: phosphorMix) }
}

// MARK: - Chamber backgrounds (pick your training realm)

/// Canonical keys survive in settings, routines and workout history. A patron
/// state is individually equippable, even if a later state was earned first.
struct ChamberBackground: Hashable, Identifiable, Sendable, CaseIterable, RawRepresentable {
    let rawValue: String
    let title: String
    let assetName: String
    let thumbnailAssetName: String?
    let requirement: String?
    let patron: CharacterKey?
    let rarity: BadgeRarity?
    var id: String { rawValue }

    private init(_ key: String, _ name: String, asset: String? = nil,
                 requirement: String? = nil, patron: CharacterKey? = nil, rarity: BadgeRarity? = nil) {
        rawValue = key
        title = name
        assetName = asset ?? "Realm_\(key)"
        thumbnailAssetName = RealmUnlocks.free.contains(key) || RealmUnlocks.journey.contains(key)
            ? "RealmThumb_\(key)" : nil
        self.requirement = requirement
        self.patron = patron
        self.rarity = rarity
    }

    static let nebula = Self("nebula", "Nebula Void", asset: "TimeChamberHero")
    static let white = Self("white", "White Void", asset: "ChamberWhite")
    static let volcanic = Self("volcanic", "Volcanic Forge", asset: "ChamberVolcanic")
    static let storm = Self("storm", "Storm Realm", asset: "ChamberStorm")
    static let aurora = Self("aurora", "Aurora Tundra", asset: "ChamberAurora")
    static let verdant = Self("verdant", "Verdant Ruin", requirement: "Meet your weekly streak target once.")
    static let frostforge = Self("frostforge", "Frostforge", requirement: "Reach 2,000 PL.")
    static let barrens = Self("barrens", "Dust Barrens", requirement: "Finish 10 workouts.")
    static let abyss = Self("abyss", "The Abyss", requirement: "Reach 5,000 PL.")
    static let sanctuary = Self("sanctuary", "Golden Sanctuary", asset: "ChamberSanctuary",
                                requirement: "Reach 9,000 PL.")
    static let obsidian = Self("obsidian", "Obsidian Sanctum", requirement: "Defeat Vexeth once.")

    static let starters: [Self] = [.nebula, .white, .volcanic, .storm, .aurora]
    static let journey: [Self] = [.verdant, .frostforge, .barrens, .abyss, .sanctuary, .obsidian]
    static let special: [Self] = [
        Self("shattered_chamber", "Shattered Chamber", requirement: "Earn Storm Unbound with Zyn."),
        Self("crimson_court", "Crimson Court", requirement: "Defeat Vexeth twice."),
        Self("high_orbit", "High Orbit", requirement: "Reach 15,000 PL."),
        Self("year_one", "Year One", requirement: "Reach 365 days since your first scan.")
    ]

    static func realmName(for patron: CharacterKey) -> String {
        switch patron {
        case .vego: "Ember Throne"
        case .barok: "Atlas Quarry"
        case .nyra: "Clockspire"
        case .torren: "Rangefinder Plateau"
        case .luma: "Stillwater"
        case .gosi: "Arsenal Vault"
        case .zyn: "Ashreturn"
        case .orin: "Meridian"
        }
    }

    static let domains: [Self] = CharacterKey.allCases.flatMap { patron in
        BadgeRarity.allCases.map { rarity in
            let key = RealmUnlocks.domainKey(for: patron, rarity: rarity)
            let state = key.split(separator: "_").last.map { $0.capitalized } ?? ""
            return Self(key, "\(realmName(for: patron)) · \(state)", patron: patron, rarity: rarity)
        }
    }
    static let allCases = starters + journey + special + domains
    private static let byKey = Dictionary(uniqueKeysWithValues: allCases.map { ($0.rawValue, $0) })

    init?(rawValue: String) {
        guard let realm = Self.byKey[rawValue] else { return nil }
        self = realm
    }

    static func resolve(_ raw: String) -> Self {
        Self(rawValue: raw) ?? .nebula
    }

    /// Limit eligibility before looking up images. The picker should never
    /// load all the locked full-screen illustrations on a new installation.
    var hasArt: Bool { UIImage(named: assetName) != nil }

    static func available(unlocked: Set<String>) -> [Self] {
        allCases.filter { unlocked.contains($0.rawValue) && $0.hasArt }
    }

    var shortTitle: String {
        if let patron, let rarity {
            let number = switch rarity {
            case .bronze: "I"
            case .silver: "II"
            case .gold: "III"
            case .legendary: "IV"
            }
            return "\(patron.rawValue.capitalized) \(number)"
        }
        return title
    }

    func unlockHint(config: ProgressionConfig?) -> String {
        if let patron, let rarity,
           let key = PatronUnlocks.badgeKey(for: patron, rarity: rarity, track: .realm),
           let badge = config?.badge(key) {
            return "Earn \(badge.name)."
        }
        return requirement ?? "Available from the start."
    }
}

// MARK: - Cosmic palette (session only)

enum TimeChamber {
    /// Zenith transformation — white breaking into gold.
    static let zenith = Color(dynamicLight: 0xFFF3C0, dark: 0xFFF3C0)
    static let hotGold = Color(dynamicLight: 0xFFB020, dark: 0xFFB020)
    static let iceBlue = Color(dynamicLight: 0xBFEFFF, dark: 0xBFEFFF)
    /// "Output down" — cool cosmic indigo, never alarm-red in this realm.
    static let indigo = Color(dynamicLight: 0x8E86FF, dark: 0x8E86FF)
    static let teal = Color(dynamicLight: 0x63E0C8, dark: 0x63E0C8)
    /// Deep void used to scrim the hero image for legibility.
    static let void = Color(dynamicLight: 0x070512, dark: 0x070512)

    // The classic scouter ramp — green phosphor → amber → overload red.
    static let scouterGreen = Color(dynamicLight: 0x46E0A0, dark: 0x46E0A0)
    static let scouterGreenPale = Color(dynamicLight: 0xC2FFE2, dark: 0xC2FFE2)
    static let scouterAmber = Color(dynamicLight: 0xFFC24D, dark: 0xFFC24D)
    static let scouterAmberPale = Color(dynamicLight: 0xFFE7A8, dark: 0xFFE7A8)
    static let scouterRed = Color(dynamicLight: 0xFF5A3C, dark: 0xFF5A3C)
    static let scouterRedPale = Color(dynamicLight: 0xFFB29B, dark: 0xFFB29B)
    /// "Output down" — a cool steel blue.
    static let scouterSteel = Color(dynamicLight: 0x7FA8E0, dark: 0x7FA8E0)
}

// MARK: - Time Chamber background (the cosmic void)

/// Full-bleed session backdrop: the generated cosmic hero image, slowly drifting
/// (Ken-Burns), scrimmed dark at top and bottom so UI text stays legible, tinted
/// by the current aura, with a drifting starfield/mote layer for depth. Reduce
/// Motion holds everything still. One instance lives at the shell so it persists
/// unbroken across SET ↔ REST.
struct TimeChamberBackground: View {
    var tier: AuraTier = .dormant
    var assetName: String = ChamberBackground.nebula.assetName
    /// False when the session is covered, backgrounded, or running under Low Power
    /// Mode. The same artwork remains visible, but no TimelineView keeps a display
    /// link alive behind the list or another app.
    var motionEnabled: Bool = true

    @State private var drift = false
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var animationAllowed: Bool {
        motionEnabled && scenePhase == .active && !lowPowerMode && !reduceMotion
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                TimeChamber.void
                heroImage(in: geo.size)
                scrim
                tint
                MoteField(tier: tier, motionEnabled: animationAllowed)
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard animationAllowed else { return }
            // One slow establishing drift, then the session backdrop settles.
            withAnimation(.easeInOut(duration: 26)) {
                drift = true
            }
        }
        .onChange(of: animationAllowed) { _, enabled in
            if enabled {
                drift = false
                withAnimation(.easeInOut(duration: 26)) { drift = true }
            } else {
                drift = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange)) { _ in
                lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }

    private func heroImage(in size: CGSize) -> some View {
        Image(assetName)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: size.width, height: size.height)
            .scaleEffect(animationAllowed ? (drift ? 1.14 : 1.04) : 1.06)
            .offset(y: animationAllowed ? (drift ? -16 : 12) : 0)
            .clipped()
    }

    /// Dark top (header legibility) and dark bottom (slab / readback legibility),
    /// letting the colourful nebula band glow through the middle.
    private var scrim: some View {
        LinearGradient(
            stops: [
                .init(color: TimeChamber.void.opacity(0.92), location: 0.0),
                .init(color: TimeChamber.void.opacity(0.45), location: 0.16),
                .init(color: .clear, location: 0.40),
                .init(color: .clear, location: 0.58),
                .init(color: TimeChamber.void.opacity(0.72), location: 0.82),
                .init(color: TimeChamber.void.opacity(0.96), location: 1.0),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    /// A soft central wash of the aura colour — the chamber breathes with the tier.
    private var tint: some View {
        RadialGradient(
            colors: [tier.color.opacity(0.12 * tier.intensity), .clear],
            center: .center, startRadius: 0, endRadius: 360
        )
        .blendMode(.plusLighter)
    }
}

extension View {
    /// Session-only cosmic backdrop. Pass the live aura tier so the void breathes
    /// with the reading.
    func timeChamberBackground(tier: AuraTier = .dormant) -> some View {
        background(TimeChamberBackground(tier: tier))
    }
}

// MARK: - Mote field (drifting energy specks — flowy depth)

/// A calm field of drifting glowing motes over the void, tinted by the aura.
/// Deterministic tracks (seeded), pure function of time — no per-frame alloc.
/// Reduce Motion renders a faint static scatter.
struct MoteField: View {
    var tier: AuraTier
    /// Caps the specks for sparse ambient uses (Home's realm glow) — nil keeps the
    /// session's full tier-driven density.
    var maxCount: Int? = nil
    /// A static fallback preserves depth without maintaining a display link while
    /// the field is covered or the process is conserving power.
    var motionEnabled: Bool = true

    @State private var spoolBias: CGFloat = 0   // transient inward pull + brighten on tier-up
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var animationAllowed: Bool {
        motionEnabled && scenePhase == .active && !lowPowerMode && !reduceMotion
    }

    var body: some View {
        Group {
            if !animationAllowed {
                Canvas { context, size in
                    for track in Self.tracks.prefix(min(28, maxCount ?? 28)) {
                        let x = track.x * size.width
                        let y = track.baseY * size.height
                        let d = track.size
                        // Reduce Motion: brightness STEP only — no inward drift.
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)),
                                     with: .color(tint(track).opacity(0.30 * (1 + Double(spoolBias) * 0.6))))
                    }
                }
                .allowsHitTesting(false)
            } else {
                // The tracks take 9–24 seconds to cross the field; 12 FPS is visually
                // continuous at that speed and materially lowers workout idle CPU.
                TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { timeline in
                    Canvas { context, size in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        context.blendMode = .plusLighter
                        let count = min(14 + Int(16 * tier.intensity), maxCount ?? .max)
                        let cx = size.width * 0.5
                        let cy = size.height * 0.42   // lens sits a touch above center
                        for track in Self.tracks.prefix(count) {
                            let cycle = t / track.period + track.phase
                            let progress = cycle - cycle.rounded(.down)   // 0→1 rise
                            let fade = sin(progress * .pi)
                            let x = track.x * size.width
                                + sin(t * track.wanderFreq + track.phase * 11) * track.wander
                            let y = size.height * (1.02 - progress * 1.04)
                            // Tier-up inward bias: briefly pull motes toward the core + brighten.
                            let bx = x + (cx - x) * Double(spoolBias) * 0.22
                            let by = y + (cy - y) * Double(spoolBias) * 0.22
                            let d = track.size * (0.8 + 0.5 * tier.intensity)
                            context.fill(
                                Path(ellipseIn: CGRect(x: bx - d / 2, y: by - d / 2, width: d, height: d)),
                                with: .color(tint(track).opacity(fade * 0.5 * (0.5 + tier.intensity / 2) * (1 + Double(spoolBias) * 0.6)))
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .onChange(of: tier) { old, new in
            // Gate on VISIBILITY and power only — deliberately not on `animationAllowed`,
            // which also excludes Reduce Motion and would make the branch below dead code.
            // Reduce Motion still gets the tier-up brightness STEP (the static Canvas
            // fallback reads spoolBias); what it loses is the springy inward drift.
            guard motionEnabled, scenePhase == .active, !lowPowerMode,
                  new.rank > old.rank else { return }
            spoolBias = 1
            if reduceMotion {
                withAnimation(.easeOut(duration: 0.5)) { spoolBias = 0 }
            } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { spoolBias = 0 }
            }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange)) { _ in
                lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }

    /// Most motes take the aura colour; a few stay white "stars" for depth.
    private func tint(_ track: Track) -> Color {
        track.warmth > 0.82 ? .white : (track.warmth > 0.55 ? tier.secondary : tier.color)
    }

    struct Track {
        let x: Double
        let baseY: Double
        let phase: Double
        let period: Double
        let wander: Double
        let wanderFreq: Double
        let size: Double
        let warmth: Double
    }

    static let tracks: [Track] = {
        var rng = SeededGen(seed: 0x71E_C4A3_1234)
        return (0 ..< 48).map { _ in
            Track(
                x: rng.unit(),
                baseY: rng.unit(),
                phase: rng.unit(),
                period: 7 + rng.unit() * 9,
                wander: 4 + rng.unit() * 12,
                wanderFreq: 0.3 + rng.unit() * 0.7,
                size: 1.4 + rng.unit() * 2.6,
                warmth: rng.unit()
            )
        }
    }()
}

/// Minimal seeded LCG for deterministic chrome (never Date / SystemRandom).
struct SeededGen {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func unit() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}

// AuraRing was retired: the ScouterLens replaced it as the numeral frame and the
// last call site went with it (its per-tier spin re-seed also snapped arcs to 0°).

// MARK: - Scouter lens (the DBZ scouter HUD that frames the reading)

/// A scanner is a categorical instrument, not a bundle of tiny slider changes.
/// Identity owns geometry and rhythm only; screen palettes continue to own meaning.
struct ScouterSkin: Equatable, Sendable {
    enum Chassis: String, CaseIterable, Sendable {
        case flameCrown, endlessOrbit, loadSlab, androidShield
        case precisionOptic, labCapsule, momentumSweep, compassDial
    }

    enum Rail: String, CaseIterable, Sendable {
        case heatSteps, orbitPips, loadPlates, twinCalibration
        case precisionRuler, circuitNodes, momentumSlashes, cardinalTicks
    }

    let character: CharacterKey
    let chassis: Chassis
    let rail: Rail
    let frameWeight: Double
    let fullSegmentCount: Int
    let compactSegmentCount: Int
    let scanAngle: Double

    static let vego = ScouterSkin(character: .vego, chassis: .flameCrown,
                                  rail: .heatSteps, frameWeight: 1.05,
                                  fullSegmentCount: 17, compactSegmentCount: 10,
                                  scanAngle: 0)
    static let gosi = ScouterSkin(character: .gosi, chassis: .endlessOrbit,
                                  rail: .orbitPips, frameWeight: 0.95,
                                  fullSegmentCount: 13, compactSegmentCount: 9,
                                  scanAngle: 0)
    static let barok = ScouterSkin(character: .barok, chassis: .loadSlab,
                                   rail: .loadPlates, frameWeight: 1.45,
                                   fullSegmentCount: 12, compactSegmentCount: 8,
                                   scanAngle: 0)
    static let nyra = ScouterSkin(character: .nyra, chassis: .androidShield,
                                  rail: .twinCalibration, frameWeight: 1.15,
                                  fullSegmentCount: 16, compactSegmentCount: 10,
                                  scanAngle: 0)
    static let torren = ScouterSkin(character: .torren, chassis: .precisionOptic,
                                    rail: .precisionRuler, frameWeight: 0.8,
                                    fullSegmentCount: 19, compactSegmentCount: 11,
                                    scanAngle: 0)
    static let luma = ScouterSkin(character: .luma, chassis: .labCapsule,
                                  rail: .circuitNodes, frameWeight: 0.95,
                                  fullSegmentCount: 15, compactSegmentCount: 9,
                                  scanAngle: 0)
    static let zyn = ScouterSkin(character: .zyn, chassis: .momentumSweep,
                                 rail: .momentumSlashes, frameWeight: 0.9,
                                 fullSegmentCount: 16, compactSegmentCount: 10,
                                 scanAngle: 7)
    static let orin = ScouterSkin(character: .orin, chassis: .compassDial,
                                  rail: .cardinalTicks, frameWeight: 1.0,
                                  fullSegmentCount: 16, compactSegmentCount: 8,
                                  scanAngle: 0)

    static func skin(for character: CharacterKey) -> ScouterSkin {
        switch character {
        case .vego: .vego
        case .gosi: .gosi
        case .barok: .barok
        case .nyra: .nyra
        case .torren: .torren
        case .luma: .luma
        case .zyn: .zyn
        case .orin: .orin
        }
    }

    /// Production artwork is deliberately explicit rather than assembled from the
    /// enum's raw value. A renamed character can never silently point at a missing
    /// scanner frame in the workout screen.
    var chassisAssetName: String? {
        switch character {
        case .vego: "ScannerChassisVego"
        case .gosi: "ScannerChassisGosi"
        case .barok: "ScannerChassisBarok"
        case .nyra: "ScannerChassisNyra"
        case .torren: "ScannerChassisTorren"
        case .luma: "ScannerChassisLuma"
        case .zyn: "ScannerChassisZyn"
        // Orin's compass chassis is native SwiftUI geometry below; it is the only
        // scanner that does not need a raster plate.
        case .orin: nil
        }
    }
}

/// The two production scanner footprints. All geometry derives from these protected
/// regions so a future flourish cannot steal space from live workout controls/text.
enum ScannerLayoutMode: Equatable, Sendable {
    case full, compact

    static let workoutCanvas = CGSize(width: 344, height: 236)
    static let workoutReadout = CGRect(x: 22, y: 43, width: 300, height: 150)
    static let compactReference = CGSize(width: 200, height: 76)
    static let compactReadout = CGRect(x: 15, y: 5, width: 170, height: 60)
    /// Actual Home content (number/form/avatar). The larger `compactReadout` remains
    /// dark glass; this tighter rectangle is the no-chrome envelope around glyphs.
    static let compactContent = CGRect(x: 15, y: 10, width: 170, height: 50)

    func readoutRect(in rect: CGRect) -> CGRect {
        let referenceSize: CGSize
        let referenceReadout: CGRect
        switch self {
        case .full:
            referenceSize = Self.workoutCanvas
            referenceReadout = Self.workoutReadout
        case .compact:
            referenceSize = Self.compactReference
            referenceReadout = Self.compactReadout
        }
        let sx = rect.width / referenceSize.width
        let sy = rect.height / referenceSize.height
        return CGRect(x: rect.minX + referenceReadout.minX * sx,
                      y: rect.minY + referenceReadout.minY * sy,
                      width: referenceReadout.width * sx,
                      height: referenceReadout.height * sy)
    }

    func keepOutRect(in rect: CGRect) -> CGRect {
        switch self {
        case .full:
            let readout = readoutRect(in: rect)
            let dx = rect.width * 6 / 344
            let dy = rect.height * 6 / 236
            return readout.insetBy(dx: -dx, dy: -dy).intersection(rect)
        case .compact:
            let sx = rect.width / Self.compactReference.width
            let sy = rect.height / Self.compactReference.height
            let content = CGRect(x: rect.minX + Self.compactContent.minX * sx,
                                 y: rect.minY + Self.compactContent.minY * sy,
                                 width: Self.compactContent.width * sx,
                                 height: Self.compactContent.height * sy)
            return content.insetBy(dx: -3 * sx, dy: -2 * sy).intersection(rect)
        }
    }

    func railRect(in rect: CGRect) -> CGRect {
        switch self {
        case .full:
            return CGRect(x: rect.minX + rect.width * 0.19,
                          y: rect.minY + rect.height * 0.865,
                          width: rect.width * 0.62,
                          height: rect.height * 0.075)
        case .compact:
            return CGRect(x: rect.minX + rect.width * 0.14,
                          y: rect.minY + rect.height * 0.86,
                          width: rect.width * 0.58,
                          height: rect.height * 0.10)
        }
    }
}

/// One honest telemetry contract for the full workout scanner and compact Home
/// scanner. Fractions are canonical and clamped before any character renderer sees
/// them, so visual identity cannot alter the underlying measurement.
struct ScannerTelemetry: Equatable, Sendable {
    enum Mode: Equatable, Sendable { case baseline, tracked }
    enum Transition: Equatable, Sendable { case none, ascended, recalibrated }
    enum Scale: Equatable, Sendable { case generic, workoutCeiling, formProgress }

    let mode: Mode
    let scale: Scale
    let current: Double
    let previous: Double?
    let target: Double?
    let transition: Transition

    init(mode: Mode, scale: Scale = .generic, current: Double, previous: Double? = nil,
         target: Double? = nil, transition: Transition = .none) {
        self.mode = mode
        self.scale = scale
        self.current = min(1, max(0, current.isFinite ? current : 0))
        self.previous = previous.map { min(1, max(0, $0.isFinite ? $0 : 0)) }
        self.target = target.map { min(1, max(0, $0.isFinite ? $0 : 0)) }
        self.transition = transition
    }

    static let preview = ScannerTelemetry(mode: .tracked, scale: .workoutCeiling,
                                           current: 0.68,
                                           previous: 0.54, target: 1)

    /// Workout rail is a literal percentage of the displayed ceiling. A full bar means
    /// the ceiling was reached; overload/PEAK visuals communicate anything beyond it.
    static func workout(current: Int, previous: Int?, ceiling: Int?) -> ScannerTelemetry {
        guard let ceiling, ceiling > 0 else {
            return ScannerTelemetry(mode: .baseline, scale: .workoutCeiling, current: 0)
        }
        let scale = 1 / Double(ceiling)
        return ScannerTelemetry(mode: .tracked, scale: .workoutCeiling,
                                current: Double(max(0, current)) * scale,
                                previous: previous.map { Double(max(0, $0)) * scale },
                                target: 1)
    }

    /// Home uses the current Form as its honest scale. A previous reading from another
    /// rung becomes an explicit edge marker + transition instead of a silent clamp.
    static func home(currentPL: Int, previousPL: Int?) -> ScannerTelemetry {
        let form = UserForm.form(forPL: currentPL)
        let current = form.progress(currentPL)
        guard let previousPL else {
            return ScannerTelemetry(mode: .tracked, scale: .formProgress,
                                    current: current, target: 1)
        }
        let previousForm = UserForm.form(forPL: previousPL)
        if previousForm.index == form.index {
            return ScannerTelemetry(mode: .tracked, scale: .formProgress,
                                    current: current,
                                    previous: form.progress(previousPL), target: 1)
        }
        if previousForm.index < form.index {
            return ScannerTelemetry(mode: .tracked, scale: .formProgress,
                                    current: current,
                                    previous: 0, target: 1, transition: .ascended)
        }
        return ScannerTelemetry(mode: .tracked, scale: .formProgress,
                                current: current,
                                previous: 1, target: 1, transition: .recalibrated)
    }

    func index(for fraction: Double?, count: Int) -> Int? {
        guard let fraction, count > 1 else { return nil }
        return min(count - 1, max(0, Int((fraction * Double(count - 1)).rounded())))
    }
}

/// Eight patron identities use eight chassis silhouettes. They are intentionally
/// wider than their concept-art extremes because the workout content envelope is
/// sacred and identical for everyone.
struct ScouterLensShape: Shape {
    var skin: ScouterSkin = .vego

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        switch skin.chassis {
        case .flameCrown:
            let points: [CGPoint] = [
                point(0.015, 0.50), point(0.04, 0.18), point(0.18, 0.16),
                point(0.24, 0.04), point(0.31, 0.15), point(0.39, 0.015),
                point(0.50, 0.14), point(0.61, 0.015), point(0.69, 0.15),
                point(0.76, 0.04), point(0.82, 0.16), point(0.96, 0.18),
                point(0.985, 0.50), point(0.95, 0.84), point(0.72, 0.96),
                point(0.28, 0.96), point(0.05, 0.84),
            ]
            path.addClosedPolygon(points)
        case .endlessOrbit:
            path.move(to: point(0.015, 0.50))
            path.addCurve(to: point(0.18, 0.07), control1: point(0.02, 0.23), control2: point(0.08, 0.08))
            path.addCurve(to: point(0.77, 0.07), control1: point(0.34, 0.01), control2: point(0.64, 0.01))
            path.addCurve(to: point(0.86, 0.20), control1: point(0.83, 0.07), control2: point(0.88, 0.12))
            path.addCurve(to: point(0.98, 0.36), control1: point(0.82, 0.27), control2: point(0.94, 0.27))
            path.addCurve(to: point(0.985, 0.55), control1: point(1.0, 0.42), control2: point(1.0, 0.49))
            path.addCurve(to: point(0.78, 0.93), control1: point(0.96, 0.81), control2: point(0.89, 0.91))
            path.addCurve(to: point(0.18, 0.93), control1: point(0.60, 0.99), control2: point(0.34, 0.99))
            path.addCurve(to: point(0.015, 0.50), control1: point(0.07, 0.91), control2: point(0.02, 0.73))
            path.closeSubpath()
        case .loadSlab:
            path.addClosedPolygon([
                point(0.01, 0.24), point(0.08, 0.08), point(0.92, 0.08),
                point(0.99, 0.24), point(0.99, 0.76), point(0.92, 0.92),
                point(0.08, 0.92), point(0.01, 0.76),
            ])
        case .androidShield:
            path.addClosedPolygon([
                point(0.025, 0.34), point(0.11, 0.10), point(0.28, 0.04),
                point(0.50, 0.10), point(0.72, 0.04), point(0.89, 0.10),
                point(0.975, 0.34), point(0.94, 0.78), point(0.75, 0.88),
                point(0.50, 0.98), point(0.25, 0.88), point(0.06, 0.78),
            ])
        case .precisionOptic:
            path.addClosedPolygon([
                point(0.01, 0.50), point(0.08, 0.18), point(0.18, 0.12),
                point(0.82, 0.12), point(0.92, 0.18), point(0.99, 0.50),
                point(0.92, 0.82), point(0.82, 0.88), point(0.18, 0.88),
                point(0.08, 0.82),
            ])
        case .labCapsule:
            path.move(to: point(0.02, 0.50))
            path.addCurve(to: point(0.14, 0.10), control1: point(0.02, 0.26), control2: point(0.06, 0.12))
            path.addLine(to: point(0.37, 0.10))
            path.addLine(to: point(0.41, 0.025))
            path.addLine(to: point(0.59, 0.025))
            path.addLine(to: point(0.63, 0.10))
            path.addLine(to: point(0.86, 0.10))
            path.addCurve(to: point(0.98, 0.50), control1: point(0.94, 0.12), control2: point(0.98, 0.26))
            path.addCurve(to: point(0.86, 0.90), control1: point(0.98, 0.74), control2: point(0.94, 0.88))
            path.addLine(to: point(0.63, 0.90))
            path.addLine(to: point(0.59, 0.975))
            path.addLine(to: point(0.41, 0.975))
            path.addLine(to: point(0.37, 0.90))
            path.addLine(to: point(0.14, 0.90))
            path.addCurve(to: point(0.02, 0.50), control1: point(0.06, 0.88), control2: point(0.02, 0.74))
            path.closeSubpath()
        case .momentumSweep:
            path.addClosedPolygon([
                point(0.015, 0.50), point(0.13, 0.14), point(0.80, 0.07),
                point(0.985, 0.18), point(0.94, 0.43), point(0.995, 0.50),
                point(0.95, 0.57), point(0.99, 0.76), point(0.72, 0.92),
                point(0.13, 0.86),
            ])
        case .compassDial:
            path.move(to: point(0.015, 0.50))
            path.addCurve(to: point(0.20, 0.08),
                          control1: point(0.03, 0.24), control2: point(0.09, 0.09))
            path.addCurve(to: point(0.80, 0.08),
                          control1: point(0.36, 0.015), control2: point(0.64, 0.015))
            path.addCurve(to: point(0.985, 0.50),
                          control1: point(0.91, 0.09), control2: point(0.97, 0.24))
            path.addCurve(to: point(0.80, 0.92),
                          control1: point(0.97, 0.76), control2: point(0.91, 0.91))
            path.addCurve(to: point(0.20, 0.92),
                          control1: point(0.64, 0.985), control2: point(0.36, 0.985))
            path.addCurve(to: point(0.015, 0.50),
                          control1: point(0.09, 0.91), control2: point(0.03, 0.76))
            path.closeSubpath()
        }
        return path
    }
}

/// Fill/clip path. The protected rectangle is unioned into every silhouette, making
/// dark glass beneath the complete content stack a geometry-level guarantee.
struct ScannerGlassShape: Shape {
    let skin: ScouterSkin
    let layout: ScannerLayoutMode

    func path(in rect: CGRect) -> Path {
        var path = ScouterLensShape(skin: skin).path(in: rect)
        path.addRect(layout.readoutRect(in: rect))
        return path
    }
}

/// A final-coordinate mask around the protected content. Apply after rotations,
/// offsets and jitter so chrome cannot enter the readability envelope accidentally.
struct ScannerPerimeterMask: Shape {
    let layout: ScannerLayoutMode

    func path(in rect: CGRect) -> Path {
        let keepOut = layout.keepOutRect(in: rect)
        var path = Path()
        if keepOut.minY > rect.minY {
            path.addRect(CGRect(x: rect.minX, y: rect.minY,
                                width: rect.width, height: keepOut.minY - rect.minY))
        }
        if keepOut.maxY < rect.maxY {
            path.addRect(CGRect(x: rect.minX, y: keepOut.maxY,
                                width: rect.width, height: rect.maxY - keepOut.maxY))
        }
        if keepOut.minX > rect.minX {
            path.addRect(CGRect(x: rect.minX, y: keepOut.minY,
                                width: keepOut.minX - rect.minX, height: keepOut.height))
        }
        if keepOut.maxX < rect.maxX {
            path.addRect(CGRect(x: keepOut.maxX, y: keepOut.minY,
                                width: rect.maxX - keepOut.maxX, height: keepOut.height))
        }
        return path
    }
}

/// The concept-sheet workout chassis, rebuilt as a neutral-metal production overlay.
/// The asset owns only industrial hardware; SwiftUI still owns glass, live controls,
/// telemetry, status, color, and motion. Home reuses this exact artwork through
/// `HomeScouterLens`, preserving its native 344:236 aspect at the smaller call site.
struct ScannerChassisArtwork: View {
    let skin: ScouterSkin
    let accentColor: Color
    var material: FrameMaterial = .iron

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let assetName = skin.chassisAssetName {
                    Image(assetName)
                        .renderingMode(.original)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .brightness(-0.08)
                        .contrast(1.06)
                    if material.scannerWashOpacity > 0 {
                        Rectangle()
                            .fill(material.scannerFinish)
                            .opacity(material.scannerWashOpacity)
                            .mask {
                                Image(assetName)
                                    .resizable()
                                    .interpolation(.high)
                                    .frame(width: geo.size.width, height: geo.size.height)
                            }
                            .blendMode(.screen)
                    }
                }

                // The finish is a real unlock layer, independent of the live HUD
                // color. Iron, steel, gold, and prismatic therefore read even when
                // the current set changes the glass from green to amber to red.
                ScouterLensShape(skin: skin)
                    .stroke(material.scannerFinish,
                            style: StrokeStyle(lineWidth: max(1.2, skin.frameWeight * 2.4),
                                               lineCap: .square, lineJoin: .miter))
                ScannerChassisDetailShape(skin: skin)
                    .stroke(material.scannerFinish,
                            style: StrokeStyle(lineWidth: max(0.8, skin.frameWeight * 1.1),
                                               lineCap: .square, lineJoin: .miter))
            }
            .shadow(color: TimeChamber.void.opacity(0.9), radius: 2, y: 1)
            .shadow(color: material.scannerGlow.opacity(0.24), radius: 5)
            .shadow(color: accentColor.opacity(0.10), radius: 4)
        }
        .mask(ScannerPerimeterMask(layout: .full))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Character detail repeated at the chassis scale. The caller perimeter-masks this
/// path, so these deliberately assertive motifs remain impossible to draw over data.
struct ScannerChassisDetailShape: Shape {
    let skin: ScouterSkin

    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
        }
        var path = Path()
        switch skin.chassis {
        case .flameCrown:
            for x in [0.31, 0.50, 0.69] as [CGFloat] {
                path.move(to: point(x - 0.035, 0.16))
                path.addLine(to: point(x, 0.055))
                path.addLine(to: point(x + 0.035, 0.16))
            }
        case .endlessOrbit:
            path.addEllipse(in: rect.insetBy(dx: rect.width * 0.055, dy: rect.height * 0.08))
            path.addEllipse(in: rect.insetBy(dx: rect.width * 0.095, dy: rect.height * 0.13))
        case .loadSlab:
            for y in [0.12, 0.17, 0.83, 0.88] as [CGFloat] {
                path.move(to: point(0.14, y))
                path.addLine(to: point(0.86, y))
            }
        case .androidShield:
            for x in [0.075, 0.115, 0.885, 0.925] as [CGFloat] {
                path.move(to: point(x, 0.24))
                path.addLine(to: point(x, 0.76))
            }
        case .precisionOptic:
            path.move(to: point(0.02, 0.50)); path.addLine(to: point(0.16, 0.50))
            path.move(to: point(0.84, 0.50)); path.addLine(to: point(0.98, 0.50))
            path.move(to: point(0.50, 0.04)); path.addLine(to: point(0.50, 0.15))
            path.move(to: point(0.16, 0.14)); path.addLine(to: point(0.34, 0.045))
        case .labCapsule:
            for center in [point(0.11, 0.18), point(0.89, 0.18),
                           point(0.11, 0.82), point(0.89, 0.82)] {
                path.addEllipse(in: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8))
            }
        case .momentumSweep:
            for offset in [0, 0.035, 0.07] as [CGFloat] {
                path.move(to: point(0.56, 0.10 + offset))
                path.addLine(to: point(0.94, 0.18 + offset))
                path.move(to: point(0.54, 0.90 - offset))
                path.addLine(to: point(0.93, 0.76 - offset))
            }
        case .compassDial:
            path.addEllipse(in: rect.insetBy(dx: rect.width * 0.055,
                                              dy: rect.height * 0.10))
            for x in [0.50] as [CGFloat] {
                path.move(to: point(x, 0.025)); path.addLine(to: point(x, 0.14))
                path.move(to: point(x, 0.86)); path.addLine(to: point(x, 0.975))
            }
            path.move(to: point(0.015, 0.50)); path.addLine(to: point(0.13, 0.50))
            path.move(to: point(0.87, 0.50)); path.addLine(to: point(0.985, 0.50))
            path.move(to: point(0.18, 0.18)); path.addLine(to: point(0.28, 0.28))
            path.move(to: point(0.82, 0.18)); path.addLine(to: point(0.72, 0.28))
            path.move(to: point(0.18, 0.82)); path.addLine(to: point(0.28, 0.72))
            path.move(to: point(0.82, 0.82)); path.addLine(to: point(0.72, 0.72))
        }
        return path
    }
}

private extension FrameMaterial {
    var scannerFinish: AnyShapeStyle {
        switch self {
        case .iron:
            AnyShapeStyle(LinearGradient(
                colors: [Color(white: 0.43), Color(white: 0.22)],
                startPoint: .top, endPoint: .bottom))
        case .steel:
            AnyShapeStyle(LinearGradient(
                colors: [Color(white: 0.82), Color(white: 0.42), Color(white: 0.72)],
                startPoint: .topLeading, endPoint: .bottomTrailing))
        case .gold:
            AnyShapeStyle(LinearGradient(
                colors: [SettColor.saiyanGold, SettColor.etch, SettColor.saiyanGold],
                startPoint: .topLeading, endPoint: .bottomTrailing))
        case .prismatic:
            AnyShapeStyle(AngularGradient(
                colors: [SettColor.heroCyan, Color.white, SettColor.saiyanGold,
                         Color(dynamicLight: 0xB794F6, dark: 0xB794F6),
                         SettColor.heroCyan],
                center: .center))
        }
    }

    var scannerWashOpacity: Double {
        switch self {
        case .iron: 0
        case .steel: 0.16
        case .gold: 0.30
        case .prismatic: 0.34
        }
    }

    var scannerGlow: Color {
        switch self {
        case .iron: SettColor.iron
        case .steel: Color(white: 0.76)
        case .gold: SettColor.saiyanGold
        case .prismatic: SettColor.heroCyan
        }
    }
}

private extension Path {
    mutating func addClosedPolygon(_ points: [CGPoint]) {
        guard let first = points.first else { return }
        move(to: first)
        for point in points.dropFirst() { addLine(to: point) }
        closeSubpath()
    }
}

struct ScannerRailPalette {
    let current: Color
    let previous: Color
    let target: Color
    let inactive: Color
}

/// The one semantic rail used in both scanner sizes. Character renderers vary the
/// glyph, never the ordering: left-to-right is always low-to-high, previous is bone,
/// and the reinforced target wins a marker collision while a separate edge chevron
/// preserves cross-Form direction.
struct ScannerTelemetryRail: View {
    let skin: ScouterSkin
    let telemetry: ScannerTelemetry
    let layout: ScannerLayoutMode
    let palette: ScannerRailPalette
    var milestoneTick: Int = -1
    var milestoneGlow: Double = 0

    var body: some View {
        GeometryReader { geo in
            let canvas = CGRect(origin: .zero, size: geo.size)
            let rail = layout.railRect(in: canvas)
            let count = layout == .full ? skin.fullSegmentCount : skin.compactSegmentCount
            let previousIndex = telemetry.index(for: telemetry.previous, count: count)
            let targetIndex = telemetry.index(for: telemetry.target, count: count)
            let milestoneIndex = milestoneTick >= 0
                ? telemetry.index(for: Double(milestoneTick) / 17, count: count) : nil

            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(palette.inactive.opacity(0.9))
                    .frame(height: layout == .full ? 1.5 : 1)

                if telemetry.mode == .tracked, telemetry.current > 0 {
                    HStack(spacing: 0) {
                        Capsule()
                            .fill(palette.current.opacity(0.72))
                            .frame(width: rail.width * telemetry.current,
                                   height: layout == .full ? 2 : 1.25)
                        Spacer(minLength: 0)
                    }
                }

                if skin.rail == .circuitNodes {
                    Rectangle()
                        .fill(palette.inactive)
                        .frame(height: layout == .full ? 1 : 0.7)
                        .padding(.horizontal, rail.width / CGFloat(max(2, count)))
                }

                HStack(alignment: .bottom, spacing: segmentSpacing) {
                    ForEach(0 ..< count, id: \.self) { index in
                        let fraction = count > 1 ? Double(index) / Double(count - 1) : 0
                        let isTarget = index == targetIndex
                        let isPrevious = index == previousIndex && !isTarget
                        let isMilestone = index == milestoneIndex && milestoneGlow > 0
                        let isLive = telemetry.mode == .tracked
                            && telemetry.current > 0 && fraction <= telemetry.current
                        railGlyph(index: index, count: count,
                                  color: isTarget ? palette.target
                                      : isPrevious ? palette.previous
                                      : isMilestone ? palette.target
                                      : isLive ? palette.current : palette.inactive,
                                  isLive: isLive, isPrevious: isPrevious,
                                  isTarget: isTarget, isMilestone: isMilestone)
                            .brightness(isMilestone ? milestoneGlow * 0.35 : 0)
                            .offset(y: orbitOffset(index: index, count: count))
                            .frame(maxWidth: .infinity, alignment: .bottom)
                    }
                }

                if telemetry.mode == .baseline {
                    HStack(spacing: layout == .full ? 5 : 3) {
                        ForEach(0 ..< 5, id: \.self) { _ in
                            Capsule()
                                .fill(palette.previous.opacity(0.38))
                                .frame(width: layout == .full ? 7 : 4,
                                       height: layout == .full ? 1.5 : 1)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(width: rail.width, height: rail.height, alignment: .bottom)
            .position(x: rail.midX, y: rail.midY)

            if layout == .full {
                Text(legendText)
                    .font(.system(size: 6.5, weight: .heavy, design: .monospaced))
                    .kerning(0.45)
                    .foregroundStyle(palette.previous.opacity(0.88))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .frame(width: rail.width + 30)
                    .background(Capsule().fill(TimeChamber.void.opacity(0.84)))
                    .shadow(color: TimeChamber.void, radius: 1)
                    .position(x: rail.midX,
                              y: min(canvas.maxY - 5, rail.maxY + 8))
            }

            if telemetry.transition != .none {
                ScannerTransitionGlyph(transition: telemetry.transition)
                    .stroke(palette.previous,
                            style: StrokeStyle(lineWidth: layout == .full ? 1.6 : 1.45,
                                               lineCap: .round, lineJoin: .round))
                    .frame(width: layout == .full ? 16 : 13,
                           height: layout == .full ? 10 : 8)
                    .shadow(color: TimeChamber.void.opacity(0.92), radius: 0, y: 1)
                    .shadow(color: palette.previous.opacity(0.28), radius: 2)
                    .position(
                        x: telemetry.transition == .ascended
                            ? max(canvas.minX + 8, rail.minX - (layout == .full ? 13 : 10))
                            : min(canvas.maxX - 8, rail.maxX + (layout == .full ? 13 : 10)),
                        y: rail.midY
                    )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var segmentSpacing: CGFloat {
        switch skin.rail {
        case .loadPlates: layout == .full ? 3 : 2
        case .orbitPips, .circuitNodes, .cardinalTicks: layout == .full ? 4 : 3
        default: layout == .full ? 2 : 1.5
        }
    }

    private var legendText: String {
        guard telemetry.mode == .tracked else {
            return telemetry.scale == .workoutCeiling
                ? "CALIBRATING · SET A CEILING"
                : "CALIBRATING"
        }
        let now = Int((telemetry.current * 100).rounded())
        let previous = telemetry.previous.map { Int(($0 * 100).rounded()) }
        let goal = Int(((telemetry.target ?? 1) * 100).rounded())
        let currentLabel = telemetry.scale == .formProgress ? "FORM" : "OUTPUT"
        let targetLabel = telemetry.scale == .workoutCeiling ? "CEILING" : "NEXT"
        if let previous {
            return "\(currentLabel) \(now)% · LAST \(previous)% · \(targetLabel) \(goal)%"
        }
        return "\(currentLabel) \(now)% · \(targetLabel) \(goal)%"
    }

    private func orbitOffset(index: Int, count: Int) -> CGFloat {
        guard skin.rail == .orbitPips, count > 1 else { return 0 }
        let unit = abs(CGFloat(index) / CGFloat(count - 1) - 0.5) * 2
        return -(layout == .full ? 3 : 1.5) * unit
    }

    @ViewBuilder
    private func railGlyph(index: Int, count: Int, color: Color,
                           isLive: Bool, isPrevious: Bool,
                           isTarget: Bool, isMilestone: Bool) -> some View {
        let marker = isPrevious || isTarget
        let fullHeight: CGFloat = layout == .full ? 9 : 5
        let idleHeight: CGFloat = layout == .full ? 4 : 2.5
        let height = marker ? fullHeight + (isTarget ? 3 : 1)
            : (isLive ? fullHeight : idleHeight) + (isMilestone ? CGFloat(4 * milestoneGlow) : 0)
        switch skin.rail {
        case .heatSteps:
            HeatStepGlyph()
                .fill(color)
                .frame(width: layout == .full ? 7 : 4.5,
                       height: height + CGFloat(index) / CGFloat(max(1, count - 1)) * (layout == .full ? 4 : 2))
        case .orbitPips:
            Circle()
                .fill(color)
                .frame(width: marker ? (layout == .full ? 7 : 5) : (layout == .full ? 5 : 3.5),
                       height: marker ? (layout == .full ? 7 : 5) : (layout == .full ? 5 : 3.5))
                .overlay {
                    if isTarget { Circle().stroke(color, lineWidth: 1).padding(-2) }
                }
        case .loadPlates:
            RoundedRectangle(cornerRadius: 1, style: .continuous)
                .fill(color)
                .frame(width: marker ? (layout == .full ? 10 : 7) : (layout == .full ? 8 : 5.5),
                       height: height)
                .overlay {
                    if marker {
                        RoundedRectangle(cornerRadius: 1, style: .continuous)
                            .stroke(color.opacity(0.9), lineWidth: 1).padding(-2)
                    }
                }
        case .twinCalibration:
            VStack(spacing: layout == .full ? 2 : 1) {
                Rectangle().fill(color).frame(height: marker ? 2 : 1)
                Rectangle().fill(color).frame(height: marker ? 2 : 1)
            }
            .frame(width: layout == .full ? 7 : 4.5, height: height)
        case .precisionRuler:
            Rectangle()
                .fill(color)
                .frame(width: marker ? (layout == .full ? 2.5 : 2) : 1,
                       height: marker || index.isMultiple(of: 4) ? height : height * 0.62)
        case .circuitNodes:
            Circle()
                .fill(color)
                .frame(width: marker ? (layout == .full ? 7 : 5) : (layout == .full ? 5 : 3.5),
                       height: marker ? (layout == .full ? 7 : 5) : (layout == .full ? 5 : 3.5))
                .overlay(Circle().stroke(color.opacity(isLive ? 0.8 : 0.3), lineWidth: 1).padding(-2))
        case .momentumSlashes:
            MomentumSlashGlyph()
                .fill(color)
                .frame(width: marker ? (layout == .full ? 9 : 6) : (layout == .full ? 7 : 4.5),
                       height: height)
        case .cardinalTicks:
            Rectangle()
                .fill(color)
                .frame(width: marker ? (layout == .full ? 8 : 5) : (layout == .full ? 5 : 3.5),
                       height: marker ? (layout == .full ? 8 : 5) : (layout == .full ? 5 : 3.5))
                .rotationEffect(.degrees(index.isMultiple(of: 4) ? 0 : 45))
        }
    }
}

private struct HeatStepGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.width * 0.22, y: rect.minY + rect.height * 0.25))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.42))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct MomentumSlashGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.28, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.28, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// A guarded double-chevron makes a Form-scale reset explicit without adding tiny
/// text. `|>>` at the leading edge = ascended; `<<|` at the trailing edge =
/// recalibrated. The guard keeps the cue legible even at the 76pt Home size.
private struct ScannerTransitionGlyph: Shape {
    let transition: ScannerTelemetry.Transition

    func path(in rect: CGRect) -> Path {
        Path { path in
            switch transition {
            case .none:
                break
            case .ascended:
                path.move(to: CGPoint(x: rect.minX + rect.width * 0.04,
                                      y: rect.minY + rect.height * 0.08))
                path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.04,
                                         y: rect.maxY - rect.height * 0.08))
                for start in [CGFloat(0.18), 0.52] {
                    path.move(to: CGPoint(x: rect.minX + rect.width * start, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.minX + rect.width * (start + 0.28), y: rect.midY))
                    path.addLine(to: CGPoint(x: rect.minX + rect.width * start, y: rect.maxY))
                }
            case .recalibrated:
                path.move(to: CGPoint(x: rect.maxX - rect.width * 0.04,
                                      y: rect.minY + rect.height * 0.08))
                path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.04,
                                         y: rect.maxY - rect.height * 0.08))
                for start in [CGFloat(0.82), 0.48] {
                    path.move(to: CGPoint(x: rect.minX + rect.width * start, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.minX + rect.width * (start - 0.28), y: rect.midY))
                    path.addLine(to: CGPoint(x: rect.minX + rect.width * start, y: rect.maxY))
                }
            }
        }
    }
}

/// Finite acquisition/lock state made visible as a real top rail. It never contains
/// independent controls and never changes the protected geometry.
struct ScannerStatusRail: View {
    let skin: ScouterSkin
    let layout: ScannerLayoutMode
    let progress: CGFloat
    let atPeak: Bool
    let color: Color
    let targetColor: Color

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width * (layout == .full ? 0.28 : 0.20)
            let canvas = CGRect(origin: .zero, size: geo.size)
            let y = layout == .full
                ? layout.keepOutRect(in: canvas).minY - geo.size.height * 3 / 236
                : geo.size.height * 0.025
            HStack(spacing: layout == .full ? 4 : 2) {
                ForEach(0 ..< 5, id: \.self) { index in
                    let lit = progress >= CGFloat(index + 1) / 5
                    RoundedRectangle(cornerRadius: skin.rail == .loadPlates ? 1 : 3,
                                     style: .continuous)
                        .fill((atPeak ? targetColor : color).opacity(lit ? 0.9 : 0.16))
                        .frame(height: layout == .full
                               ? (skin.rail == .loadPlates ? 4 : 2)
                               : 1.5)
                }
            }
            .frame(width: width)
            .position(x: geo.size.width / 2, y: y)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A quiet dark plate directly beneath content. It is deliberately subtle but makes
/// contrast independent of realm artwork, cracks, scanlines, and character geometry.
struct ScannerReadoutScrim: View {
    let layout: ScannerLayoutMode

    var body: some View {
        GeometryReader { geo in
            let rect = layout.readoutRect(in: CGRect(origin: .zero, size: geo.size))
            RoundedRectangle(cornerRadius: layout == .full ? 18 : 8, style: .continuous)
                .fill(TimeChamber.void.opacity(layout == .full ? 0.28 : 0.22))
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ScouterLens: View {
    var tier: AuraTier
    var skin: ScouterSkin = .vego
    var material: FrameMaterial = .iron
    var burstToken: Int = 0
    /// One shared, honest measurement contract. Baseline explicitly renders as
    /// calibration rather than inventing a reassuring half-full gauge.
    var telemetry: ScannerTelemetry = .preview
    /// True when the live reading has crossed the ceiling — flips LOCK→PEAK and
    /// holds the indicator solid (the scouter has locked onto a record).
    var atCeiling: Bool = false
    /// True during the ~0.35 s acquisition sweep on a fresh slot (the player owns the
    /// timing). Fires ONE downward sweep + a searching lock flicker, then the
    /// instrument rests: static scan lines, no sweep, a SOLID lock. Default false so
    /// standalone / preview use renders the settled state, not a screensaver.
    var acquiring: Bool = false
    /// 0…1 — glass strain: how far the live reading sits above the phase "held" band
    /// toward the ceiling. Seeded hairline stress-fractures fade in at this opacity;
    /// past ~0.6 a ~1px buzz creeps in. 0 = pristine glass.
    var overload: Double = 0
    /// Stable per-slot seed for the crack polylines (pass acquireSeed so a set always
    /// cracks the same way). Non-zero fallback for previews.
    var crackSeed: UInt64 = 0x5E77_C4A6_0F13
    /// One-shot milestone highlight: `milestoneTick` is the gauge tick (0…17) to
    /// brighten as the reading crosses a round-hundred below the ceiling; `milestoneGlow`
    /// (1→0, animated by the caller) fades it. −1 / 0 = none.
    var milestoneTick: Int = -1
    var milestoneGlow: Double = 0
    /// One subtle slash per earned badge on the lower rail; capped so the rail
    /// remains an instrument detail rather than a second trophy case.
    var etchedBadgeCount: Int = 0

    @State private var flare: CGFloat = 0
    @State private var sweepPhase: CGFloat = 0  // one-shot acquisition sweep travel (0→1)
    @State private var blink = false            // lock flicker — only while acquiring
    @State private var spoolGlow: CGFloat = 0   // rim/bloom overshoot on an upward tier change
    @State private var crackFlash: Double = 0   // extra crack brightness on a PR crossing
    @State private var crackJitter: CGFloat = 0 // ~1px seeded strain buzz past 0.6 overload
    @State private var blinkTask: Task<Void, Never>?
    @State private var crackJitterTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let glassShape = ScannerGlassShape(skin: skin, layout: .full)
        ZStack {
            // Soft aura bloom — charged phosphor (a held win glows brighter than idle),
            // brightening on inhale/burst (flare) and on a tier-up spool (spoolGlow).
            glassShape.fill(tier.phosphor.opacity(0.16 * tier.intensity + Double(abs(flare)) * 0.25 + Double(abs(spoolGlow)) * 0.20))
                .blur(radius: 26)
                .scaleEffect(1.06 + flare * 0.06 + spoolGlow * 0.05)

            // Glass: dark core (legibility) warming to the scouter hue at the edges.
            glassShape.fill(
                RadialGradient(
                    colors: [TimeChamber.void.opacity(0.82),
                             TimeChamber.void.opacity(0.5),
                             tier.phosphor.opacity(0.10 + 0.14 * tier.rimOpacity)],
                    center: .center, startRadius: 6, endRadius: 240
                )
            )

            // Hardware sits below every live acquisition/strain effect. Both are
            // perimeter-masked, so the motion reads across metal without touching
            // workout controls or copy.
            ScannerChassisArtwork(skin: skin, accentColor: tier.color,
                                  material: material)

            ZStack {
                scanLines
                sweepBar
            }
            .rotationEffect(.degrees(skin.scanAngle))
            .scaleEffect(1.1)
            .clipShape(glassShape)
            .mask(ScannerPerimeterMask(layout: .full))
            GeometryReader { geo in crackLayer(in: geo.size) }
                .clipShape(glassShape)
                .mask(ScannerPerimeterMask(layout: .full))
            ScannerTelemetryRail(
                skin: skin, telemetry: telemetry, layout: .full,
                palette: ScannerRailPalette(current: tier.color.opacity(0.92),
                                             previous: SettColor.bone,
                                             target: tier.secondary,
                                             inactive: tier.color.opacity(0.16)),
                milestoneTick: milestoneTick, milestoneGlow: milestoneGlow
            )
            ScannerStatusRail(skin: skin, layout: .full,
                              progress: acquiring ? sweepPhase : 1,
                              atPeak: atCeiling, color: tier.color,
                              targetColor: tier.secondary)
            targetBrackets
                .mask(ScannerPerimeterMask(layout: .full))
            ScannerReadoutScrim(layout: .full)
            lockIndicator
                .mask(ScannerPerimeterMask(layout: .full))
            badgeEtchings
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: tier) { old, new in
            guard new.rank > old.rank else { return }
            spoolUp()
        }
        .onChange(of: burstToken) { _, _ in
            guard !reduceMotion else { return }
            // Gather (inhale — contract + brighten), then detonate (snap out + settle).
            withAnimation(.easeIn(duration: 0.14)) { flare = -0.3 }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(140))
                flare = 1
                withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { flare = 0 }
            }
        }
        .onChange(of: acquiring) { _, isAcquiring in
            blinkTask?.cancel()
            guard !reduceMotion else { return }
            if isAcquiring {
                // One downward sweep — the scouter reading the fresh target.
                sweepPhase = 0
                withAnimation(.linear(duration: 0.35)) { sweepPhase = 1 }
                // A short finite search flicker; acquisition itself is a finite beat,
                // so an unbounded animation would only waste render work.
                blink = false
                blinkTask = Task { @MainActor in
                    for _ in 0 ..< 4 {
                        try? await Task.sleep(for: .milliseconds(75))
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeInOut(duration: 0.06)) { blink.toggle() }
                    }
                }
            } else {
                // Settle the finite search flicker.
                withAnimation(.easeOut(duration: 0.12)) { blink = false }
            }
        }
        .onChange(of: overload > 0.6) { _, straining in
            crackJitterTask?.cancel()
            guard !reduceMotion else { return }
            if straining {
                crackJitter = 0
                crackJitterTask = Task { @MainActor in
                    for step in 0 ..< 6 {
                        try? await Task.sleep(for: .milliseconds(65))
                        guard !Task.isCancelled else { return }
                        withAnimation(.linear(duration: 0.045)) {
                            crackJitter = step.isMultiple(of: 2) ? 1 : -1
                        }
                    }
                    withAnimation(.easeOut(duration: 0.08)) { crackJitter = 0 }
                }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { crackJitter = 0 }
            }
        }
        .onChange(of: atCeiling) { _, isPeak in
            guard !reduceMotion, isPeak else { return }   // PR crossing: flash then reform
            crackFlash = 0.7
            withAnimation(.easeOut(duration: 0.5)) { crackFlash = 0 }
        }
        .onDisappear {
            blinkTask?.cancel()
            crackJitterTask?.cancel()
        }
    }

    /// Rim + bloom overshoot on an upward tier change.
    /// Composes additively with the burst `flare`.
    private func spoolUp() {
        guard !reduceMotion else {
            // Reduce Motion: an instant brightness STEP (no withAnimation — spoolGlow
            // also feeds the bloom scale + rim geometry, which must not TWEEN under RM).
            spoolGlow = 1
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                spoolGlow = 0
            }
            return
        }
        spoolGlow = 1
        withAnimation(.spring(response: 0.5, dampingFraction: 0.5)) { spoolGlow = 0 }
    }

    /// LOCK dot: SOLID at rest (locked) and at PEAK; a fast flicker only while a fresh
    /// read is being acquired. Reduce Motion holds it solid.
    private var lockDotOpacity: Double {
        if atCeiling || reduceMotion { return 1 }
        if acquiring { return blink ? 1 : 0.25 }
        return 1
    }

    /// SCAN (searching) while acquiring, LOCK once settled, PEAK at the ceiling.
    private var lockCaption: String {
        if atCeiling { return "PEAK" }
        if acquiring { return "SCAN" }
        return telemetry.mode == .baseline ? "BASE" : "LOCK"
    }

    /// Faint horizontal scan lines — a STATIC phosphor grid (no drift at rest).
    private var scanLines: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let spacing: CGFloat = 13
            let count = Int(h / spacing) + 2
            ForEach(0 ..< count, id: \.self) { i in
                Rectangle()
                    .fill(tier.color.opacity(0.10))
                    .frame(height: 1)
                    .offset(y: CGFloat(i) * spacing - spacing)
            }
        }
    }

    /// A bright bar sweeping down the lens — the scanner reading the target. A ONE-SHOT
    /// tied to acquisition (visible only while `acquiring`); at rest it's hidden.
    private var sweepBar: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(LinearGradient(colors: [.clear, tier.secondary.opacity(0.55), .clear],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 2)
                .shadow(color: tier.color.opacity(0.8), radius: 6)
                .offset(y: sweepPhase * (geo.size.height - 2))
                .opacity(acquiring ? 1 : 0)
        }
    }

    /// A few seeded hairline fractures across the glass — deterministic polylines from
    /// `crackSeed`, so a given set always cracks identically (pure, no Date/random).
    private func crackPath(in size: CGSize) -> Path {
        var rng = SeededGen(seed: crackSeed | 1)
        var path = Path()
        for _ in 0 ..< 5 {                       // 5 strands
            var pt = CGPoint(x: rng.unit() * size.width, y: rng.unit() * size.height)
            path.move(to: pt)
            var dir = rng.unit() * 2 * .pi
            let kinks = 3 + Int(rng.unit() * 3)  // 3…5
            for _ in 0 ..< kinks {
                let len = (0.10 + rng.unit() * 0.16) * size.width
                dir += (rng.unit() - 0.5) * 1.1
                pt = CGPoint(x: pt.x + cos(dir) * len, y: pt.y + sin(dir) * len)
                path.addLine(to: pt)
                if rng.unit() > 0.6 {            // short branch fork
                    let bl = (0.05 + rng.unit() * 0.08) * size.width
                    let bd = dir + (rng.unit() - 0.5) * 1.6
                    path.addLine(to: CGPoint(x: pt.x + cos(bd) * bl, y: pt.y + sin(bd) * bl))
                    path.move(to: pt)
                }
            }
        }
        return path
    }

    /// Stress-fracture overlay: a dark hairline channel + a hot aura-hued edge, faded in
    /// by `overload`, brightened by `crackFlash` on a PR, buzzed ~1px by `crackJitter`.
    /// Reduce Motion → static at `overload` opacity, no offset.
    private func crackLayer(in size: CGSize) -> some View {
        let base = crackPath(in: size)
        return ZStack {
            base.stroke(TimeChamber.void.opacity(0.9),
                        style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            base.stroke(tier.secondary.opacity(0.85),
                        style: StrokeStyle(lineWidth: 0.6, lineCap: .round, lineJoin: .round))
                .shadow(color: tier.color.opacity(0.7), radius: 2 + crackFlash * 4)
        }
        .opacity(min(1, overload + crackFlash))
        .offset(x: reduceMotion ? 0 : crackJitter, y: reduceMotion ? 0 : crackJitter * 0.6)
        .animation(.easeOut(duration: 0.3), value: overload)
        .allowsHitTesting(false)
    }

    /// Small corner target brackets inside the top corners — the reticle.
    private var targetBrackets: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let bounds = ScouterLensShape(skin: skin).path(in: rect).boundingRect
            CornerReticle(arm: 12)
                .stroke(tier.color.opacity(0.5),
                        lineWidth: 1.5 * CGFloat(min(1.8, max(0.6, skin.frameWeight))))
                .frame(width: max(1, bounds.width - 88), height: max(1, bounds.height - 36))
                .position(x: bounds.midX, y: bounds.midY)
        }
    }

    /// A blinking lock light + "LOCK" caption at the top of the lens — the scouter
    /// has a target. Top-centre so it always sits fully inside the glass.
    private var lockIndicator: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            let bounds = ScouterLensShape(skin: skin).path(in: rect).boundingRect
            let keepOut = ScannerLayoutMode.full.keepOutRect(in: rect)
            HStack(spacing: 4) {
                Circle()
                    .fill(tier.color)
                    .frame(width: 5, height: 5)
                    .shadow(color: tier.color, radius: 3)
                    .opacity(lockDotOpacity)
                Text(lockCaption)
                    .font(.system(size: 7, weight: .bold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(tier.color.opacity(0.85))
            }
            // Generated metal varies from near-black recesses to silver highlights.
            // A tiny instrument plate keeps SCAN/LOCK/PEAK readable on every chassis
            // without moving it into the protected control area.
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background {
                Capsule(style: .continuous)
                    .fill(TimeChamber.void.opacity(0.88))
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(tier.color.opacity(0.28), lineWidth: 0.6)
                    }
            }
            .position(x: bounds.midX,
                      y: min(bounds.minY + 16, keepOut.minY - 17))
        }
    }

    /// Accumulated history cut into the lower rim. Iron-on-phosphor keeps it nearly
    /// subliminal; the cap of twelve matches the halo's legible orbit capacity.
    private var badgeEtchings: some View {
        GeometryReader { geo in
            let count = min(12, max(0, etchedBadgeCount))
            let rect = CGRect(origin: .zero, size: geo.size)
            let bounds = ScouterLensShape(skin: skin).path(in: rect).boundingRect
            HStack(spacing: 3) {
                ForEach(0 ..< count, id: \.self) { _ in
                    Rectangle()
                        .fill(SettColor.iron.opacity(0.86))
                        .frame(width: 1.25, height: 5)
                        .rotationEffect(.degrees(28))
                }
            }
            .position(x: bounds.midX, y: bounds.maxY - 3)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Legacy compact vector renderer retained for focused geometry comparisons. Shipping
/// Home uses `HomeScouterLens` so its identity exactly matches the workout chassis.
struct CompactScouterLens: View {
    let skin: ScouterSkin
    var material: FrameMaterial = .iron
    let telemetry: ScannerTelemetry
    let acquiring: Bool
    let scanComplete: Bool

    @State private var sweep: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let outline = ScouterLensShape(skin: skin)
        let glass = ScannerGlassShape(skin: skin, layout: .compact)
        ZStack {
            glass.fill(
                RadialGradient(colors: [TimeChamber.void.opacity(0.92),
                                        TimeChamber.void.opacity(0.70),
                                        SettColor.heroCyan.opacity(0.10)],
                               center: .center, startRadius: 3, endRadius: 140)
            )

            GeometryReader { geo in
                let spacing: CGFloat = 9
                let count = Int(geo.size.height / spacing) + 2
                ZStack(alignment: .top) {
                    ForEach(0 ..< count, id: \.self) { index in
                        Rectangle()
                            .fill(SettColor.heroCyan.opacity(0.065))
                            .frame(height: 1)
                            .offset(y: CGFloat(index) * spacing - spacing)
                    }
                    if acquiring && !reduceMotion {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear,
                                                         SettColor.heroCyan.opacity(0.62),
                                                         .clear],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(height: 2)
                            .shadow(color: SettColor.heroCyan.opacity(0.6), radius: 3)
                            .offset(y: sweep * max(0, geo.size.height - 2))
                    }
                }
                .rotationEffect(.degrees(skin.scanAngle))
            }
            .clipShape(glass)
            .mask(ScannerPerimeterMask(layout: .compact))

            ScannerChassisDetailShape(skin: skin)
                .stroke(material.scannerFinish,
                        style: StrokeStyle(lineWidth: max(0.7, skin.frameWeight * 0.8),
                                           lineCap: .square, lineJoin: .miter))
                .mask(ScannerPerimeterMask(layout: .compact))

            ScannerTelemetryRail(
                skin: skin, telemetry: telemetry, layout: .compact,
                palette: ScannerRailPalette(current: SettColor.heroCyan.opacity(0.92),
                                             previous: SettColor.bone,
                                             target: SettColor.bone.opacity(0.95),
                                             inactive: SettColor.heroCyan.opacity(0.15))
            )
            ScannerStatusRail(skin: skin, layout: .compact,
                              progress: acquiring ? sweep : 1,
                              atPeak: scanComplete || telemetry.transition == .ascended,
                              color: SettColor.heroCyan,
                              targetColor: SettColor.bone)
            ScannerReadoutScrim(layout: .compact)

            outline.stroke(material.scannerFinish,
                           style: StrokeStyle(lineWidth: max(0.8, 1.15 * skin.frameWeight),
                                              lineJoin: .round))
                .shadow(color: material.scannerGlow.opacity(0.30), radius: 4)
                .mask(ScannerPerimeterMask(layout: .compact))
            outline.stroke(SettColor.heroCyan.opacity(0.18), lineWidth: 0.7)
                .padding(3)
                .mask(ScannerPerimeterMask(layout: .compact))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if acquiring { startSweep() } }
        .onChange(of: acquiring) { _, isAcquiring in
            if isAcquiring { startSweep() }
        }
    }

    private func startSweep() {
        guard !reduceMotion else { return }
        sweep = 0
        withAnimation(.linear(duration: 0.50)) { sweep = 1 }
    }
}

/// Home's readable production scanner. It uses the exact same generated chassis and
/// 344 × 236 geometry as the workout scanner, scaled proportionally by its caller.
/// This keeps every patron—including Luma's paired sensor capsule—visually identical
/// across surfaces while Home retains cyan instrument semantics.
struct HomeScouterLens: View {
    let skin: ScouterSkin
    var material: FrameMaterial = .iron
    let telemetry: ScannerTelemetry
    let acquiring: Bool
    let scanComplete: Bool

    @State private var sweep: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let outline = ScouterLensShape(skin: skin)
        let glass = ScannerGlassShape(skin: skin, layout: .full)
        ZStack {
            glass.fill(
                RadialGradient(colors: [TimeChamber.void.opacity(0.94),
                                        TimeChamber.void.opacity(0.72),
                                        SettColor.heroCyan.opacity(0.10)],
                               center: .center, startRadius: 4, endRadius: 180)
            )

            ScannerChassisArtwork(skin: skin, accentColor: SettColor.heroCyan,
                                  material: material)

            GeometryReader { geo in
                let spacing: CGFloat = max(6, geo.size.height / 18)
                let count = Int(geo.size.height / spacing) + 2
                ZStack(alignment: .top) {
                    ForEach(0 ..< count, id: \.self) { index in
                        Rectangle()
                            .fill(SettColor.heroCyan.opacity(0.055))
                            .frame(height: 1)
                            .offset(y: CGFloat(index) * spacing - spacing)
                    }
                    if acquiring && !reduceMotion {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear,
                                                         SettColor.heroCyan.opacity(0.62),
                                                         .clear],
                                                 startPoint: .leading,
                                                 endPoint: .trailing))
                            .frame(height: 2)
                            .shadow(color: SettColor.heroCyan.opacity(0.6), radius: 3)
                            .offset(y: sweep * max(0, geo.size.height - 2))
                    }
                }
                .rotationEffect(.degrees(skin.scanAngle))
            }
            .clipShape(glass)
            .mask(ScannerPerimeterMask(layout: .full))

            ScannerTelemetryRail(
                skin: skin, telemetry: telemetry, layout: .full,
                palette: ScannerRailPalette(current: SettColor.heroCyan.opacity(0.94),
                                             previous: SettColor.bone,
                                             target: SettColor.bone.opacity(0.98),
                                             inactive: SettColor.heroCyan.opacity(0.15))
            )
            ScannerStatusRail(skin: skin, layout: .full,
                              progress: acquiring ? sweep : 1,
                              atPeak: scanComplete || telemetry.transition == .ascended,
                              color: SettColor.heroCyan,
                              targetColor: SettColor.bone)
            ScannerReadoutScrim(layout: .full)

            outline.stroke(material.scannerFinish,
                           style: StrokeStyle(lineWidth: max(0.7, skin.frameWeight * 0.65),
                                              lineJoin: .round))
                .opacity(0.72)
                .mask(ScannerPerimeterMask(layout: .full))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if acquiring { startSweep() } }
        .onChange(of: acquiring) { _, isAcquiring in
            if isAcquiring { startSweep() }
        }
    }

    private func startSweep() {
        guard !reduceMotion else { return }
        sweep = 0
        withAnimation(.linear(duration: 0.50)) { sweep = 1 }
    }
}

#if DEBUG
/// Scanner tuning/QA surface. `SETT_DEBUG_SCANNERSKIN=1` opens it; passing a patron
/// raw value (for example `zyn`) seeds the live controls from that patron's tuple.
/// The matrix is the visual gate: seven skins, the four outcome colours, one family.
struct ScannerSkinLab: View {
    private struct TierSample: Identifiable {
        let name: String
        let tier: AuraTier
        var id: String { name }
    }

    @State private var selectedCharacter: CharacterKey
    @State private var showsKeepOut = true

    private let tiers: [TierSample] = [
        TierSample(name: "HOLD", tier: .base),
        TierSample(name: "BEAT", tier: .ascended),
        TierSample(name: "PEAK", tier: .radiant),
        TierSample(name: "DOWN", tier: .fatigued),
    ]

    init() {
        let raw = ProcessInfo.processInfo.environment["SETT_DEBUG_SCANNERSKIN"] ?? ""
        let character = CharacterKey(rawValue: raw) ?? .vego
        _selectedCharacter = State(initialValue: character)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                labHeader
                liveEditor
                compactMatrix
                familyMatrix
            }
            .padding(14)
        }
        .dungeonBackground()
        .preferredColorScheme(.dark)
    }

    private var labHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SCANNER LAB")
                .font(.system(size: 16, weight: .heavy, design: .monospaced))
                .kerning(2)
                .foregroundStyle(SettColor.bone)
            Text("CATEGORICAL CHASSIS · PROTECTED READOUT QA")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .kerning(1.2)
                .foregroundStyle(SettColor.ash)
        }
    }

    private var liveEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Eyebrow("FULL FIT · 344 × 236")
                Spacer()
                Picker("Patron", selection: $selectedCharacter) {
                    ForEach(CharacterKey.allCases, id: \.self) { character in
                        Text(shortName(character)).tag(character)
                    }
                }
                .pickerStyle(.menu)
                .tint(SettColor.heroCyan)
                Toggle("SAFE", isOn: $showsKeepOut)
                    .labelsHidden()
                    .tint(TimeChamber.scouterRed)
            }

            ScrollView(.horizontal, showsIndicators: true) {
                workoutFixture(character: selectedCharacter)
                    .padding(.horizontal, 4)
            }
            Text("WORST-CASE CONTENT · 44PT CONTROLS · BASE/LAST/CEILING/OVERFLOW")
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .kerning(0.8)
                .foregroundStyle(SettColor.ash)
        }
        .settCard()
    }

    private func workoutFixture(character: CharacterKey) -> some View {
        let skin = ScouterSkin.skin(for: character)
        return ZStack {
            ScouterLens(tier: .base, skin: skin, telemetry: .preview,
                        etchedBadgeCount: 8)
                .frame(width: 344, height: 236)
            VStack(spacing: 5) {
                fixtureRow(value: "999.9", unit: "LB")
                VStack(spacing: 1) {
                    HStack(spacing: 5) {
                        Text("PWR")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .kerning(2)
                            .foregroundStyle(TimeChamber.scouterGreen)
                        Text("12345")
                            .font(.system(size: 27, weight: .heavy, design: .monospaced))
                            .foregroundStyle(TimeChamber.scouterGreen)
                        Text("+999")
                            .font(.system(size: 13, weight: .heavy, design: .monospaced))
                            .foregroundStyle(TimeChamber.scouterGreen)
                    }
                    Text("LAST 9999   CEILING 12345")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .kerning(1)
                        .foregroundStyle(SettColor.bone.opacity(0.72))
                }
                fixtureRow(value: "99", unit: "REPS")
            }
            .frame(width: 300, height: 150)
            if showsKeepOut {
                let rect = ScannerLayoutMode.full.keepOutRect(
                    in: CGRect(origin: .zero, size: ScannerLayoutMode.workoutCanvas))
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(TimeChamber.scouterRed.opacity(0.8),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(width: rect.width, height: rect.height)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: 344, height: 236)
    }

    private func fixtureRow(value: String, unit: String) -> some View {
        HStack(spacing: 12) {
            fixtureButton("minus")
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(value)
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(unit)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(SettColor.ash)
            }
            fixtureButton("plus")
        }
    }

    private func fixtureButton(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(SettColor.bone)
            .frame(width: 44, height: 44)
            .background(Circle().fill(TimeChamber.void.opacity(0.55)))
            .overlay(Circle().strokeBorder(SettColor.iron, lineWidth: 1))
    }

    private var compactMatrix: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("HOME FIT · 214 × 147 · 344:236")
            ScrollView(.horizontal, showsIndicators: true) {
                HStack(spacing: 12) {
                    ForEach(compactCharacters, id: \.self) { character in
                        VStack(spacing: 5) {
                            homeFixture(character: character)
                            Text(shortName(character).uppercased())
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundStyle(SettColor.bone)
                        }
                    }
                }
            }
        }
        .settCard()
    }

    /// Mirrors Home's production call site at an exact 344:236 aspect. Keeping this
    /// fixture proportional catches identity regressions in generated chassis artwork,
    /// especially Luma's paired sensor capsule, before they reach the overview.
    private func homeFixture(character: CharacterKey) -> some View {
        let width: CGFloat = 214
        let height = width * 236 / 344
        return ZStack {
            HomeScouterLens(skin: ScouterSkin.skin(for: character),
                            telemetry: .home(currentPL: 18_750,
                                             previousPL: 17_900),
                            acquiring: false, scanComplete: false)
                .frame(width: width, height: height)
            HStack(alignment: .center, spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("18,750")
                        .font(.system(size: 34, weight: .heavy,
                                      design: .rounded).italic())
                        .monospacedDigit()
                        .foregroundStyle(Aura.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.46)
                    Text("ZENITH")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .foregroundStyle(SettColor.heroCyan)
                }
                Spacer(minLength: 0)
                CharacterAvatarView(character: character, tier: .base, size: 42)
                    .shadow(color: SettColor.heroCyan.opacity(0.3), radius: 4)
            }
            .frame(width: width * 300 / 344,
                   height: height * 150 / 236)
        }
        .frame(width: width, height: height)
    }

    private var familyMatrix: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow("FAMILY GATE · 7 PATRONS × 4 TIERS")
            ScrollView(.horizontal, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("").frame(width: 64)
                        ForEach(tiers) { item in
                            Text(item.name)
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .kerning(1)
                                .foregroundStyle(item.tier.color)
                                .frame(width: 144)
                        }
                    }
                    ForEach(CharacterKey.allCases, id: \.self) { character in
                        HStack(spacing: 8) {
                            Text(shortName(character).uppercased())
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(SettColor.bone)
                                .frame(width: 64, alignment: .leading)
                            ForEach(tiers) { item in
                                ScouterLens(tier: item.tier,
                                            skin: ScouterSkin.skin(for: character),
                                            telemetry: .preview, etchedBadgeCount: 8)
                                    .frame(width: 144, height: 92)
                            }
                        }
                    }
                }
            }
        }
        .settCard()
    }

    /// Keep the selected patron first so one screenshot exercises that patron at both
    /// production footprints without requiring horizontal scrolling in the QA harness.
    private var compactCharacters: [CharacterKey] {
        [selectedCharacter] + CharacterKey.allCases.filter { $0 != selectedCharacter }
    }

    private func shortName(_ character: CharacterKey) -> String {
        switch character {
        case .vego: "Vego"
        case .gosi: "Gosi"
        case .barok: "Barok"
        case .nyra: "Nyra"
        case .torren: "Torren"
        case .luma: "Luma"
        case .zyn: "Zyn"
        case .orin: "Orin"
        }
    }
}
#endif

// MARK: - Ki convergence (inward speck rush that hands off to the burst)

/// A one-shot inward particle layer: on `burstToken` a seeded ring of specks rushes
/// INTO the lens centre over ~260 ms, then cuts out exactly as the outward `flare`
/// detonates (snaps to +1 at ~140 ms in ScouterLens) — restoring a true
/// "gather → detonate" on LOG. Pure Core-Animation: ONE shared `converge` value,
/// per-speck deterministic tracks read through pow() — no TimelineView, no Date, no
/// random. Reduce Motion renders NOTHING.
struct KiConvergence: View {
    var tier: AuraTier
    var burstToken: Int = 0
    /// Stable seed so the speck ring is identical across recomputes (slot-derived).
    var seed: UInt64 = 0

    @State private var converge: CGFloat = 0   // 0 = out on the ring, 1 = arrived
    @State private var visible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Density scales with the tier — a PR pulls in more ki than a hold (10…20).
    private var count: Int { 10 + Int(10 * tier.intensity) }

    var body: some View {
        if reduceMotion {
            Color.clear   // renders nothing; no ForEach / no per-frame work
        } else {
            GeometryReader { geo in
                let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                // Ring radius: just outside the numeral block, inside the rim.
                let ringR = min(geo.size.width, geo.size.height) * 0.46
                ZStack {
                    ForEach(0 ..< count, id: \.self) { i in
                        let s = Self.speck(i, seed: seed)
                        // pow() staggers arrival off the single shared `converge`.
                        let f = CGFloat(pow(Double(converge), Double(s.speed)))
                        let pos = CGPoint(x: c.x + s.dir.dx * ringR * (1 - f),
                                          y: c.y + s.dir.dy * ringR * (1 - f))
                        Circle()
                            .fill(s.warm ? tier.secondary : tier.color)
                            .frame(width: s.size, height: s.size)
                            .shadow(color: tier.color.opacity(0.8), radius: 2)
                            .scaleEffect(0.6 + 0.4 * f)          // tightens as it nears centre
                            .opacity(visible ? Double(1 - f) * s.bright : 0)
                            .position(pos)
                            .blur(radius: 0.4)
                    }
                }
                .blendMode(.plusLighter)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: burstToken) { _, _ in fire() }
        }
    }

    private func fire() {
        guard !reduceMotion else { return }
        // Snap the ring to its outer start, fully lit, then rush inward.
        converge = 0
        visible = true
        withAnimation(.easeIn(duration: 0.26)) { converge = 1 }
        // Cut visibility as the outward detonation takes over (flare → +1 at ~140 ms),
        // so the inward layer never fights the expansion.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            withAnimation(.easeOut(duration: 0.12)) { visible = false }
        }
    }

    private struct Speck {
        let dir: CGVector   // unit-ish direction centre → ring point (elliptical jitter)
        let size: CGFloat
        let speed: CGFloat  // pow exponent — >1 arrives later, <1 earlier
        let bright: Double
        let warm: Bool
    }

    private static func speck(_ i: Int, seed: UInt64) -> Speck {
        var rng = SeededGen(seed: seed &+ UInt64(i) &* 0x9E37_79B9_7F4A_7C15)
        let angle = rng.unit() * 2 * .pi
        let radiusJitter = 0.85 + rng.unit() * 0.30    // 0.85…1.15 (elliptical ring)
        let dir = CGVector(dx: cos(angle) * radiusJitter, dy: sin(angle) * radiusJitter)
        let size = 2.0 + rng.unit() * 3.0              // 2…5 pt
        let speed = 0.8 + rng.unit() * 0.6             // 0.8…1.4 arrival stagger
        let bright = 0.6 + rng.unit() * 0.4
        let warm = rng.unit() > 0.6                    // a few take the hotter secondary hue
        return Speck(dir: dir, size: size, speed: CGFloat(speed), bright: bright, warm: warm)
    }
}

// MARK: - Transformation burst (full-screen power-up flash on a win)

/// A one-shot radial flash + expanding ring in the tier colour, fired on a
/// beat/PR log — the transformation. Drive by bumping `token`. Reduce Motion:
/// a brief static wash, no expansion.
struct TransformationBurst: View {
    var tier: AuraTier
    var token: Int

    @State private var flash: Double = 0
    @State private var ring: CGFloat = 0
    @State private var ringOpacity: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let maxDim = max(geo.size.width, geo.size.height)
            ZStack {
                RadialGradient(colors: [tier.secondary.opacity(flash),
                                        tier.color.opacity(flash * 0.5), .clear],
                               center: .center, startRadius: 0, endRadius: maxDim * 0.7)
                    .blendMode(.plusLighter)
                Circle()
                    .stroke(tier.secondary.opacity(ringOpacity), lineWidth: 3)
                    .frame(width: maxDim * ring, height: maxDim * ring)
                    .blur(radius: 1.5)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: token) { _, _ in fire() }
    }

    private func fire() {
        if reduceMotion {
            flash = 0.35 * tier.intensity
            withAnimation(.easeOut(duration: 0.4)) { flash = 0 }
            return
        }
        flash = 0.55 * tier.intensity
        ring = 0.1
        ringOpacity = 0.9 * tier.intensity
        withAnimation(.easeOut(duration: 0.55)) { flash = 0 }
        withAnimation(.easeOut(duration: 0.7)) {
            ring = 1.3
            ringOpacity = 0
        }
    }
}

// MARK: - Realm doorway card (Home launch card + Train routine rows, ONE recipe)

/// A full-bleed chamber-realm image with a leading legibility gradient — the
/// "doorway" card Home's launch card, its first-run twin, and Train's routine
/// rows all hand-rolled separately. `emphasized` adds the cyan rim + corner-tick
/// reticle + a slow Ken-Burns drift and marks THE one next action (Home);
/// the quiet variant (white hairline, static art) is for list rows.
struct RealmDoorwayCard<Content: View, Accessory: View>: View {
    let asset: String
    var emphasized: Bool = false
    var height: CGFloat = 124
    @ViewBuilder var content: () -> Content
    @ViewBuilder var accessory: () -> Accessory

    @State private var drifting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Image(asset)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .scaleEffect(artScale)
            // Legibility: darker on the text side, easing to reveal the realm.
            LinearGradient(colors: [.black.opacity(0.84), .black.opacity(0.6), .black.opacity(0.28)],
                           startPoint: .leading, endPoint: .trailing)
            HStack(spacing: 14) {
                content()
                Spacer(minLength: 8)
                accessory()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(emphasized ? AnyShapeStyle(SettColor.heroCyan.opacity(0.35))
                                         : AnyShapeStyle(.white.opacity(0.12)), lineWidth: 1)
        }
        .overlay {
            if emphasized {
                CornerTicksShape(length: 7, inset: 7)
                    .stroke(SettColor.heroCyan.opacity(0.55), lineWidth: 1.5)
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
        .onAppear {
            guard emphasized && !reduceMotion else { return }
            // A single finite Ken-Burns settle keeps Home's mounted doorway idle.
            withAnimation(.easeInOut(duration: 22)) {
                drifting = true
            }
        }
    }

    /// Slow finite Ken-Burns settle on the emphasized doorway only (list rows stay
    /// static). Reduce Motion holds a fixed mid-drift scale without movement.
    private var artScale: CGFloat {
        guard emphasized else { return 1 }
        if reduceMotion { return 1.08 }
        return drifting ? 1.12 : 1.04
    }
}
