import SwiftUI
import SwiftData
import SettCore

/// Shared dimensions for each Power badge context. Earned and sealed badges use
/// the same medallion/sigil pair within a context; only the surrounding treatment
/// changes. This prevents progress rings and lock treatments from changing the
/// apparent size of the trophy itself.
enum PowerBadgeSizing {
    static let caseMedallion: CGFloat = 64
    static let caseSigil: CGFloat = 56
    static let caseCellHeight: CGFloat = 150
    static let previewCardWidth: CGFloat = 72
    static let previewCardHeight: CGFloat = 108
    static let previewMedallion: CGFloat = 52
    static let previewSigil: CGFloat = 44
    static let previewLabelWidth: CGFloat = 60
    static let previewLabelHeight: CGFloat = 34
    static let detailMedallion: CGFloat = 108
    static let detailSigil: CGFloat = 96
    static let haloMedallion: CGFloat = 20
    static let haloSigil: CGFloat = 18
}

/// Commissioned badge art, keyed one-to-one with progression_config.json.
/// The full-bleed square is clipped back into the existing medallion geometry so
/// rarity continues to read from the surrounding frame rather than the artwork.
struct BadgeSigilView: View {
    let key: String
    var size: CGFloat

    /// Asset availability is catalog metadata, not render-time state. Keeping this
    /// immutable avoids constructing/probing a `UIImage` from every badge cell on
    /// every SwiftUI body evaluation. Unknown imported keys still get a safe medal.
    private static let commissionedArtKeys: Set<String> = [
        "atlas_age", "atlas_month", "baseline", "bottomless", "bounce_back", "bullseye", "called_shot",
        "clean_break", "deadeye", "ember_dynasty", "ember_vigil", "forge_ladder",
        "chain_reaction", "chamber_resident", "clockspire_engine", "clockwork", "dawn_patrol",
        "deload_discipline", "duty_cycle", "even_trace", "explorer", "full_circle",
        "bedrock", "cross_bearing", "first_bearing", "first_watch", "full_arsenal", "full_spectrum", "goal_getter", "great_circle", "heavy_day", "held_course",
        "greencrown", "hidden_reserve", "high_bench",
        "even_burn", "ignition", "in_the_zone",
        "limit_break", "marksman", "midnight_oil", "million_pound_club",
        "kept_year", "keystone", "live_current", "long_vigil", "many_angles", "master_of_arms", "master_of_seasons", "momentum", "new_ceiling", "new_seam", "no_cold_corners", "no_weak_link", "peak_week", "perfect_form", "phoenix", "pilot_light",
        "polaris",
        "lossless", "perpetual_motion", "power_to_weight", "recovery_protocol", "reforged", "rested_edge",
        "raised_bar", "range_warden", "rival_slayer", "scanner_breaker", "second_wind", "serial_achiever",
        "quiet_answer", "singularity_witness", "steady_flame", "still_thunder", "surge_rider", "ten_million",
        "set_the_course", "six_crowns", "spread_shot", "standing_orders", "standing_stone", "steady_hand", "steady_state", "take_aim", "the_ascent", "trim_the_sails", "triple_threat", "true_north", "twenty_ton_day", "under_the_call",
        "twice_struck", "unbowed", "unbroken_cadence", "unbroken_year",
        "undercurrent", "undimmed", "unified_theory", "verified_hypothesis", "controlled_descent",
        "well_tended", "wellspring_eternal",
    ]

    private var hasCommissionedArt: Bool {
        Self.commissionedArtKeys.contains(key)
    }

    /// The commissioned files share a square canvas, but the visible emblems do
    /// not occupy the same amount of it. Normalize the smaller drawings up to a
    /// common optical footprint while retaining enough breathing room for wide or
    /// tall silhouettes. We only zoom (never shrink), so the opaque navy canvas
    /// cannot reveal a hard square edge inside the circular crop.
    private var artNormalization: (scale: CGFloat, x: CGFloat, y: CGFloat) {
        switch key {
        case "atlas_month": (1.05, 0, 0)
        case "bottomless": (1.09, 0, 0)
        case "bounce_back": (1.12, 0, 0)
        case "chamber_resident": (1.12, 0, 0)
        case "dawn_patrol": (1.01, 0, 0)
        case "deload_discipline": (1.11, 0, 0)
        case "full_arsenal": (1.04, 0, 0.02)
        case "goal_getter": (1.12, -0.04, 0.03)
        case "heavy_day": (1.07, 0, 0)
        case "ignition": (1.05, 0, 0)
        case "marksman": (1.12, 0.01, 0)
        case "midnight_oil": (1.12, 0, 0)
        case "momentum": (1.12, 0, 0)
        case "new_ceiling": (1.01, 0, 0)
        case "peak_week": (1.02, 0, 0)
        case "perfect_form": (1.03, 0, 0)
        case "phoenix": (1.04, 0, 0.02)
        case "power_to_weight": (1.07, 0, 0)
        case "recovery_protocol": (1.12, 0, 0)
        case "rested_edge": (1.07, 0, 0)
        case "rival_slayer": (1.02, -0.02, 0)
        case "scanner_breaker": (1.04, 0, 0.02)
        case "second_wind": (1.07, 0, 0.05)
        case "serial_achiever": (1.01, 0, 0.02)
        case "singularity_witness": (1.12, 0, 0)
        case "surge_rider": (1.12, 0, 0)
        case "triple_threat": (1.12, 0, 0.05)
        case "unbroken_year": (1.04, 0, 0.02)
        default: (1, 0, 0)
        }
    }

