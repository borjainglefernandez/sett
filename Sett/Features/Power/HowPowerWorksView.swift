import SwiftUI
import SettCore

/// The Scouter Manual: how the ONE number works. Post-collapse there is a single
/// spine — Power Level — with exactly three levers (strength, volume, streak), an
/// endless Forms ladder above it, and Vexeth pacing the race. Every number shown is
/// read from progression_config.json via ProgressionStore, so the prose can never
/// drift from the engine — only structure and flavor text live here. Reached from
/// the Power tab's info button.
struct HowPowerWorksView: View {
    @Environment(ProgressionStore.self) private var progression
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    powerLevelCard
                    scannerRailCard
                    whatCountsCard
                    formsCard
                    surgeCard
                    rivalCard
                }
                .padding(16)
            }
            .dungeonBackground()
            .navigationTitle("How Power Works")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var config: ProgressionConfig? { progression.config }

    // MARK: The spine — PL and its three levers

    private var powerLevelCard: some View {
        let pl = config?.powerLevel
        let strengthDays = pl?.strengthWindowDays ?? 90
        let strengthGraceDays = pl?.strengthDisableGraceDays ?? 90
        let volumeDays = pl?.volumeWindowDays ?? 28
        let volumeTarget = pl?.volumeTargetPerStrength ?? 6
        let volumeBonus = Int(((pl?.maxVolumeBonus ?? 0.15) * 100).rounded())
        let consistencyBonus = pl?.maxConsistencyBonus ?? 0.50
        let consistencyCorePercent = Int((consistencyBonus * 100).rounded())
        let halfLife = pl?.consistencyHalfLifeWeeks ?? 12
        let fullMixShare = consistencyBonus
            / (1 + (pl?.maxVolumeBonus ?? 0.15) + consistencyBonus)
        let noVolumeShare = consistencyBonus / (1 + consistencyBonus)
        return VStack(alignment: .leading, spacing: 10) {
            Label("The one number", systemImage: "bolt.fill")
                .font(.headline)
            bullet("""
                Three things move your power level: how strong you are, how much \
                you've been lifting, and how often you show up. Nothing else.
                """)
            bullet("""
                Strength — your best verified estimated max in each enabled strength \
                region over the last \(strengthDays) days, averaged and scaled to the \
                same six-region standard for everyone. Disabled body parts do not \
                permanently lower the score.
                """)
            bullet("""
                A removed region stays in the baseline for \(strengthGraceDays) days \
                and while recent lift evidence remains. That prevents toggling a weak \
                region off for an instant Power-Level spike.
                """)
            bullet("Strength is the foundation: \((pl?.strengthWeight ?? 4).formatted()) × Strength Score becomes your core Power Level.")
            bullet("""
                Recent work — verified productive volume from the last \(volumeDays) \
                days, divided into a weekly reading. Full readiness is around \
                \(volumeTarget.formatted()) × Strength Score and can add at most \
                \(volumeBonus)% of the strength core, so junk volume cannot take over.
                """)
            bullet("""
                Consistency — every qualifying streak week fills more of a \
                \(consistencyCorePercent)%-of-core allowance. Half of the remaining \
                allowance is filled every \(halfLife.formatted()) weeks, so there is \
                no hard week cutoff and returns gradually taper. A week needs 2 \
                training days; banked shields protect eligible misses.
                """)
            footnote("At mature consistency, this is about \(fullMixShare.formatted(.percent.precision(.fractionLength(0)))) of total PL with full recent work, or \(noVolumeShare.formatted(.percent.precision(.fractionLength(0)))) when that lane is empty. Strength always remains the largest component.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: The functional scanner rail

    private var scannerRailCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Reading the scanner rail", systemImage: "ruler")
                .font(.headline)
            bullet("Filled segments are the live reading. Every patron draws them differently, but the measurement never changes.")
            bullet("During a workout, the fill is your current output as a percentage of the displayed ceiling. The bone marker is last session; a full rail means you reached the ceiling, while PEAK calls out anything beyond it.")
            bullet("On Home, the cyan fill is progress through your current Form, the bone marker is your previous scan, and a full rail reaches the next Form.")
            footnote("BASE means there is no trustworthy ceiling yet, so the scanner calibrates instead of showing a made-up partial bar. Crossing a Form resets the Home scale explicitly.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: What counts (anti-cheese, unchanged rules)

    private var whatCountsCard: some View {
        let effective = config?.effectiveSet
        let qualifying = config?.qualifyingWorkout
        let minReps = effective?.minReps ?? 1
        let maxReps = effective?.maxReps ?? 100
        let fullVolumeReps = effective?.fullVolumeReps ?? 30
        let overflowPercent = Int(((effective?.overflowVolumeRepFactor ?? 0.25) * 100).rounded())
        let minFraction = Int(((effective?.minFractionOfBestE1RM ?? 0.4) * 100).rounded())
        let perExercise = effective?.maxSetsPerExercisePerWorkout ?? 6
        let perWorkout = effective?.maxSetsPerWorkout ?? 30
        let minSets = qualifying?.minEffectiveSets ?? 8
        let minMinutes = qualifying?.minDurationMinutes ?? 25
        return VStack(alignment: .leading, spacing: 10) {
            Label("What counts", systemImage: "checkmark.seal")
                .font(.headline)
            bullet("A set counts when it's between \(minReps) and \(maxReps) reps.")
            bullet("""
                Each set is scored by its estimated one-rep max. Rep credit stops \
                at \(ProgressEngine.e1rmRepCap), since a 20-rep burnout set says \
                little about your max. That cap never discards the set.
                """)
            bullet("""
                For the Power-Level volume lane, reps through \(fullVolumeReps) count \
                in full and reps above that count at \(overflowPercent)% each, up to \
                \(maxReps). High-rep lateral raises and calisthenics still move power \
                without making 100-rep sets a shortcut to max strength.
                """)
            bullet("""
                Once a lift has some history, a set has to reach at least \
                \(minFraction)% of your best estimated one-rep max to count.
                """)
            bullet("For Power Level scoring, only the first \(perExercise) sets of an exercise count, up to \(perWorkout) in a workout.")
            bullet("A workout qualifies once it has \(minSets) or more valid working sets and runs at least \(minMinutes) active minutes.")
            bullet("A surprise personal best stays provisional until a later session backs it up.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: The Forms ladder (endless)

    private var formsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Transformation forms", systemImage: "flame.fill")
                .font(.headline)
            ForEach(Array(UserForm.namedThresholds.dropFirst()), id: \.floor) { entry in
                valueRow(entry.title, "\(entry.floor.formatted()) PL")
            }
            valueRow("ZENITH II, III, …", "every \(UserForm.zenithStep.formatted()) PL after")
            footnote("The ladder has no top. There's always another form ahead.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: The surge (rest-day respect, post-XP)

    private var surgeCard: some View {
        let multiplier = config?.powerLevel.restedSurgeMultiplier ?? 1.25
        return VStack(alignment: .leading, spacing: 10) {
            Label("Rest days count too", systemImage: "moon.zzz.fill")
                .font(.headline)
            bullet("""
                Take a full rest day and your next qualifying session gets a surge — \
                its volume counts ×\(multiplier.formatted()) in the scanner window.
                """)
            bullet("You'll see it on the post-workout summary as a rested bonus.")
            bullet("Resting never breaks your weekly streak — only a missed session can, and your shields cover those.")
            footnote("Recovery is part of the work.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: The rival (endless race)

    private var rivalCard: some View {
        let rival = config?.rivalValues
        let growthPercent = (rival?.weeklyGrowthRate ?? 0.005) * 100
        let seedPercent = Int(((rival?.startFactorOfOpeningPL ?? 1.35) * 100).rounded())
        let surgePercent = Int(((rival?.surgeFactor ?? 1.12) * 100).rounded())
        let rebirthPercent = Int(((rival?.rebirthFactorOfCurrentPL ?? 1.25) * 100).rounded())
        let seedDays = rival?.seedAfterQualifyingDays ?? 4
        let floor = rival?.minStartPL ?? 2_500
        let days = rival?.minDaysPerForm ?? 21
        let sessions = rival?.minSessionsPerForm ?? 8
        return VStack(alignment: .leading, spacing: 10) {
            Label("Emperor Vexeth", systemImage: "arrow.triangle.2.circlepath")
                .font(.headline)
                .foregroundStyle(SettColor.villainCrimson)
            bullet("After \(seedDays) qualifying days, Vexeth opens at the higher of \(floor.formatted()) PL or \(seedPercent)% of your settled reading.")
            bullet("Each form follows its own fixed \(String(format: "%.1f", growthPercent))%-per-active-week curve. It never copies your pace, and a week with no qualifying session adds nothing.")
            bullet("A form can break only after \(days) days and \(sessions) qualifying session-days in it, and only when your PL is higher than his.")
            bullet("Forms II and III surge to \(surgePercent)% of your PL. Beat Form III and the victory freezes in place; the first rebirth waits until every Vego Gold objective is complete.")
            footnote("When the gate opens, he returns as Form I at \(rebirthPercent)% of your current PL. Only the rivalry resets—your forms, badges, records, and history never do.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    // MARK: Row helpers

    private func valueRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.bone)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(SettColor.heroCyan)
        }
        .accessibilityElement(children: .combine)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .font(.headline)
                .foregroundStyle(SettColor.heroCyan)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(SettColor.bone)
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(SettColor.ash)
    }
}
