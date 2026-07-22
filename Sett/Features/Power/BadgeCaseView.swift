import SwiftUI
import SwiftData
import UIKit
import SettCore

/// Commissioned badge art, keyed one-to-one with progression_config.json.
/// The full-bleed square is clipped back into the existing medallion geometry so
/// rarity continues to read from the surrounding frame rather than the artwork.
struct BadgeSigilView: View {
    let key: String
    var size: CGFloat

    /// Only a subset of the 30 progression badges have commissioned `Badge_<key>`
    /// art so far. Anything without art falls back to the SF medal so the case
    /// never renders an empty medallion — the same "never show an empty icon" rule
    /// the exercise art follows. Locked cells desaturate this view via `.grayscale`,
    /// which dims either the sigil or the fallback medal into a silhouette.
    private var hasCommissionedArt: Bool {
        UIImage(named: "Badge_\(key)") != nil
    }

    var body: some View {
        Group {
            if hasCommissionedArt {
                Image("Badge_\(key)")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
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

/// The trophy case: badges arranged on rarity shelves (legendary at the top,
/// bronze at the foot), each shelf a labelled row with its own claimed count.
/// Earned trophies stand lit in their rarity frame; the rest are SEALED — the
/// sigil crushed to a veiled silhouette behind a lock, its true name and exact
/// criteria hidden, offering only a cryptic line of how it might be won. Earning
/// it is what reveals the truth (name + real criteria) in the detail sheet.
struct BadgeCaseView: View {
    @Environment(AppServices.self) private var services

    @Environment(ProgressionStore.self) private var progression

    @Query private var awards: [BadgeAward]

    @State private var selectedAward: BadgeAward?
    @State private var lockedPeek: LockedBadgePeek?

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
        ScrollView {
            if allBadges.isEmpty {
                EmptyChamber(title: "Trophy case unavailable",
                             message: "Couldn't load the trophy room — try again shortly.")
                    .frame(maxWidth: .infinity, minHeight: 400)
            } else {
                VStack(alignment: .leading, spacing: 26) {
                    caseHeader
                    ForEach(shelves, id: \.rarity) { shelf in
                        shelfSection(shelf)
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
            LockedBadgeSheet(definition: peek.definition)
        }
    }

    // MARK: Data — all badges, and the rarity shelves (rarest first)

    private var allBadges: [ProgressionConfig.BadgeDef] {
        progression.config?.badges ?? []
    }

    private struct Shelf { let rarity: BadgeRarity; let badges: [ProgressionConfig.BadgeDef] }

    /// One shelf per rarity that has any badge, legendary → bronze, names sorted.
    private var shelves: [Shelf] {
        BadgeRarity.allCases.reversed().compactMap { rarity in
            let group = allBadges.filter { $0.rarity == rarity }.sorted { $0.name < $1.name }
            return group.isEmpty ? nil : Shelf(rarity: rarity, badges: group)
        }
    }

    private func award(for key: String) -> BadgeAward? {
        awards.first { $0.badgeKey == key }
    }

    private func earnedCount(_ badges: [ProgressionConfig.BadgeDef]) -> Int {
        badges.filter { award(for: $0.key) != nil }.count
    }

    // MARK: Header — the case's overall completion

    private var caseHeader: some View {
        let total = allBadges.count
        let earned = earnedCount(allBadges)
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
        }
    }

    // MARK: Shelf — a labelled rarity row + its grid + a shelf rule

    private func shelfSection(_ shelf: Shelf) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(shelf.rarity.rawValue.uppercased())
                Spacer()
                Text("\(earnedCount(shelf.badges))/\(shelf.badges.count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.ash)
            }
            LazyVGrid(columns: columns, alignment: .center, spacing: 18) {
                ForEach(shelf.badges, id: \.key) { badgeCell($0) }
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
    private func badgeCell(_ definition: ProgressionConfig.BadgeDef) -> some View {
        if let award = award(for: definition.key) {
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
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(SettColor.card)
                    BadgeSigilView(key: definition.key, size: 56)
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
                .frame(width: 64, height: 64)
                Text(definition.name)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.bone)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .frame(height: 34, alignment: .top)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 132, maxHeight: 132, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettColor.cardNested))
            .frameMaterial(definition.rarity.badgeFrameMaterial)
        }
        .buttonStyle(.plain)
        .accessibilityLabel({
            var label = "\(definition.name), \(definition.rarity.rawValue) badge, earned"
            if let count = services.progression.snapshot?.badgeCounts[definition.key], count >= 2 {
                label += ", earned \(count) times"
            }
            return label
        }())
    }

    /// Sealed slot: the sigil crushed to a veiled silhouette behind a lock, no name,
    /// only a cryptic line. Tapping opens the peek sheet with the full riddle. The
    /// rarity frame still reads, so you can see a legendary is waiting — just not what.
    private func sealedCell(_ definition: ProgressionConfig.BadgeDef) -> some View {
        Button {
            lockedPeek = LockedBadgePeek(definition: definition)
            Haptics.light()
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(SettColor.card)
                    // Crushed to a silhouette (same multiply veil as sealed patrons)
                    // — shape only, no colour or readable detail.
                    BadgeSigilView(key: definition.key, size: 56)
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
                .frame(width: 64, height: 64)
                Text(crypticHint(for: definition.key))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .italic()
                    .foregroundStyle(SettColor.iron)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .frame(height: 34, alignment: .top)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 132, maxHeight: 132, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettColor.cardNested))
            .frameMaterial(definition.rarity.badgeFrameMaterial)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sealed \(definition.rarity.rawValue) trophy. \(crypticHint(for: definition.key))")
    }
}

/// Sheet-identity wrapper for a sealed badge peek (BadgeDef isn't Identifiable).
private struct LockedBadgePeek: Identifiable {
    let definition: ProgressionConfig.BadgeDef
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
                    .frame(width: 96, height: 96)
                Circle()
                    .strokeBorder(medallionRing, lineWidth: 2)
                    .frame(width: 96, height: 96)
                BadgeSigilView(key: award.badgeKey, size: 88)
                AuraBurstView(gold: true)
                    .frame(width: 220, height: 220)
            }
            .frame(height: 140)
            .padding(.top, 24)
            Text(definition?.name ?? award.badgeKey)
                .font(.title2.bold())
            rarityCapsule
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

// MARK: - Criteria copy (all 30 badge keys in progression_config.json)

/// Short human-readable earn criteria, shown on locked badges and detail sheets.
func criteriaText(for key: String) -> String {
    switch key {
    // Vego — PRs & power
    case "new_ceiling": "Set your first verified PR"
    case "limit_break": "Reach 10 verified PRs"
    case "walking_legend": "Reach 50 verified PRs"
    case "triple_threat": "Verified PRs in 3 muscle categories in one week"
    case "perfect_form": "Every exercise net-positive in a 4+ exercise workout"
    case "scanner_breaker": "Push your power level past 9,000"
    case "rival_slayer": "Out-climb one of Vexeth's forms"
    case "singularity_witness": "Drive Vexeth to his final form"
    // Barok — volume
    case "twenty_ton_day": "Lift 20,000 lb in a single workout"
    case "hundred_grand": "Reach 100,000 lb lifetime tonnage"
    case "million_pound_club": "Reach 1,000,000 lb lifetime tonnage"
    case "ten_million": "Reach 10,000,000 lb lifetime tonnage"
    case "in_the_zone": "Every muscle group in its productive range in one week"
    // Nyra — streaks
    case "ignition": "Finish your first qualifying workout"
    case "steady_flame": "Train 2+ days a week for 4 straight weeks"
    case "chamber_regular": "Train 3+ days a week for 4 straight weeks"
    case "chamber_resident": "Train 3+ days a week for 12 straight weeks"
    case "unbroken_year": "Train at least once a week for 52 straight weeks"
    // Torren — goals & adherence
    case "goal_getter": "Complete your first goal"
    case "marksman": "Complete a PR-target goal"
    case "serial_achiever": "Complete 10 goals"
    case "by_the_book": "Log 12 workouts on their planned routine day"
    case "planners_pride": "Hit every planned routine day for 4 straight weeks"
    // Luma — sleep & recovery
    case "lab_partner": "Connect Oura and sync 7 nights"
    case "well_rested": "5 workouts after 80+ sleep scores within 30 days"
    case "recovery_protocol": "Sleep 7+ hours all week and train 3 days in it"
    // Gosi — breadth & dawn
    case "explorer": "Train 20 different exercises"
    case "full_arsenal": "Hit all 6 muscle categories within 7 days"
    case "dawn_patrol": "Start 10 workouts before 7 AM"
    // Zyn — momentum & comebacks
    case "momentum": "5 straight net-positive sessions of the same workout"
    case "midnight_oil": "Start 10 workouts after 9 PM"
    case "return_to_form": "After a 21-day break, train 3 times within 14 days"
    case "reforged": "Match a pre-break PR within 60 days of returning"
    default: "Criteria classified — keep training"
    }
}

// MARK: - Cryptic hints (shown on SEALED badges — the riddle, not the recipe)

/// A short, evocative line hinting at how a sealed badge is won — the exact
/// numbers stay hidden until it's earned (then `criteriaText` reveals the truth).
func crypticHint(for key: String) -> String {
    switch key {
    // Vego — PRs & power
    case "new_ceiling": "Break a limit that's never bent."
    case "limit_break": "Shatter ten ceilings."
    case "walking_legend": "Fifty ceilings, fallen."
    case "triple_threat": "Records across the body in one week."
    case "perfect_form": "A session where nothing slips."
    case "scanner_breaker": "Climb past what the scouter can hold."
    case "rival_slayer": "Force the Crimson to change."
    case "singularity_witness": "Drive him to his final shape."
    // Barok — volume
    case "twenty_ton_day": "Move a mountain in one session."
    case "hundred_grand": "A hundred thousand pounds, all told."
    case "million_pound_club": "A seven-figure weight, lifted a set at a time."
    case "ten_million": "Eight figures of iron."
    case "in_the_zone": "A week in perfect balance — none starved, none drowned."
    // Nyra — streaks
    case "ignition": "Simply begin."
    case "steady_flame": "A month with no dark week."
    case "chamber_regular": "A steadier month, three days deep."
    case "chamber_resident": "A full season, unbroken."
    case "unbroken_year": "A full turn of the sun, never guttering."
    // Torren — goals & adherence
    case "goal_getter": "Name a target. Reach it."
    case "marksman": "Call your shot on a lift — then land it."
    case "serial_achiever": "Ten promises kept."
    case "by_the_book": "Follow the plan, day after planned day."
    case "planners_pride": "A month the plan never slipped."
    // Luma — sleep & recovery
    case "lab_partner": "Let the night be measured."
    case "well_rested": "Arrive rested, again and again, and train."
    case "recovery_protocol": "A week of deep sleep — the work still done."
    // Gosi — breadth & dawn
    case "explorer": "Wander the whole armory."
    case "full_arsenal": "Every front of the body inside a week."
    case "dawn_patrol": "Train while the world still sleeps."
    // Zyn — momentum & comebacks
    case "momentum": "The same climb, over and over, never slipping back."
    case "midnight_oil": "Train when the lamps burn low."
    case "return_to_form": "Vanish — then return, and return again."
    case "reforged": "Reclaim an old peak from the long dark."
    default: "Some trophies keep their secrets. Keep training."
    }
}

// MARK: - Sealed badge peek sheet (the cryptic reveal, no spoilers)

/// Tapping a sealed trophy opens this: the veiled silhouette, its rarity, and the
/// cryptic line — never the real name or exact numbers. Earning it is what lifts
/// the veil (in `BadgeDetailSheet`).
private struct LockedBadgeSheet: View {
    let definition: ProgressionConfig.BadgeDef

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(SettColor.card)
                    .frame(width: 108, height: 108)
                BadgeSigilView(key: definition.key, size: 96)
                    .colorMultiply(Color(white: 0.13))
                    .opacity(0.6)
                    .blur(radius: 1)
                Circle()
                    .strokeBorder(definition.rarity.badgeRingStyle, lineWidth: 2)
                    .opacity(0.45)
                    .frame(width: 108, height: 108)
                Image(systemName: "lock.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.top, 28)
            Eyebrow("SEALED · \(definition.rarity.rawValue.uppercased())")
            Text(crypticHint(for: definition.key))
                .font(.title3.italic())
                .foregroundStyle(SettColor.bone)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
            Text("Earn it to reveal what it is.")
                .font(.footnote)
                .foregroundStyle(SettColor.ash)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sealed \(definition.rarity.rawValue) trophy. \(crypticHint(for: definition.key)) Earn it to reveal what it is.")
    }
}