    var body: some View {
        ZStack {
            if hasCommissionedArt {
                Image("Badge_\(key)")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .scaleEffect(artNormalization.scale)
                    .offset(x: artNormalization.x * size,
                            y: artNormalization.y * size)
            } else {
                Image(systemName: "medal.fill")
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.2)
                    .foregroundStyle(SettColor.iron)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

extension BadgeRarity {
    /// Badge rarity uses the same material ladder as the rest of the chamber UI.
    var badgeFrameMaterial: FrameMaterial {
        switch self {
        case .bronze: .iron
        case .silver: .steel
        case .gold: .gold
        case .legendary: .prismatic
        }
    }

    /// Circular counterpart to `frameMaterial`, used by the medallion itself.
    var badgeRingStyle: AnyShapeStyle {
        switch badgeFrameMaterial {
        case .iron:
            AnyShapeStyle(SettColor.iron)
        case .steel:
            AnyShapeStyle(LinearGradient(
                colors: [
                    Color(dynamicLight: 0xA8A29A, dark: 0xA8A29A),
                    Color(dynamicLight: 0x6C665E, dark: 0x6C665E),
                ],
                startPoint: .top,
                endPoint: .bottom
            ))
        case .gold:
            AnyShapeStyle(Aura.gold)
        case .prismatic:
            AnyShapeStyle(AngularGradient(
                gradient: Gradient(colors: [
                    SettColor.heroCyan,
                    SettColor.saiyanGold,
                    SettColor.heroCyan,
                ]),
                center: .center
            ))
        }
    }
}

extension BadgeProgress {
    /// A near miss (for example a called shot at 0.999) must never read as
    /// complete, including in VoiceOver. The bar still draws the exact fraction.
    var displayPercent: Int {
        fraction >= 1 ? 100 : min(99, Int((fraction * 100).rounded()))
    }
}

/// One production progress treatment shared by the reward ladder, trophy cells,
/// and locked-badge detail. It always exposes the exact fraction; a cached evidence
/// label can sit beneath it without asking a view to rescan workout history.
struct BadgeProgressBar: View {
    let progress: BadgeProgress
    var height: CGFloat = 8
    var showsPercent = true
    var showsEvidence = true

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if showsEvidence, let label = progress.earnedLabel, !label.isEmpty {
                    Text(label.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .kerning(0.5)
                        .foregroundStyle(SettColor.ash)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if showsPercent {
                    Text("\(progress.displayPercent)%")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .monospacedDigit()
                        .fixedSize()
                        .foregroundStyle(progress.fraction >= 1
                            ? SettColor.saiyanGold : SettColor.heroCyan)
                }
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(SettColor.cardBorder.opacity(0.85))
                    Capsule()
                        .fill(LinearGradient(
                            colors: progress.fraction >= 1
                                ? [SettColor.saiyanGold, SettColor.etch]
                                : [SettColor.heroCyan.opacity(0.70), SettColor.heroCyan],
                            startPoint: .leading, endPoint: .trailing))
                        .frame(width: geometry.size.width * progress.fraction)
                        .shadow(color: (progress.fraction >= 1
                                        ? SettColor.saiyanGold : SettColor.heroCyan)
                            .opacity(0.28), radius: 4)
                }
            }
            .frame(height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.displayPercent) percent complete"
                            + (progress.earnedLabel.map { ". \($0)" } ?? ""))
    }
}

/// The exact visual reward behind a badge lane. Forms use their commissioned
/// portrait rung, Scouters use the patron chassis in the material that badge pays,
/// and realms use the corresponding domain-state artwork. This intentionally
/// reveals the next reward: the ladder is a destination preview, not a sealed case.
struct PatronRewardPreview: View {
    let character: CharacterKey
    let track: PatronUnlocks.RewardTrack
    let rarity: BadgeRarity
    var completed = false
    var width: CGFloat = 78
    var height: CGFloat = 56

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(SettColor.cardNested)

            rewardArtwork
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(rarity.badgeRingStyle, lineWidth: completed ? 2 : 1.2)
        }
        .overlay(alignment: .topTrailing) {
            if completed {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(SettColor.saiyanGold)
                    .padding(4)
                    .background(TimeChamber.void.opacity(0.82), in: Circle())
                    .padding(3)
            }
        }
        .shadow(color: rarity == .legendary
                ? SettColor.heroCyan.opacity(0.16) : Color.clear, radius: 5)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var rewardArtwork: some View {
        switch track {
        case .form:
            CharacterAvatarView(character: character,
                                tier: formTier,
                                formTier: formTier,
                                size: min(width, height) - 6)
        case .scouter:
            let skin = ScouterSkin.skin(for: character)
            ZStack {
                ScouterLensShape(skin: skin)
                    .fill(RadialGradient(colors: [TimeChamber.void,
                                                   SettColor.heroCyan.opacity(0.08)],
                                         center: .center,
                                         startRadius: 2,
                                         endRadius: 50))
                ScannerChassisArtwork(skin: skin,
                                      accentColor: SettColor.heroCyan,
                                      material: rarity.badgeFrameMaterial)
            }
                .padding(.horizontal, 4)
                .padding(.vertical, 5)
        case .realm:
            Image(realmAssetName)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .overlay {
                    LinearGradient(colors: [.clear, TimeChamber.void.opacity(0.20)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
    }

    private var formTier: TransformationTier {
        switch rarity {
        case .bronze: .base
        case .silver: .ascendant
        case .gold: .radiant
        case .legendary: .zenith
        }
    }

    private var realmAssetName: String {
        "Realm_\(RealmUnlocks.domainKey(for: character, rarity: rarity))"
    }
}

#if DEBUG
/// Deterministic screenshot surface for the production reward bars. The values are
/// representative intermediate-lifter states; the component itself is the same one
/// used by Power and the Trophy Case.
struct BadgeProgressBarsLab: View {
    private struct Sample: Identifiable {
        let id: String
        let track: PatronUnlocks.RewardTrack
        let rarity: BadgeRarity
        let title: String
        let badge: String
        let reward: String
        let criteria: String
        let progress: BadgeProgress
    }

    private let samples: [Sample] = [
        Sample(id: "form", track: .form, rarity: .gold,
               title: "FORM", badge: "Chamber Resident",
               reward: "FORM III · PANELS OPEN",
               criteria: "Bank 24 Active Weeks",
               progress: BadgeProgress(fraction: 18.0 / 24.0,
                                       earnedLabel: "18 of 24 Active Weeks")),
        Sample(id: "scouter", track: .scouter, rarity: .gold,
               title: "SCOUTER", badge: "Undimmed",
               reward: "SCOUTER · GOLD FRAME",
               criteria: "Bank 7 Rhythm Blocks",
               progress: BadgeProgress(fraction: 3.0 / 7.0,
                                       earnedLabel: "3 of 7 Rhythm Blocks")),
        Sample(id: "realm", track: .realm, rarity: .gold,
               title: "REALM", badge: "Unbroken Cadence",
               reward: "CLOCKSPIRE · SOVEREIGN",
               criteria: "Complete 28 Active Weeks inside 32",
               progress: BadgeProgress(fraction: 18.0 / 28.0,
                                       earnedLabel: "18 of 28 Active Weeks")),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        CharacterAvatarView(character: .nyra, tier: .radiant,
                                            formTier: .radiant, size: 92)
                        VStack(alignment: .leading, spacing: 5) {
                            Eyebrow("NYRA VOSS · REWARD SIGNAL")
                            Text("Three roads. One climb.")
                                .font(.title3.bold())
                                .foregroundStyle(SettColor.bone)
                            Text("Each bar names the next badge, its visual reward, and the evidence already banked.")
                                .font(.caption)
                                .foregroundStyle(SettColor.ash)
                        }
                    }
                    .settCard()

                    ForEach(samples) { sample in
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 10) {
                                PatronRewardPreview(character: .nyra,
                                                    track: sample.track,
                                                    rarity: sample.rarity,
                                                    width: 74, height: 54)
                                VStack(alignment: .leading, spacing: 2) {
                                    Eyebrow(sample.title)
                                    Text(sample.badge)
                                        .font(.headline)
                                        .foregroundStyle(SettColor.bone)
                                }
                                Spacer()
                                Text(sample.reward)
                                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(SettColor.heroCyan)
                                    .multilineTextAlignment(.trailing)
                                    .lineLimit(2)
                            }
                            Text(sample.criteria)
                                .font(.caption)
                                .foregroundStyle(SettColor.ash)
                            BadgeProgressBar(progress: sample.progress, height: 9)
                        }
                        .settCard()
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Eyebrow("SCOUTER MATERIAL LADDER")
                        HStack(spacing: 8) {
                            materialChip("IRON", color: SettColor.iron)
                            materialChip("STEEL", color: Color(white: 0.72))
                            materialChip("GOLD", color: SettColor.saiyanGold)
                            materialChip("PRISM", color: SettColor.heroCyan)
                        }
                    }
                    .settCard()
                }
                .padding(16)
            }
            .dungeonBackground()
            .navigationTitle("Progress Preview")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func materialChip(_ label: String, color: Color) -> some View {
        Text(label)
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(SettColor.cardNested, in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.55), lineWidth: 1))
    }
}
#endif

