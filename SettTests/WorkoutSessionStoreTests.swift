import Testing
import Foundation
import SwiftData
@testable import Sett
@testable import SettCore

/// The store's mutation methods run @MainActor over a real (in-memory) SwiftData
/// container — the exact churned paths (duplicate / move / delete) that had no coverage
/// because they live in the app module, not SettCore.
@MainActor
@Suite("WorkoutSessionStore mutations")
struct WorkoutSessionStoreTests {

    private func makeStore() throws -> (store: WorkoutSessionStore, ctx: ModelContext) {
        let container = try ModelContainer.settTest()
        let store = WorkoutSessionStore(container: container,
                                        settings: UserSettingsStore(),
                                        progression: ProgressionStore())
        return (store, container.mainContext)
    }

    private func exercise(_ name: String, muscle: Muscle = .chest) -> Exercise {
        Exercise(name: name, muscle: muscle, equipment: .machine)
    }

    private func attach(_ exercise: Exercise, to workout: Workout, at index: Int,
                        group: String? = nil, target: Int = 3) -> WorkoutExercise {
        let row = WorkoutExercise(orderIndex: index, exercise: exercise)
        row.supersetGroupRaw = group
        row.targetSets = target
        row.workout = workout
        return row
    }

    private func logReference(_ ctx: ModelContext, on row: WorkoutExercise,
                              grams: Int = 100_000, reps: Int = 10) {
        let set = SetEntry(orderIndex: 0, weightGrams: grams, entryUnit: .kg,
                           reps: reps, completedAt: row.workout?.startedAt ?? .now)
        set.workoutExercise = row
        ctx.insert(set)
    }

    @discardableResult
    private func seedWorkout(_ ctx: ModelContext, setCount: Int)
        -> (workout: Workout, exercise: WorkoutExercise, sets: [SetEntry]) {
        let ex = Exercise(name: "Bench", muscle: .chest, equipment: .barbell)
        ctx.insert(ex)
        let workout = Workout(title: "Test")
        ctx.insert(workout)
        let we = WorkoutExercise(orderIndex: 0, exercise: ex)
        we.workout = workout
        ctx.insert(we)
        var sets: [SetEntry] = []
        for i in 0..<setCount {
            let s = SetEntry(orderIndex: i, weightGrams: 100_000 + i * 10_000, entryUnit: .lb, reps: 5)
            s.workoutExercise = we
            ctx.insert(s)
            sets.append(s)
        }
        try? ctx.save()
        return (workout, we, sets)
    }

    @Test("duplicateSet clones into the next slot and bumps siblings — dense, no collision")
    func duplicateSet() throws {
        let (store, ctx) = try makeStore()
        let (_, we, sets) = seedWorkout(ctx, setCount: 3)   // orderIndex 0,1,2
        store.duplicateSet(sets[0])                          // clone right after set 0
        let ordered = we.orderedSets
        #expect(ordered.count == 4)
        #expect(ordered[1].weightGrams == sets[0].weightGrams)
        #expect(ordered[1].reps == sets[0].reps)
        #expect(ordered[1].id != sets[0].id)
        #expect(ordered.map(\.orderIndex) == [0, 1, 2, 3])   // densified, no duplicate index
    }

    @Test("moveSet reorders within the exercise and re-densifies orderIndex")
    func moveSet() throws {
        let (store, ctx) = try makeStore()
        let (_, we, sets) = seedWorkout(ctx, setCount: 3)
        let firstWeight = sets[0].weightGrams
        store.moveSet(in: we, from: IndexSet(integer: 0), to: 3)  // first → end
        let ordered = we.orderedSets
        #expect(ordered.count == 3)
        #expect(ordered.map(\.orderIndex) == [0, 1, 2])
        #expect(ordered.last?.weightGrams == firstWeight)
    }

