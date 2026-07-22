import Foundation
import SwiftData

/// Loads the frozen 67-exercise catalog. Idempotent: inserts only ids not already present,
/// so re-running never duplicates and never touches user edits.
@MainActor
public enum SeedLoader {
    public struct SeedExercise: Decodable {
        public let id: UUID
        public let name: String
        public let muscle: String
        /// Optional secondary muscle rawValue; absent ⇒ isolation (single muscle).
        public let secondary: String?
        public let equipment: String
    }

    @discardableResult
    public static func seedExercises(into context: ModelContext) throws -> Int {
        guard let url = Bundle.module.url(forResource: "ExerciseSeed", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let seeds = try JSONDecoder().decode([SeedExercise].self, from: Data(contentsOf: url))

        let existing = try context.fetch(FetchDescriptor<Exercise>())
        let existingByID = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        var inserted = 0
        var backfilled = 0
        for seed in seeds {
            let secondaryRaw = seed.secondary.flatMap { Muscle(rawValue: $0)?.rawValue }
            if let row = existingByID[seed.id] {
                // Backfill the (new) secondary muscle onto an already-seeded shared
                // catalog row — so existing installs pick it up without re-seeding.
                // Custom rows the user owns are never touched.
                if !row.isCustom, row.secondaryMuscleRaw != secondaryRaw {
                    row.secondaryMuscleRaw = secondaryRaw
                    backfilled += 1
                }
                continue
            }
            let exercise = Exercise(
                id: seed.id,
                name: seed.name,
                muscle: Muscle(rawValue: seed.muscle) ?? .other,
                secondaryMuscle: seed.secondary.flatMap(Muscle.init(rawValue:)),
                equipment: Equipment(rawValue: seed.equipment) ?? .machine,
                isCustom: false
            )
            exercise.needsPush = false // catalog rows are shared with the server already
            context.insert(exercise)
            inserted += 1
        }
        if inserted > 0 || backfilled > 0 { try context.save() }
        return inserted
    }
}