/// The trophy case: badges arranged on rarity shelves (legendary at the top,
/// bronze at the foot), each shelf a labelled row with its own claimed count.
/// Locked badges hide their artwork but show their name, progress and criteria.
struct BadgeCaseView: View {
    @Environment(AppServices.self) private var services

    @Environment(ProgressionStore.self) private var progression

    @Query private var awards: [BadgeAward]

    @State private var selectedAward: BadgeAward?
    @State private var lockedPeek: LockedBadgePeek?
    @State private var showsBadgeLab = false

    init() {
        let awardFilter = #Predicate<BadgeAward> { $0.deletedAt == nil }
        _awards = Query(filter: awardFilter, sort: [SortDescriptor(\BadgeAward.earnedAt, order: .reverse)])
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        // Materialize the query once for this render. Looking up awards through
        // the @Query getter from every shelf and cell can otherwise trigger many
        // redundant SwiftData fetches during a single SwiftUI update pass.
        let badges = allBadges
        let awardsByKey = Dictionary(
            awards.map { ($0.badgeKey, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let caseShelves = shelves(for: badges)

        ScrollView {
            if badges.isEmpty {
                EmptyChamber(title: "Trophy case unavailable",
                             message: "Couldn't load the trophy room — try again shortly.")
                    .frame(maxWidth: .infinity, minHeight: 400)
            } else {
                LazyVStack(alignment: .leading, spacing: 26) {
                    caseHeader(badges: badges, awardsByKey: awardsByKey)
                    if let attention = progression.config?.badgeAttention,
                       !attention.isEmpty {
                        badgeAttentionBanner(attention)
                    }
                    ForEach(caseShelves, id: \.rarity) { shelf in
                        shelfSection(shelf, awardsByKey: awardsByKey)
                    }
                }
                .padding(16)
            }
        }
        .dungeonBackground()
        .navigationTitle("Trophy Case")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedAward) { award in
            BadgeDetailSheet(award: award)
        }
        .sheet(item: $lockedPeek) { peek in
            LockedBadgeSheet(definition: peek.definition, progress: peek.progress)
        }
        .sheet(isPresented: $showsBadgeLab) {
            BadgeAttentionSheet(
                items: progression.config?.badgeAttention ?? [],
                healthSleepConnected: services.healthSleep.isConnected)
        }
    }

    // MARK: Data — all badges, and the rarity shelves (rarest first)

    private var allBadges: [ProgressionConfig.BadgeDef] {
        progression.config?.badges ?? []
    }

    private struct Shelf { let rarity: BadgeRarity; let badges: [ProgressionConfig.BadgeDef] }

    /// One shelf per rarity that has any badge, legendary → bronze, names sorted.
    private func shelves(for badges: [ProgressionConfig.BadgeDef]) -> [Shelf] {
        BadgeRarity.allCases.reversed().compactMap { rarity in
            let group = badges.filter { $0.rarity == rarity }.sorted { $0.name < $1.name }
            return group.isEmpty ? nil : Shelf(rarity: rarity, badges: group)
        }
    }

    private func earnedCount(_ badges: [ProgressionConfig.BadgeDef],
                             awardsByKey: [String: BadgeAward]) -> Int {
        badges.lazy.filter { awardsByKey[$0.key] != nil }.count
    }

    // MARK: Header — the case's overall completion

    private func caseHeader(badges: [ProgressionConfig.BadgeDef],
                            awardsByKey: [String: BadgeAward]) -> some View {
        let total = badges.count
        let earned = earnedCount(badges, awardsByKey: awardsByKey)
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(earned) OF \(total) CLAIMED")
                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                .kerning(1.5)
                .monospacedDigit()
                .foregroundStyle(SettColor.bone)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(SettColor.cardBorder)
                    Capsule().fill(Aura.gold)
                        .frame(width: geo.size.width * CGFloat(earned) / CGFloat(max(total, 1)))
                }
            }
            .frame(height: 4)
            .accessibilityLabel("\(earned) of \(total) trophies claimed")
            if let count = progression.snapshot?.badgeCounts["million_pound_club"], count > 0 {
                HStack(spacing: 10) {
                    BadgeSigilView(key: "million_pound_club", size: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Eyebrow("CAREER ODOMETER")
                        Text("MILLION-POUND CLUB ×\(count)")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(SettColor.bone)
                    }
                    Spacer()
                }
                .padding(10)
                .background(SettColor.cardNested, in: RoundedRectangle(cornerRadius: 12,
                                                                       style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Career odometer: Million-Pound Club, \(count) million pounds lifted")
            }
        }
    }

    /// Catalog work that has not yet earned its way into the live trophy grid.
    /// These entries remain deliberately non-earnable until their proposed contract
    /// is simulated and accepted; surfacing them here prevents a silent design queue.
    private func badgeAttentionBanner(_ items: [ProgressionConfig.BadgeAttention]) -> some View {
        Button {
            showsBadgeLab = true
            Haptics.light()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(SettColor.saiyanGold.opacity(0.14))
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(SettColor.saiyanGold)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 3) {
                    Text("BADGE LAB · \(items.count) NEED ATTENTION")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .kerning(0.8)
                        .foregroundStyle(SettColor.bone)
                    Text("See each blocker and the proposed fix")
                        .font(.caption)
                        .foregroundStyle(SettColor.ash)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.bold())
                    .foregroundStyle(SettColor.iron)
            }
            .padding(12)
            .background(SettColor.cardNested,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(SettColor.saiyanGold.opacity(0.45), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Badge Lab. \(items.count) proposed badges need attention. Open problems and fixes.")
    }

    // MARK: Shelf — a labelled rarity row + its grid + a shelf rule

    private func shelfSection(_ shelf: Shelf, awardsByKey: [String: BadgeAward]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(shelf.rarity.rawValue.uppercased())
                Spacer()
                Text("\(earnedCount(shelf.badges, awardsByKey: awardsByKey))/\(shelf.badges.count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.ash)
            }
            LazyVGrid(columns: columns, alignment: .center, spacing: 18) {
                ForEach(shelf.badges, id: \.key) { badgeCell($0, awardsByKey: awardsByKey) }
            }
            // The shelf itself — a thin lip in the shelf's own material tint.
            Rectangle()
                .fill(shelf.rarity.badgeRingStyle)
                .frame(height: 1)
                .opacity(0.4)
        }
    }

    // MARK: Cells

    @ViewBuilder
    private func badgeCell(_ definition: ProgressionConfig.BadgeDef,
                           awardsByKey: [String: BadgeAward]) -> some View {
        if let award = awardsByKey[definition.key] {
            earnedCell(definition, award: award)
        } else {
            sealedCell(definition)
        }
    }

    /// Earned trophy: the lit sigil on a slab circle; rarity lives in the frame
    /// material and the medallion ring. A faint gold breath sets it apart from the
    /// sealed slots around it.
    private func earnedCell(_ definition: ProgressionConfig.BadgeDef, award: BadgeAward) -> some View {
        Button {
            selectedAward = award
            Haptics.light()
        } label: {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(SettColor.card)
                    BadgeSigilView(key: definition.key, size: PowerBadgeSizing.caseSigil)
                    Circle()
                        .strokeBorder(definition.rarity.badgeRingStyle, lineWidth: 2)
                    // Prestige pin — the countable badges never go dead: clearing the
                    // threshold again stamps ×2, ×3… on the same medal.
                    if let count = services.progression.snapshot?.badgeCounts[definition.key],
                       count >= 2 {
                        Text("×\(count)")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(SettColor.etch)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(SettColor.saiyanGold, in: Capsule())
                            .offset(x: 22, y: -22)
                    }
                }
                .frame(width: PowerBadgeSizing.caseMedallion,
                       height: PowerBadgeSizing.caseMedallion)
                cellTitle(earnedBadgeTitle(name: definition.name, key: definition.key,
                                           valueSnapshot: award.valueSnapshot,
                                           catalogVersion: award.catalogVersion))
                Label("EARNED", systemImage: "checkmark")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(SettColor.saiyanGold)
                    .frame(height: 21)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .frame(height: PowerBadgeSizing.caseCellHeight, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettColor.cardNested))
            .frameMaterial(definition.rarity.badgeFrameMaterial)
        }
        .buttonStyle(.plain)
        .accessibilityLabel({
            var label = "\(earnedBadgeTitle(name: definition.name, key: definition.key, valueSnapshot: award.valueSnapshot, catalogVersion: award.catalogVersion)), \(definition.rarity.rawValue) badge, earned"
            if let count = services.progression.snapshot?.badgeCounts[definition.key], count >= 2 {
                label += ", earned \(count) times"
            }
            return label
        }())
    }

    private func cellTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(SettColor.bone)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(height: 26, alignment: .top)
    }

    /// Locked slot: art remains veiled, while the name and honest progress stay
    /// visible. The achievement should be mysterious in flavor, never in mechanics.
    private func sealedCell(_ definition: ProgressionConfig.BadgeDef) -> some View {
        let progress = progression.snapshot?.progress(for: definition)
        return Button {
            lockedPeek = LockedBadgePeek(definition: definition, progress: progress)
            Haptics.light()
        } label: {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(SettColor.card)
                    // Crushed to a silhouette (same multiply veil as sealed patrons)
                    // — shape only, no colour or readable detail.
                    BadgeSigilView(key: definition.key, size: PowerBadgeSizing.caseSigil)
                        .colorMultiply(Color(white: 0.13))
                        .opacity(0.6)
                        .blur(radius: 0.6)
                    Circle()
                        .strokeBorder(definition.rarity.badgeRingStyle, lineWidth: 2)
                        .opacity(0.4)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(SettColor.iron)
                }
                .frame(width: PowerBadgeSizing.caseMedallion,
                       height: PowerBadgeSizing.caseMedallion)
                cellTitle(definition.name)
                BadgeProgressBar(
                    progress: progress ?? BadgeProgress(
                        fraction: 0, earnedLabel: "No qualifying evidence yet"),
                    height: 4, showsPercent: true, showsEvidence: false)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .frame(height: PowerBadgeSizing.caseCellHeight, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettColor.cardNested))
            .frameMaterial(definition.rarity.badgeFrameMaterial)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Locked \(definition.name), \(definition.rarity.rawValue). "
                            + "\(progress?.displayPercent ?? 0) percent complete")
    }
}