    @Test("deleteWorkout tombstones the workout AND every child set + exercise")
    func deleteWorkout() throws {
        let (store, ctx) = try makeStore()
        let (workout, we, sets) = seedWorkout(ctx, setCount: 2)
        store.deleteWorkout(workout)
        #expect(workout.deletedAt != nil)
        #expect(we.deletedAt != nil)
        #expect(sets.allSatisfy { $0.deletedAt != nil })
        // sync discipline held on every tombstoned row
        #expect(workout.needsPush)
        #expect(sets.allSatisfy { $0.needsPush })
    }

    @Test("routine start snapshots superset id, shared rest, and independent targets")
    func snapshotsRoutineSuperset() throws {
        let (store, ctx) = try makeStore()
        let a = exercise("Leg Extension", muscle: .quadriceps)
        let b = exercise("Sissy Squat", muscle: .quadriceps)
        ctx.insert(a); ctx.insert(b)
        let routine = Routine(name: "Quads")
        ctx.insert(routine)
        let group = UUID().uuidString
        let ra = RoutineExercise(orderIndex: 0, exercise: a, setCount: 4)
        ra.supersetGroupRaw = group; ra.restSeconds = 75; ra.routine = routine
        let rb = RoutineExercise(orderIndex: 1, exercise: b, setCount: 2)
        rb.supersetGroupRaw = group; rb.restSeconds = 75; rb.routine = routine
        ctx.insert(ra); ctx.insert(rb)
        try ctx.save()

        store.start(routine: routine)

        let rows = try #require(store.activeWorkout?.orderedExercises)
        #expect(rows.count == 2)
        #expect(rows.map(\.supersetGroupRaw) == [group, group])
        #expect(rows.map(\.restSeconds) == [75, 75])
        #expect(rows.map(\.targetSets) == [4, 2])
        #expect(store.activeWorkout?.supersetBlocks.map(\.count) == [2])
    }

    @Test("patron fields keep legacy defaults while allowing an explicit routine plan")
    func patronModelDefaults() {
        let legacyWorkout = Workout(title: "Legacy")
        let legacyRoutine = Routine(name: "Legacy plan")
        #expect(legacyWorkout.patronKeyRaw == nil)
        #expect(legacyWorkout.patron == .vego)
        #expect(legacyRoutine.patronKeyRaw == nil)
        #expect(legacyRoutine.plannedPatron == nil)

        legacyWorkout.patron = .zyn
        legacyRoutine.plannedPatron = .gosi
        #expect(legacyWorkout.patronKeyRaw == CharacterKey.zyn.rawValue)
        #expect(legacyRoutine.patronKeyRaw == CharacterKey.gosi.rawValue)
    }

    @Test("routine patron is snapshotted, switchable, persisted, and resumed")
    func workoutPatronLifecycle() throws {
        let container = try ModelContainer.settTest()
        let ctx = container.mainContext
        // A durable Gosi-domain award makes Gosi selectable before store creation.
        ctx.insert(BadgeAward(badgeKey: "explorer", earnedAt: .now))
        let routine = Routine(name: "Patron plan")
        routine.plannedPatron = .gosi
        ctx.insert(routine)
        try ctx.save()

        let progression = ProgressionStore()
        progression.recompute(context: ctx)
        let store = WorkoutSessionStore(container: container,
                                        settings: UserSettingsStore(),
                                        progression: progression)
        store.start(routine: routine)
        #expect(store.activeWorkout?.patron == .gosi)
        #expect(store.activeWorkout?.patronKeyRaw == CharacterKey.gosi.rawValue)

        // Reconstructing the store mirrors an app relaunch with the workout ongoing.
        let resumed = WorkoutSessionStore(container: container,
                                          settings: UserSettingsStore(),
                                          progression: progression)
        #expect(resumed.activeWorkout?.id == store.activeWorkout?.id)
        #expect(resumed.activeWorkout?.patron == .gosi)

        resumed.setPatron(.vego)
        #expect(resumed.activeWorkout?.patron == .vego)
        let workoutID = try #require(resumed.activeWorkout?.id)
        let fetched = try ctx.fetch(FetchDescriptor<Workout>())
            .first { $0.id == workoutID }
        #expect(fetched?.patronKeyRaw == CharacterKey.vego.rawValue)
        // Switching this live session never rewrites the routine's next-workout plan.
        #expect(routine.plannedPatron == .gosi)
    }

