import Foundation
import SwiftData

public extension ModelContainer {
    /// The app's on-disk container. If the store can't be opened — an incompatible
    /// schema change with no lightweight migration would otherwise `fatalError`-crash-loop
    /// every existing user on launch — the old store is moved into a recoverable
    /// quarantine directory before a fresh store is built. No database bytes are deleted.
    /// A formal `SchemaMigrationPlan` remains preferable for known schema transitions.
    static func sett() throws -> ModelContainer {
        let schema = Schema(SettSchema.allModels)
        let config = ModelConfiguration("Sett", schema: schema)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            try quarantineStore(at: config.url)
            return try ModelContainer(for: schema, configurations: [config])
        }
    }

    /// Move the SQLite store (and its `-wal`/`-shm` siblings) into one uniquely named
    /// recovery directory beside the store. Renames on the same volume preserve the
    /// original bytes; a partial failure leaves already-moved files in that directory
    /// and untouched files at the source, never silently deleting either side.
    @discardableResult
    internal static func quarantineStore(at url: URL, now: Date = .now) throws -> URL? {
        let fm = FileManager.default
        let sources = ["", "-wal", "-shm"].map {
            URL(fileURLWithPath: url.path + $0)
        }
        let existing = sources.filter { fm.fileExists(atPath: $0.path) }
        guard !existing.isEmpty else { return nil }

        let recoveryRoot = url.deletingLastPathComponent()
            .appendingPathComponent("\(url.lastPathComponent).recovery", isDirectory: true)
        try fm.createDirectory(at: recoveryRoot, withIntermediateDirectories: true)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let stamp = formatter.string(from: now)
            .replacingOccurrences(of: ":", with: "-")
        let destination = recoveryRoot.appendingPathComponent(
            "\(stamp)-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: destination, withIntermediateDirectories: false)

        for source in existing {
            try fm.moveItem(at: source,
                            to: destination.appendingPathComponent(source.lastPathComponent))
        }
        return destination
    }

    /// In-memory container for tests and previews.
    static func settTest() throws -> ModelContainer {
        let schema = Schema(SettSchema.allModels)
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}

public extension ModelContext {
    /// Fetch-or-create the SaiyanState singleton.
    func saiyanState() -> SaiyanState {
        let descriptor = FetchDescriptor<SaiyanState>()
        if let states = try? fetch(descriptor), !states.isEmpty {
            let newest = states.sorted {
                if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
                return $0.id.uuidString < $1.id.uuidString
            }.first!
            let canonical = states.first { $0.id == SaiyanState.singletonID }
                ?? states.sorted { $0.id.uuidString < $1.id.uuidString }.first!
            canonical.powerLevel = newest.powerLevel
            canonical.allTimePeakPL = states.map(\.allTimePeakPL).max() ?? newest.allTimePeakPL
            if states.count > 1 {
                let stored = states.compactMap(\.milestoneRealmKeysRaw)
                if !stored.isEmpty {
                    canonical.milestoneRealmKeysRaw = Set(stored.flatMap { $0.split(separator: ",") })
                        .sorted().joined(separator: ",")
                }
            }
            canonical.characterKeyRaw = newest.characterKeyRaw
            canonical.transformationTierRaw = newest.transformationTierRaw
            canonical.characterXPJSON = newest.characterXPJSON
            canonical.progressionTimeZoneIdentifier = canonical.progressionTimeZoneIdentifier
                ?? states.sorted { $0.id.uuidString < $1.id.uuidString }
                    .compactMap(\.progressionTimeZoneIdentifier).first
            canonical.updatedAt = states.map(\.updatedAt).max() ?? newest.updatedAt
            canonical.needsPush = states.contains(where: \.needsPush)
            for duplicate in states where duplicate !== canonical { delete(duplicate) }
            if canonical.id != SaiyanState.singletonID { canonical.id = SaiyanState.singletonID }
            return canonical
        }
        let fresh = SaiyanState()
        insert(fresh)
        return fresh
    }

    /// Fetch-or-create the SyncState singleton.
    func syncState() -> SyncState {
        let descriptor = FetchDescriptor<SyncState>()
        if let states = try? fetch(descriptor), !states.isEmpty {
            let canonical = states.first { $0.id == SyncState.singletonID }
                ?? states.sorted { $0.id.uuidString < $1.id.uuidString }.first!
            canonical.lastServerSeq = states.map(\.lastServerSeq).max() ?? 0
            canonical.lastPushAt = states.compactMap(\.lastPushAt).max()
            canonical.lastPullAt = states.compactMap(\.lastPullAt).max()
            for duplicate in states where duplicate !== canonical { delete(duplicate) }
            if canonical.id != SyncState.singletonID { canonical.id = SyncState.singletonID }
            return canonical
        }
        let fresh = SyncState()
        insert(fresh)
        return fresh
    }

    /// Fetch-or-create the durable rival-cycle singleton.
    func rivalState() -> RivalState {
        let descriptor = FetchDescriptor<RivalState>()
        if let states = try? fetch(descriptor), !states.isEmpty {
            let newest = states.sorted {
                if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
                return $0.id.uuidString < $1.id.uuidString
            }.first!
            let canonical = states.first { $0.id == RivalState.singletonID }
                ?? states.sorted { $0.id.uuidString < $1.id.uuidString }.first!
            canonical.cycle = max(newest.cycle, states.map(\.cycle).max() ?? newest.cycle)
            canonical.currentForm = newest.currentForm
            canonical.formStartPL = newest.formStartPL
            canonical.formStartDate = newest.formStartDate
            canonical.pendingFormReveal = newest.pendingFormReveal
            canonical.rebirthAnnounce = states.contains(where: \.rebirthAnnounce)
            canonical.awaitingRebirth = states.contains(where: \.awaitingRebirth)
            canonical.highestSeenForm = states.map(\.highestSeenForm).max() ?? newest.highestSeenForm
            canonical.migratedLegacyDefaults = states.contains(where: \.migratedLegacyDefaults)
            canonical.createdAt = states.map(\.createdAt).min() ?? newest.createdAt
            canonical.updatedAt = states.map(\.updatedAt).max() ?? newest.updatedAt
            canonical.needsPush = states.contains(where: \.needsPush)
            var userCloses: [String: Int] = [:]
            var rivalCloses: [String: Int] = [:]
            for state in states.sorted(by: { $0.updatedAt < $1.updatedAt }) {
                userCloses.merge(state.weeklyPLHistory) { _, newer in newer }
                rivalCloses.merge(state.weeklyRivalPLHistory) { _, newer in newer }
            }
            canonical.weeklyPLHistory = userCloses
            canonical.weeklyRivalPLHistory = rivalCloses
            for duplicate in states where duplicate !== canonical { delete(duplicate) }
            if canonical.id != RivalState.singletonID { canonical.id = RivalState.singletonID }
            return canonical
        }
        let fresh = RivalState()
        insert(fresh)
        return fresh
    }
}