/// Sheet-identity wrapper for a sealed badge peek (BadgeDef isn't Identifiable).
struct LockedBadgePeek: Identifiable {
    let definition: ProgressionConfig.BadgeDef
    let progress: BadgeProgress?
    var id: String { definition.key }
}

// MARK: - Earned badge detail sheet

private struct BadgeDetailSheet: View {
    let award: BadgeAward

    @Environment(ProgressionStore.self) private var progression

    private var definition: ProgressionConfig.BadgeDef? {
        progression.config?.badge(award.badgeKey)
    }

    private var rarity: BadgeRarity {
        definition?.rarity ?? .bronze
    }

    var body: some View {
        ScrollView {
        VStack(spacing: 16) {
            // The reward pulse: gold breathing aura + one-shot gold burst.
            ZStack {
                BreathingAura(gradient: Aura.gold)
                    .frame(width: 120, height: 120)
                Circle()
                    .fill(SettColor.card)
                    .frame(width: PowerBadgeSizing.detailMedallion,
                           height: PowerBadgeSizing.detailMedallion)
                Circle()
                    .strokeBorder(medallionRing, lineWidth: 2)
                    .frame(width: PowerBadgeSizing.detailMedallion,
                           height: PowerBadgeSizing.detailMedallion)
                BadgeSigilView(key: award.badgeKey, size: PowerBadgeSizing.detailSigil)
                AuraBurstView(gold: true)
                    .frame(width: 220, height: 220)
            }
            .frame(height: 140)
            .padding(.top, 24)
            .accessibilityHidden(true)
            Text(earnedBadgeTitle(name: definition?.name ?? award.badgeKey,
                                  key: award.badgeKey,
                                  valueSnapshot: award.valueSnapshot,
                                  catalogVersion: award.catalogVersion))
                .font(.title2.bold())
            rarityCapsule
            if let definition {
                BadgeRewardRow(definition: definition, earned: true)
            }
            Text(criteriaText(for: award.badgeKey))
                .font(.subheadline)
                .foregroundStyle(SettColor.ash)
                .multilineTextAlignment(.center)
            VStack(spacing: 4) {
                Text("Earned \(award.earnedAt.formatted(date: .long, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
                if award.valueSnapshot > 0 {
                    Text("Recorded value: \(award.valueSnapshot.formatted())")
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(SettColor.ash)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    /// Circular rarity ring. Prismatic is static here; the animated shine sweep
    /// remains exclusive to card frames.
    private var medallionRing: AnyShapeStyle {
        rarity.badgeRingStyle
    }

    /// Rarity as a plain word — rank already reads from the frame material,
    /// so no colored label (the v3 rarity-ladder rule).
    private var rarityCapsule: some View {
        StatusChip(definition?.rarity.rawValue ?? BadgeRarity.bronze.rawValue,
                   tint: SettColor.bone)
    }
}

private func earnedBadgeTitle(name: String, key _: String, valueSnapshot _: Int,
                              catalogVersion _: Int?) -> String { name }

// MARK: - Badge Lab

/// A visible holding area for audited contracts that are not safe to ship yet.
/// The app shows both the blocker and its proposed replacement, while keeping the
/// unfinished badge out of the earnable catalog and away from user progress rings.
private struct BadgeAttentionSheet: View {
    let items: [ProgressionConfig.BadgeAttention]
    let healthSleepConnected: Bool

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    Text("These concepts are staged, not earnable. Each stays here until its contract is feasible, explainable, and simulated against the roadmap window.")
                        .font(.subheadline)
                        .foregroundStyle(SettColor.ash)

                    if !healthSleepConnected {
                        operationalCard
                    }

                    ForEach(items) { item in
                        attentionCard(item)
                    }
                }
                .padding(16)
            }
            .dungeonBackground()
            .navigationTitle("Badge Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var operationalCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Eyebrow("SETUP ATTENTION")
                Spacer()
                StatusChip("LIVE BADGE", tint: SettColor.heroCyan)
            }
            Text("Recovery Protocol")
                .font(.headline)
                .foregroundStyle(SettColor.bone)
            Text("Automatic sleep evidence is not connected on this device.")
                .font(.subheadline)
                .foregroundStyle(SettColor.ash)
            Divider().overlay(SettColor.cardBorder)
            Eyebrow("PROPOSED FIX")
            Text("Connect Apple Health in Settings for read-only sleep import, or keep logging nights manually.")
                .font(.subheadline)
                .foregroundStyle(SettColor.bone)
        }
        .padding(14)
        .background(SettColor.cardNested,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1)
        }
    }

    private func attentionCard(_ item: ProgressionConfig.BadgeAttention) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(item.status)
                Spacer()
                Text(item.eta.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .foregroundStyle(SettColor.saiyanGold)
            }
            Text(item.name)
                .font(.headline)
                .foregroundStyle(SettColor.bone)
            Text(item.problem)
                .font(.subheadline)
                .foregroundStyle(SettColor.ash)
            Divider().overlay(SettColor.cardBorder)
            Eyebrow("PROPOSED FIX")
            Text(item.proposedFix)
                .font(.subheadline)
                .foregroundStyle(SettColor.bone)
        }
        .padding(14)
        .background(SettColor.cardNested,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SettColor.saiyanGold.opacity(0.28), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Criteria copy (every live badge key in progression_config.json)

/// Short human-readable earn criteria, shown on locked badges and detail sheets.
func criteriaText(for key: String) -> String {
    switch key {
    case "new_ceiling": "Repeat an exercise and set your first verified personal record"
    case "clean_break": "Beat your best by 3%+ on a lift trained on at least 4 prior days"
    case "ember_vigil": "Set at least 1 verified PR in 3 successive weeks; one completely untrained week is forgiven"
    case "limit_break": "Set 80 verified PRs across at least 8 different exercises"
    case "triple_threat": "Within one week, set PRs in 3 strength regions, each beating a record at least 4 weeks old"
    case "forge_ladder": "Set 6 verified PRs on one exercise, on 6 different days, inside any 20-week stretch"
    case "scanner_breaker": "After 8 logged weeks, reach Power Level 11,500"
    case "power_to_weight": "After 8 logged weeks and 2 recent training days in every enabled strength region, freeze your global Strength Score baseline and raise it 10%"
    case "rival_slayer": "Out-power Vexeth in Form III and close your first rival cycle"
    case "singularity_witness": "Beat Vexeth's Form III twice, completing two full cycles"
    case "six_crowns": "Within 12 weeks, set a PR in every enabled strength region on lifts trained 12+ days, each beating a 12-week-old record"
    case "ember_dynasty": "Bank 12 Crowned Months; a month counts when an exercise trained on 4+ prior days sets a verified PR"
    case "heavy_day": "After 10 qualifying workouts, beat your best workout productivity on exercises established in those workouts"
    case "twice_struck": "Complete 1 Balanced Cycle: after calibration, give every enabled group 2+ working sets on 2 days within the same 14 days"
    case "standing_stone": "Bank 2 Solid Weeks: train on 2+ days and reach 80% of your usual working-set count; missed weeks never reset progress"
    case "peak_week": "After 6 logged weeks, average 5% more work per set on established exercises while completing at least 80% of your usual sets"
    case "new_seam": "Bank 8 Balanced Cycles; each is 14 days where every enabled group gets 2+ working sets on 2 days"
    case "bedrock": "Bank 16 Solid Weeks with 2+ training days and at least 80% of your usual working-set count"
    case "high_bench": "After 16 logged weeks, complete 28 days at 5% above usual work per set on established exercises and at least 80% of usual sets"
    case "in_the_zone": "Bank 14 Balanced Cycles; each gives every enabled group 2+ working sets on 2 days inside the same 14 days, and misses never reset progress"
    case "the_ascent": "Bank 30 Solid Weeks; each week can add only one credit and doing extra work never adds extra credits"
    case "atlas_month": "After 48 logged weeks, beat your frozen best 28-day productivity record by 5% on established exercises"
    case "keystone": "Bank 36 Balanced Cycles across every currently enabled group"
    case "atlas_age": "Bank 80 Solid Weeks; they do not need to be consecutive"
    case "ignition": "Bank 1 Active Week: on 2 different days, complete 25+ active minutes and 8+ valid working sets"
    case "even_burn": "Bank 1 Rhythm Block: make at least 3 of its 4 fixed weeks Active"
    case "pilot_light": "Complete 4 Active Weeks inside any 5-week window"
    case "steady_flame": "Bank 8 Active Weeks; missed weeks never erase progress"
    case "clockwork": "Bank 3 Rhythm Blocks; each needs at least 3 Active Weeks out of 4"
    case "long_vigil": "Complete 17 Active Weeks inside any 20-week window"
    case "chamber_resident": "Bank 24 Active Weeks; missed weeks never erase progress"
    case "undimmed": "Bank 7 Rhythm Blocks; failed blocks add nothing and erase nothing"
    case "unbroken_cadence": "Complete 28 Active Weeks inside any 32-week window"
    case "kept_year": "Bank 52 Active Weeks"
    case "unbroken_year": "Complete 72 Active Weeks inside any 84-week window"
    case "goal_getter": "Set any goal, leave it unchanged for at least 3 days, then complete it"
    case "take_aim": "After 3 prior training days on a lift, call 3% above best and train it on 2 days within the next 14"
    case "standing_orders": "In any 2 calendar weeks, keep a called target open for at least 4 days and train that lift"
    case "marksman": "Land a call 3%+ above best after holding it 14 days and chasing it on 3 separate days"
    case "bullseye": "After completing one call and waiting 8 weeks, land a second 14-day, 4-chase call within 5% of its target"
    case "under_the_call": "Log 16 days at 90%+ of the called lift's declaration best inside any 18-week stretch while calls are open"
    case "spread_shot": "Land qualifying calls in 4 enabled strength regions—or all enabled if fewer—across 3 calendar months"
    case "serial_achiever": "Land 10 qualifying 14-day called shots across at least 4 different exercises"
    case "called_shot": "Land 6 calls at least 5% above best across 5 enabled strength regions—or all if fewer—each held 21 days and chased on 6 days"
    case "deadeye": "On a lift trained 24+ days, call 8% above best, hold 28 days with 8 near-max sessions, then land within 3%"
    case "surge_rider": "Complete 5 Rested Workouts: the first 25-minute, 8-set qualifying workout of a local day, 2–15 calendar days after the previous qualifying workout"
    case "lossless": "Close 1 Recovery Cycle: after 4 Recovery Weeks, mark a deload week in Settings; train at 60% or less of baseline or take the full week off, then make an 80%+ Recovery Week within 2 weeks"
    case "duty_cycle": "Bank 7 Recovery Weeks: qualifying workouts on 2 days, including 1 Rested Workout"
    case "even_trace": "Complete 20 Rested Workouts; each must be the first qualifying workout of a day and 2–15 days after the previous qualifying workout"
    case "deload_discipline": "Complete 2 Recovery Cycles: 4 Recovery Weeks, a marked deload at 0–60% of baseline, then an 80%+ Recovery Week within 2 weeks"
    case "steady_state": "Bank 18 Recovery Weeks: qualifying workouts on 2 days, including 1 Rested Workout"
    case "verified_hypothesis": "Complete 44 Rested Workouts; each must be the first qualifying workout of a day and 2–15 days after the previous qualifying workout"
    case "controlled_descent": "Complete 4 Recovery Cycles: 4 Recovery Weeks, a marked deload at 0–60% of baseline, then an 80%+ Recovery Week within 2 weeks"
    case "recovery_protocol": "Bank 30 Recovery Weeks: qualifying workouts on 2 days, including 1 Rested Workout"
    case "rested_edge": "Complete 96 Rested Workouts; each must be the first qualifying workout of a day and 2–15 days after the previous qualifying workout"
    case "explorer": "Earn 12 Arsenal Marks; each mark is 2+ effective sets on the same exercise on 2 distinct days"
    case "full_circle": "Bank 3 Complete Coverage Weeks: train on 2 qualifying days and give every enabled group 2+ set-credits"
    case "well_tended": "Bank 1 fixed 4-week Coverage Block with 3 Complete Coverage Weeks"
    case "many_angles": "Earn 120 Arsenal Marks; each mark is 2+ effective sets on the same exercise on 2 distinct days"
    case "no_weak_link": "Bank 11 Complete Coverage Weeks: train on 2 qualifying days and give every enabled group 2+ set-credits"
    case "perfect_form": "Bank 4 fixed 4-week Coverage Blocks; each needs 3 Complete Coverage Weeks across every enabled group"
    case "full_arsenal": "Earn 280 Arsenal Marks; each mark is 2+ effective sets on the same exercise on 2 distinct days"
    case "full_spectrum": "Bank 26 Complete Coverage Weeks: train on 2 qualifying days and give every enabled group 2+ set-credits"
    case "no_cold_corners": "Bank 8 fixed 4-week Coverage Blocks; each needs 3 Complete Coverage Weeks"
    case "bottomless": "Earn 600 Arsenal Marks; each mark is 2+ effective sets on the same exercise on 2 distinct days"
    case "master_of_arms": "Bank 60 Complete Coverage Weeks: train on 2 qualifying days and give every enabled group 2+ set-credits"
    case "wellspring_eternal": "Bank 20 fixed 4-week Coverage Blocks; each needs 3 Complete Coverage Weeks"
    case "momentum": "Bank 4 Forward Sessions: in a 25-minute, 8-set workout, average at least 0% change across 2+ repeated exercises versus their own prior best sets; each exercise is capped at +/-5%"
    case "quiet_answer": "Bank 3 Forward Weeks; each completed week needs 2+ judgeable workouts and at least 1 Forward Session"
    case "live_current": "Bank 1 Current Block: 3 Forward Weeks inside a fixed 4-week block"
    case "bounce_back": "Bank 28 Forward Sessions; each compares repeated exercises only with themselves, and missed or changed workouts never erase progress"
    case "chain_reaction": "Bank 10 Forward Weeks; missed weeks add nothing and never reset the counter"
    case "undercurrent": "Bank 4 Current Blocks; each fixed 4-week block needs 3 Forward Weeks"
    case "second_wind": "Bank 72 Forward Sessions; each needs a non-negative overall change across at least 2 repeated exercises"
    case "hidden_reserve": "Bank 26 Forward Weeks"
    case "unbowed": "Bank 9 Current Blocks; failed blocks add nothing and erase nothing"
    case "phoenix": "Bank 176 Forward Sessions; new exercises are neutral and same-day doubles cannot add credit"
    case "still_thunder": "Bank 54 Forward Weeks"
    case "greencrown": "Bank 20 Current Blocks; each fixed 4-week block needs 3 Forward Weeks"
    case "raised_bar": "After 16 logged weeks, set weekly volume 10% above a frozen 8-week norm and hit it in 8 of the next 10 weeks"
    case "baseline": "Complete 2 qualifying workouts under one Bulk, Maintain, or Cut phase to freeze Passage 1's global Strength Trend baseline"
    case "first_bearing": "Reach 4 Active Weeks in Passage 1; an Active Week has qualifying workouts on 2 different days under the same phase"
    case "first_watch": "Reach Passage 1 Landfall after 8 Active Weeks: Bulk needs 101% strength, Maintain 99%, and Cut 95%; a miss retries every 2 Active Weeks without resetting"
    case "trim_the_sails": "After Passage 1, complete 2 qualifying workouts under one phase to freeze Passage 2's global Strength Trend baseline"
    case "steady_hand": "Reach 4 Active Weeks in Passage 2 without switching its Bulk, Maintain, or Cut phase"
    case "set_the_course": "Complete Passage 2 at its 8-Active-Week Landfall; missed weeks pause and a missed strength check retries every 2 Active Weeks"
    case "cross_bearing": "After 3 completed Passages, complete 2 qualifying workouts under one phase to freeze Passage 4's baseline"
    case "true_north": "Reach 4 Active Weeks in Passage 4 without switching its phase"
    case "held_course": "Complete Passage 4 at Landfall: Bulk 101%, Maintain 99%, or Cut 95% of its frozen global Strength Trend"
    case "master_of_seasons": "After 7 completed Passages, complete 2 qualifying workouts under one phase to freeze Passage 8's baseline"
    case "clockspire_engine": "Bank 15 Rhythm Blocks; each needs at least 3 Active Weeks out of 4"
    case "polaris": "Reach 4 Active Weeks in Passage 8 without switching its phase"
    case "great_circle": "Complete Passage 8 at Landfall; a failed week-8 strength check enters Headwinds and retries every 2 Active Weeks without erasing progress"
    case "range_warden": "Across 24 months, train under called targets in 18 months, cover every enabled strength region, and land 3 calls within 5%"
    case "unified_theory": "Complete 8 Recovery Cycles: 4 Recovery Weeks, a marked deload at 0–60% of baseline, then an 80%+ Recovery Week within 2 weeks"
    case "perpetual_motion": "Bank 80 Recovery Weeks: train on 2 days and begin at least 1 workout after a full rest day"
    default: "Criteria classified — keep training"
    }
}

// MARK: - Cryptic hints (shown on SEALED badges — the riddle, not the recipe)

/// A short, evocative line hinting at how a sealed badge is won — the exact
/// numbers stay hidden until it's earned (then `criteriaText` reveals the truth).
func crypticHint(for key: String) -> String {
    switch key {
    case "new_ceiling": "Break a limit that's never bent."
    case "clean_break": "Leave an established best clearly behind."
    case "ember_vigil": "Let three weeks carry one unbroken flame."
    case "limit_break": "Shatter eighty ceilings across the forge."
    case "triple_threat": "Records across the body in one week."
    case "forge_ladder": "Carve six rungs into one lift."
    case "scanner_breaker": "Climb past what the scouter can hold."
    case "power_to_weight": "Tip an honest baseline with strength earned across your enabled frame."
    case "rival_slayer": "Force the Crimson to change."
    case "singularity_witness": "Make the final star begin again."
    case "six_crowns": "Take every enabled crown in one season."
    case "ember_dynasty": "Let crowned months become a dynasty."
    case "heavy_day": "Move more than any day before it."
    case "twice_struck": "Strike every enabled stone twice before the cycle closes."
    case "standing_stone": "Return, do the work, and let the weeks accumulate."
    case "peak_week": "Rise far above your usual week."
    case "new_seam": "Find more work inside the same stone."
    case "bedrock": "Lay one solid week upon another."
    case "high_bench": "Raise the whole month from the same stone."
    case "in_the_zone": "Set every enabled stone into one balanced quarry."
    case "the_ascent": "Climb by weeks, never by excess."
    case "atlas_month": "Raise your greatest month without breaking recovery."
    case "keystone": "Lock every enabled stone into the arch, cycle after cycle."
    case "ignition": "Light the first full week."
    case "even_burn": "Keep most of one full turn burning."
    case "pilot_light": "Let one quiet week pass without losing the flame."
    case "steady_flame": "Bank the weeks until the spark becomes a habit."
    case "clockwork": "Set one four-week rhythm after another."
    case "long_vigil": "Keep watch through almost an entire season."
    case "chamber_resident": "Return until the chamber knows you."
    case "undimmed": "Let seven complete rhythms feed the same light."
    case "unbroken_cadence": "Keep nearly every week inside a long turning cycle."
    case "kept_year": "Bank a full year of weeks that truly counted."
    case "unbroken_year": "Carry the flame through the longest calendar."
    case "goal_getter": "Name a target. Reach it."
    case "take_aim": "Name the mark, then pursue it twice."
    case "standing_orders": "Let the call stand while you work beneath it."
    case "marksman": "Call your shot on a lift — then land it."
    case "bullseye": "Make the second call, then leave no daylight around it."
    case "under_the_call": "Make near-max work familiar beneath a live target."
    case "spread_shot": "Carry called precision across the enabled frame."
    case "serial_achiever": "Ten promises kept."
    case "called_shot": "Call the impossible across the whole body."
    case "deadeye": "Hold a distant call until the landing is exact."
    case "surge_rider": "Let rest crest into work, again and again."
    case "lossless": "Choose the descent—or complete stillness—then close the cycle clean."
    case "duty_cycle": "Let work and rest share the circuit."
    case "even_trace": "Make rested work repeat like a clean waveform."
    case "deload_discipline": "Name the low tide yourself, then return."
    case "steady_state": "Bank enough balanced weeks to quiet the noise."
    case "verified_hypothesis": "Repeat the rested result until doubt disappears."
    case "controlled_descent": "Lower the signal on purpose, then restore it."
    case "recovery_protocol": "Make recovery a week-by-week practice."
    case "rested_edge": "Balance work and rest until neither gives way."
    case "explorer": "Return to enough tools for a first taste of the arsenal."
    case "full_circle": "Feed every enabled front, week after week."
    case "well_tended": "Let most weeks in one full turn nourish the whole garden."
    case "many_angles": "Keep returning until every angle feels familiar."
    case "no_weak_link": "Let no enabled link go unfed."
    case "perfect_form": "Let every enabled front lock into one complete formation."
    case "full_arsenal": "Return to the whole armory until every tool feels used."
    case "full_spectrum": "Carry complete coverage through half a year."
    case "no_cold_corners": "Keep every corner warm, block after block."
    case "bottomless": "Return to the tools until the arsenal has no bottom."
    case "momentum": "Let repeated work begin to move as one."
    case "quiet_answer": "Let one forward week answer another."
    case "live_current": "Keep most weeks in one full turn moving forward."
    case "bounce_back": "Let familiar work gather charge, session by session."
    case "chain_reaction": "Bank enough forward weeks to make a chain."
    case "undercurrent": "Let the current survive one block after another."
    case "second_wind": "Keep the current rising through familiar work."
    case "hidden_reserve": "Keep the quiet pressure alive for half a year."
    case "unbowed": "Let failed weeks pass without surrendering the current."
    case "phoenix": "Carry the current until no storm can bind it."
    case "still_thunder": "Let a year of forward weeks speak softly."
    case "greencrown": "Make the burned ground carry a lasting current."
    case "raised_bar": "Name a higher standard, then make it ordinary."
    case "baseline": "Give the needle its first true line."
    case "first_bearing": "Hold the first Passage until its midpoint comes into view."
    case "first_watch": "Bring the first Passage safely to land."
    case "trim_the_sails": "Chart the departure of a second Passage."
    case "steady_hand": "Hold the second Passage steady to its midpoint."
    case "set_the_course": "Prove a second Passage from departure to landfall."
    case "cross_bearing": "Let three completed voyages establish a fourth."
    case "true_north": "Find the midpoint of the fourth Passage."
    case "held_course": "Bring the fourth Passage to land without losing its purpose."
    case "master_of_seasons": "Let seven completed Passages open the eighth."
    case "clockspire_engine": "Bank enough four-week rhythms to wake the Engine."
    case "polaris": "Let the eighth Passage find its fixed star."
    case "great_circle": "Close eight full Passages into one endless line."
    case "range_warden": "Keep the range, cover every front, and land clean."
    case "unified_theory": "Complete the recovery experiment, cycle after cycle."
    case "perpetual_motion": "Keep the machine moving by knowing when to rest."
    case "master_of_arms": "Keep every enabled front in the work for a long campaign."
    case "wellspring_eternal": "Let complete coverage become an endless source."
    case "atlas_age": "Let eighty solid weeks become an age."
    default: "Some trophies keep their secrets. Keep training."
    }
}

// MARK: - Locked badge detail

func rewardText(for definition: ProgressionConfig.BadgeDef) -> String {
    guard let track = PatronUnlocks.rewardTrack(forBadgeKey: definition.key) else {
        return "BADGE REWARD"
    }
    switch track {
    case .form:
        let rung = switch definition.rarity {
        case .bronze: "FORM I"
        case .silver: "FORM II"
        case .gold: "FORM III"
        case .legendary: "FORM FINAL"
        }
        let issued = definition.character == .vego && definition.rarity == .bronze
            ? " · CERTIFIES DEFAULT" : ""
        if definition.key == "phoenix" { return "\(rung) + SHATTERED CHAMBER" }
        return rung + issued
    case .scouter:
        let material = switch definition.rarity {
        case .bronze: "IRON"
        case .silver: "STEEL"
        case .gold: "GOLD"
        case .legendary: "PRISMATIC"
        }
        let issued = definition.character == .vego && definition.rarity == .bronze
            ? " · CERTIFIES DEFAULT" : ""
        return "SCOUTER · \(material)" + issued
    case .realm:
        let key = RealmUnlocks.domainKey(for: definition.character, rarity: definition.rarity)
        guard let realm = ChamberBackground(rawValue: key) else { return "REALM" }
        return "REALM · \(realm.title.uppercased())"
    }
}

/// Use the same reward art as the Power tab, even after the badge has been earned.
private struct BadgeRewardRow: View {
    let definition: ProgressionConfig.BadgeDef
    let earned: Bool

    var body: some View {
        if let track = PatronUnlocks.rewardTrack(forBadgeKey: definition.key) {
            HStack(spacing: 12) {
                PatronRewardPreview(character: definition.character, track: track,
                                    rarity: definition.rarity, completed: earned)
                VStack(alignment: .leading, spacing: 4) {
                    Text(definition.character.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettColor.bone)
                    Text(rewardText(for: definition))
                        .font(.system(.caption, design: .monospaced).weight(.bold))
                        .foregroundStyle(SettColor.heroCyan)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Locked trophies disclose the complete contract, reward, and cached progress.
/// Their illustration stays veiled until earned, preserving the reveal without
/// forcing the user to reverse-engineer what the app expects.
struct LockedBadgeSheet: View {
    let definition: ProgressionConfig.BadgeDef
    let progress: BadgeProgress?

    var body: some View {
        ScrollView {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(SettColor.card)
                    .frame(width: PowerBadgeSizing.detailMedallion,
                           height: PowerBadgeSizing.detailMedallion)
                BadgeSigilView(key: definition.key, size: PowerBadgeSizing.detailSigil)
                    .colorMultiply(Color(white: 0.13))
                    .opacity(0.6)
                    .blur(radius: 1)
                Circle()
                    .strokeBorder(definition.rarity.badgeRingStyle, lineWidth: 2)
                    .opacity(0.45)
                    .frame(width: PowerBadgeSizing.detailMedallion,
                           height: PowerBadgeSizing.detailMedallion)
                Image(systemName: "lock.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.top, 28)
            .accessibilityHidden(true)
            Eyebrow("LOCKED · \(definition.rarity.rawValue.uppercased())")
            Text(definition.name)
                .font(.title2.bold())
                .foregroundStyle(SettColor.bone)
                .multilineTextAlignment(.center)
            BadgeRewardRow(definition: definition, earned: false)
            Text(criteriaText(for: definition.key))
                .font(.subheadline)
                .foregroundStyle(SettColor.bone)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
            BadgeProgressBar(
                progress: progress ?? BadgeProgress(
                    fraction: 0, earnedLabel: "No qualifying evidence yet"),
                height: 9)
                .padding(.top, 4)
            Text("Earn this badge to reveal its artwork.")
                .font(.footnote)
                .foregroundStyle(SettColor.ash)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