    @Test("routine snapshots the earned realm or falls back without changing the plan",
          arguments: [false, true])
    func routineRealmGate(earned: Bool) throws {
        let container = try ModelContainer.settTest()
        let ctx = container.mainContext
        ctx.rivalState().migratedLegacyDefaults = true
        let routine = Routine(name: "Passage")
        let realm = RealmUnlocks.domainKey(for: .orin, rarity: .bronze)
        routine.domainRaw = realm
        ctx.insert(routine)
        if earned {
            ctx.insert(BadgeAward(badgeKey: "first_watch", earnedAt: .now))
        }
        try ctx.save()

        let settings = UserSettingsStore()
        let progression = ProgressionStore()
        let store = WorkoutSessionStore(container: container, settings: settings,
                                        progression: progression)
        // Exercise the cold-start path before an asynchronous refresh runs.
        store.start(routine: routine)
        let session = try #require(store.activeWorkout)
        let fallback = RealmUnlocks.free.contains(settings.chamberBackground)
            ? settings.chamberBackground : "nebula"
        #expect(progression.unlockedRealmKeys.contains(realm) == earned)
        #expect(session.domainRaw == (earned ? realm : fallback))
        #expect(routine.domainRaw == realm)
        routine.domainRaw = nil
        #expect(session.domainRaw == (earned ? realm : fallback))
    }

    @Test("legacy routine inherits the current global patron at workout start")
    func legacyRoutinePatronFallback() throws {
        let container = try ModelContainer.settTest()
        let ctx = container.mainContext
        ctx.insert(BadgeAward(badgeKey: "explorer", earnedAt: .now))
        let state = ctx.saiyanState()
        state.characterKey = .gosi
        let routine = Routine(name: "No planned patron")
        ctx.insert(routine)
        try ctx.save()

        let progression = ProgressionStore()
        progression.recompute(context: ctx)
        let store = WorkoutSessionStore(container: container,
                                        settings: UserSettingsStore(),
                                        progression: progression)
        store.start(routine: routine)

        #expect(routine.plannedPatron == nil)
        #expect(store.activeWorkout?.patron == .gosi)
    }

    @Test("quick start can carry a prior workout patron into a repeated session")
    func repeatedWorkoutPatron() throws {
        let container = try ModelContainer.settTest()
        let ctx = container.mainContext
        ctx.insert(BadgeAward(badgeKey: "explorer", earnedAt: .now))
        try ctx.save()

        let progression = ProgressionStore()
        progression.recompute(context: ctx)
        let store = WorkoutSessionStore(container: container,
                                        settings: UserSettingsStore(),
                                        progression: progression)

        store.quickStart(title: "Repeated", patron: .gosi)

        #expect(store.activeWorkout?.title == "Repeated")
        #expect(store.activeWorkout?.patron == .gosi)
        #expect(store.activeWorkout?.patronKeyRaw == CharacterKey.gosi.rawValue)
    }

    @Test("repeat never appends into a workout that is already active")
    func repeatDoesNotReuseActiveWorkout() throws {
        let (store, _) = try makeStore()
        store.quickStart(title: "Already active")
        let activeID = try #require(store.activeWorkout?.id)

        let didStart = store.startRepeat(title: "Historical", patron: .vego)

        #expect(!didStart)
        #expect(store.activeWorkout?.id == activeID)
        #expect(store.activeWorkout?.title == "Already active")
        #expect(store.activeWorkout?.orderedExercises.isEmpty == true)
    }

    @Test("round traversal interleaves pairs and leaves unequal tails normal")
    func supersetTraversal() throws {
        let workout = Workout(title: "Rounds")
        let a = attach(exercise("A"), to: workout, at: 0, group: "pair", target: 3)
        let b = attach(exercise("B"), to: workout, at: 1, group: "pair", target: 2)
        let c = attach(exercise("C"), to: workout, at: 2, target: 2)
        let rows = [a, b, c]

        let positions = SupersetTraversal.positions(exercises: rows) { $0.targetSets }
        #expect(positions == [
            QueuePosition(exerciseIndex: 0, slotIndex: 0),
            QueuePosition(exerciseIndex: 1, slotIndex: 0),
            QueuePosition(exerciseIndex: 0, slotIndex: 1),
            QueuePosition(exerciseIndex: 1, slotIndex: 1),
            QueuePosition(exerciseIndex: 0, slotIndex: 2),
            QueuePosition(exerciseIndex: 2, slotIndex: 0),
            QueuePosition(exerciseIndex: 2, slotIndex: 1),
        ])
        let steps = SupersetTraversal.steps(exercises: rows) { $0.targetSets }
        #expect(steps == [
            .init(exerciseIndex: 0, workingOrdinal: 0),
            .init(exerciseIndex: 1, workingOrdinal: 0),
            .init(exerciseIndex: 0, workingOrdinal: 1),
            .init(exerciseIndex: 1, workingOrdinal: 1),
            .init(exerciseIndex: 0, workingOrdinal: 2),
            .init(exerciseIndex: 2, workingOrdinal: 0),
            .init(exerciseIndex: 2, workingOrdinal: 1),
        ])
    }

    @Test("direct handoff is A to B in the same round, never B to next round")
    func directHandoff() {
        let workout = Workout(title: "Rounds")
        let a = attach(exercise("A"), to: workout, at: 0, group: "pair")
        let b = attach(exercise("B"), to: workout, at: 1, group: "pair")
        let rows = [a, b]
        #expect(SupersetTraversal.isDirectHandoff(from: 0, to: 1, completedOrdinal: 0,
                                                  exercises: rows,
                                                  targetWorkingLogged: { _ in 0 }))
        #expect(!SupersetTraversal.isDirectHandoff(from: 1, to: 0, completedOrdinal: 0,
                                                   exercises: rows,
                                                   targetWorkingLogged: { _ in 1 }))
    }

    @Test("round metadata follows the displayed raw slot, excluding warm-ups")
    func displayedSlotRoundMetadata() throws {
        let workout = Workout(title: "Rounds")
        let a = attach(exercise("A"), to: workout, at: 0, group: "pair")
        let b = attach(exercise("B"), to: workout, at: 1, group: "pair")
        let warmup = SetEntry(orderIndex: 0, weightGrams: 20_000, entryUnit: .kg,
                              reps: 10, isWarmup: true)
        warmup.workoutExercise = a
        let firstWorking = SetEntry(orderIndex: 1, weightGrams: 40_000, entryUnit: .kg,
                                    reps: 8)
        firstWorking.workoutExercise = a

        #expect(SupersetTraversal.workingOrdinal(forRawSlot: 0, in: a) == nil)
        #expect(SupersetTraversal.workingOrdinal(forRawSlot: 1, in: a) == 0)
        #expect(SupersetTraversal.workingOrdinal(forRawSlot: 2, in: a) == 1)

        let displayed = try #require(
            SupersetTraversal.workingOrdinal(forRawSlot: 1, in: a))
        let info = try #require(SupersetTraversal.roundInfo(
            exerciseIndex: 0,
            exercises: [a, b],
            workingOrdinal: displayed))
        #expect(info.round == 1)
        #expect(info.count == 3)
    }

    @Test("longer B tail is not classified as pre-fatigued superset work")
    func unequalSecondTailVoiceContext() throws {
        let workout = Workout(title: "Unequal")
        let a = attach(exercise("A"), to: workout, at: 0, group: "pair", target: 2)
        let b = attach(exercise("B"), to: workout, at: 1, group: "pair", target: 4)
        let rows = [a, b]

        let pairedRound = try #require(SupersetTraversal.roundInfo(
            exerciseIndex: 1, exercises: rows, workingOrdinal: 1))
        let tailRound = try #require(SupersetTraversal.roundInfo(
            exerciseIndex: 1, exercises: rows, workingOrdinal: 2))
        #expect(pairedRound.isFatiguedSecond)
        #expect(!tailRound.isFatiguedSecond)
        #expect(tailRound.round == 3)
        #expect(tailRound.count == 4)
    }

    @Test("next pending step handles pair rest, out-of-order logs, and unequal tails")
    func nextPendingSupersetStep() throws {
        let workout = Workout(title: "Next")
        let a = attach(exercise("A"), to: workout, at: 0, group: "pair", target: 2)
        let b = attach(exercise("B"), to: workout, at: 1, group: "pair", target: 4)
        let c = attach(exercise("C"), to: workout, at: 2, target: 1)
        let rows = [a, b, c]
        var logged = [a.id: 1, b.id: 1, c.id: 0]
        let count: (WorkoutExercise) -> Int = { $0.targetSets }
        let working: (WorkoutExercise) -> Int = { logged[$0.id] ?? 0 }

        let afterB1 = try #require(SupersetTraversal.nextPendingStep(
            afterExerciseIndex: 1, completedOrdinal: 0, exercises: rows,
            targetCount: count, workingLogged: working))
        #expect(afterB1 == .init(exerciseIndex: 0, workingOrdinal: 1))

        // B1 was logged first, then A1 completed the round: skip the already-filled
        // B1 step and point system rest UI at A2.
        logged = [a.id: 1, b.id: 1, c.id: 0]
        let afterA1 = try #require(SupersetTraversal.nextPendingStep(
            afterExerciseIndex: 0, completedOrdinal: 0, exercises: rows,
            targetCount: count, workingLogged: working))
        #expect(afterA1 == .init(exerciseIndex: 0, workingOrdinal: 1))

        logged = [a.id: 2, b.id: 2, c.id: 0]
        let unequalTail = try #require(SupersetTraversal.nextPendingStep(
            afterExerciseIndex: 1, completedOrdinal: 1, exercises: rows,
            targetCount: count, workingLogged: working))
        #expect(unequalTail == .init(exerciseIndex: 1, workingOrdinal: 2))
    }

    @Test("exercise block reorder keeps pair adjacent and in original A/B order")
    func moveSupersetBlock() throws {
        let (store, ctx) = try makeStore()
        let workout = Workout(title: "Move")
        ctx.insert(workout)
        let group = UUID().uuidString
        let a = attach(exercise("A"), to: workout, at: 0, group: group)
        let b = attach(exercise("B"), to: workout, at: 1, group: group)
        let c = attach(exercise("C"), to: workout, at: 2)
        [a, b, c].forEach(ctx.insert)
        try ctx.save()

        store.moveExerciseBlocks(in: workout, from: IndexSet(integer: 0), to: 2)

        #expect(workout.orderedExercises.map(\.exerciseNameSnapshot) == ["C", "A", "B"])
        #expect(workout.supersetBlocks.map(\.count) == [1, 2])
    }

    @Test("deleting one member makes the surviving group id behave as an ordinary exercise")
    func deletionGracefullyUnlinks() throws {
        let (store, ctx) = try makeStore()
        let workout = Workout(title: "Delete")
        ctx.insert(workout)
        let group = UUID().uuidString
        let a = attach(exercise("A"), to: workout, at: 0, group: group)
        let b = attach(exercise("B"), to: workout, at: 1, group: group)
        ctx.insert(a); ctx.insert(b)
        try ctx.save()
        #expect(store.isEffectivelySupersetted(a))

        store.removeExercise(a)

        #expect(b.supersetGroupRaw == group)
        #expect(!store.isEffectivelySupersetted(b))
        #expect(workout.supersetBlocks.map(\.count) == [1])
    }

    @Test("paired versus unpaired reference becomes calibration baseline")
    func readbackContextMismatch() throws {
        let (store, ctx) = try makeStore()
        let bench = exercise("Bench")
        let fly = exercise("Fly")
        ctx.insert(bench); ctx.insert(fly)

        let prior = Workout(title: "Prior", startedAt: .now.addingTimeInterval(-86_400))
        prior.endedAt = prior.startedAt.addingTimeInterval(3_600)
        ctx.insert(prior)
        let priorBench = attach(bench, to: prior, at: 0)
        ctx.insert(priorBench)
        logReference(ctx, on: priorBench)

        let routine = Routine(name: "Current")
        ctx.insert(routine)
        let group = UUID().uuidString
        let currentBench = RoutineExercise(orderIndex: 0, exercise: bench)
        currentBench.supersetGroupRaw = group; currentBench.routine = routine
        let currentFly = RoutineExercise(orderIndex: 1, exercise: fly)
        currentFly.supersetGroupRaw = group; currentFly.routine = routine
        ctx.insert(currentBench); ctx.insert(currentFly)
        try ctx.save()
        store.start(routine: routine)
        let liveBench = try #require(store.activeWorkout?.orderedExercises.first)

        let readback = store.readback(for: liveBench, slot: 0,
                                      weightGrams: 70_000, reps: 8)
        #expect(readback.isBaseline)
        #expect(readback.baselineReason == .supersetContextChanged)
        #expect(readback.weightDeltaGrams == nil)
        #expect(store.comparisonSets(for: liveBench).isEmpty)
        #expect(ScannerMessages.line(for: .baseline, phase: .maintaining,
                                     loggedSetCount: 1,
                                     baselineReason: readback.baselineReason)
                == "CALIBRATION — new pairing.")

        let payload = store.loggedReadback(for: liveBench, slot: 0,
                                           weightGrams: 70_000, reps: 8,
                                           isWarmup: false, patron: .vego,
                                           isSupersetSecond: false)
        #expect(payload.outcome == .baseline)
        #expect(payload.message == "CALIBRATION — new pairing.")
        let sequence = store.readbackSequence
        store.stageReadback(payload)
        store.stageReadback(payload)
        #expect(store.lastReadback == payload)
        #expect(store.readbackSequence == sequence + 2)
    }

    @Test("unpaired versus paired reference also becomes calibration baseline")
    func readbackReverseContextMismatch() throws {
        let (store, ctx) = try makeStore()
        let bench = exercise("Bench")
        let fly = exercise("Fly")
        ctx.insert(bench); ctx.insert(fly)

        let prior = Workout(title: "Prior", startedAt: .now.addingTimeInterval(-86_400))
        prior.endedAt = prior.startedAt.addingTimeInterval(3_600)
        ctx.insert(prior)
        let priorGroup = UUID().uuidString
        let priorBench = attach(bench, to: prior, at: 0, group: priorGroup)
        let priorFly = attach(fly, to: prior, at: 1, group: priorGroup)
        ctx.insert(priorBench); ctx.insert(priorFly)
        logReference(ctx, on: priorBench)

        let routine = Routine(name: "Current")
        ctx.insert(routine)
        let currentBench = RoutineExercise(orderIndex: 0, exercise: bench)
        currentBench.routine = routine
        ctx.insert(currentBench)
        try ctx.save()
        store.start(routine: routine)
        let liveBench = try #require(store.activeWorkout?.orderedExercises.first)

        let readback = store.readback(for: liveBench, slot: 0,
                                      weightGrams: 70_000, reps: 8)
        #expect(readback.isBaseline)
        #expect(readback.baselineReason == .supersetContextChanged)
        #expect(readback.weightDeltaGrams == nil)
        #expect(store.comparisonSets(for: liveBench).isEmpty)
    }

    @Test("matching paired context restores slot comparison even with a new group UUID")
    func readbackContextMatch() throws {
        let (store, ctx) = try makeStore()
        let bench = exercise("Bench")
        let fly = exercise("Fly")
        ctx.insert(bench); ctx.insert(fly)

        let prior = Workout(title: "Prior", startedAt: .now.addingTimeInterval(-86_400))
        prior.endedAt = prior.startedAt.addingTimeInterval(3_600)
        ctx.insert(prior)
        let priorGroup = UUID().uuidString
        let priorBench = attach(bench, to: prior, at: 0, group: priorGroup)
        let priorFly = attach(fly, to: prior, at: 1, group: priorGroup)
        ctx.insert(priorBench); ctx.insert(priorFly)
        logReference(ctx, on: priorBench, grams: 60_000, reps: 10)

        let routine = Routine(name: "Current")
        ctx.insert(routine)
        let currentGroup = UUID().uuidString
        let currentBench = RoutineExercise(orderIndex: 0, exercise: bench)
        currentBench.supersetGroupRaw = currentGroup; currentBench.routine = routine
        let currentFly = RoutineExercise(orderIndex: 1, exercise: fly)
        currentFly.supersetGroupRaw = currentGroup; currentFly.routine = routine
        ctx.insert(currentBench); ctx.insert(currentFly)
        try ctx.save()
        store.start(routine: routine)
        let liveBench = try #require(store.activeWorkout?.orderedExercises.first)

        let readback = store.readback(for: liveBench, slot: 0,
                                      weightGrams: 65_000, reps: 10)
        #expect(!readback.isBaseline)
        #expect(readback.baselineReason == nil)
        #expect(readback.weightDeltaGrams == 5_000)
        #expect(store.comparisonSets(for: liveBench).count == 1)
    }

    @Test("movement B decline uses exhaustion protocol voice")
    func movementBDeclineVoice() {
        let line = ScannerMessages.line(for: .dropped, phase: .maintaining,
                                        loggedSetCount: 0, isSupersetSecond: true)
        #expect(line == "The tank was already empty. Logged.")
        #expect(!line.contains("OUTPUT DOWN"))
    }

    @Test("training-group settings enforce count and movement-family floors")
    func trainingGroupFloor() {
        let balanced: Set<Muscle> = [.chest, .back, .shoulders, .biceps, .quadriceps, .core]
        let tooFew: Set<Muscle> = [.chest, .back, .shoulders, .biceps, .quadriceps]
        let noPush: Set<Muscle> = [.back, .biceps, .quadriceps, .hamstrings, .glutes, .core]
        let noPull: Set<Muscle> = [.chest, .shoulders, .triceps, .quadriceps, .calves, .core]
        let noLower: Set<Muscle> = [.chest, .shoulders, .triceps, .back, .biceps, .core]

        #expect(UserSettingsStore.trackingValidationMessage(for: balanced) == nil)
        #expect(UserSettingsStore.trackingValidationMessage(for: tooFew)
                == "Keep at least six muscle groups.")
        #expect(UserSettingsStore.trackingValidationMessage(for: noPush)
                == "Keep at least one push group.")
        #expect(UserSettingsStore.trackingValidationMessage(for: noPull)
                == "Keep at least one pull group.")
        #expect(UserSettingsStore.trackingValidationMessage(for: noLower)
                == "Keep at least one lower-body group.")
    }

    @Test("Goal Getter joins the finish ceremony only after a three-day hold",
          arguments: [0, 3])
    func goalGetterIsInSameCeremony(daysHeld: Int) throws {
        let (store, ctx) = try makeStore()
        let calendar = Calendar.current
        let opened = try #require(calendar.date(byAdding: .day, value: -daysHeld,
                                                 to: calendar.startOfDay(for: .now)))
        let goal = Goal(kind: .frequency, targetValue: 1,
                        startDate: opened, now: opened)
        ctx.insert(goal)
        try ctx.save()

        store.quickStart(title: "Goal badge test")
        store.finishWorkout()

        let awards = try ctx.fetch(FetchDescriptor<BadgeAward>())
            .filter { $0.deletedAt == nil }
        let summary = try #require(store.completedSummary)
        #expect(goal.completedAt != nil)
        #expect(awards.contains { $0.badgeKey == "goal_getter" } == (daysHeld >= 3))
        #expect(summary.newBadgeKeys.contains("goal_getter") == (daysHeld >= 3))
    }
}
