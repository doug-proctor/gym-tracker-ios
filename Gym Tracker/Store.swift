import Foundation
import SwiftData

/// All writes to the database go through here.
enum Store {

    // MARK: Lookup

    static func session(id: UUID, in ctx: ModelContext) -> Session? {
        var d = FetchDescriptor<Session>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return try? ctx.fetch(d).first
    }

    static func type(id: UUID, in ctx: ModelContext) -> ExerciseType? {
        var d = FetchDescriptor<ExerciseType>(predicate: #Predicate { $0.id == id })
        d.fetchLimit = 1
        return try? ctx.fetch(d).first
    }

    static func allTypes(in ctx: ModelContext) -> [ExerciseType] {
        (try? ctx.fetch(FetchDescriptor<ExerciseType>())) ?? []
    }

    // MARK: Sessions

    /// Insert or update the session described by `v`.
    static func apply(_ v: SessionValue, in ctx: ModelContext) {
        let s: Session
        if let existing = session(id: v.id, in: ctx) {
            s = existing
        } else {
            s = Session(id: v.id, day: v.day, createdAt: v.createdAt)
            ctx.insert(s)
        }
        if s.day != v.day { s.day = v.day }
        if s.exerciseType?.id != v.typeID {
            s.exerciseType = v.typeID.flatMap { type(id: $0, in: ctx) }
        }

        var existing = Dictionary((s.sets ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for (i, sv) in v.sets.enumerated() {
            if let e = existing.removeValue(forKey: sv.id) {
                if e.kg != sv.kg { e.kg = sv.kg }
                if e.reps != sv.reps { e.reps = sv.reps }
                if e.warmup != sv.warmup { e.warmup = sv.warmup }
                if e.order != i { e.order = i }
            } else {
                let n = ExerciseSet(id: sv.id, kg: sv.kg, reps: sv.reps, warmup: sv.warmup, order: i)
                ctx.insert(n)
                n.session = s
            }
        }
        for leftover in existing.values { ctx.delete(leftover) }
    }

    static func deleteSession(id: UUID, in ctx: ModelContext) {
        if let s = session(id: id, in: ctx) { ctx.delete(s) }
        try? ctx.save()
    }

    // MARK: Exercise types

    /// Find a type by name (case-insensitive), or create it. Returns its id.
    @discardableResult
    static func createType(_ name: String, in ctx: ModelContext) -> UUID? {
        let trimmed = name.trimmed
        let key = Logic.nameKey(trimmed)
        guard !key.isEmpty else { return nil }
        if let found = allTypes(in: ctx).first(where: { $0.nameKey == key }) { return found.id }
        let t = ExerciseType(name: trimmed)
        ctx.insert(t)
        try? ctx.save()
        return t.id
    }

    /// Rename a type. Returns false if the name is empty or used by another type.
    @discardableResult
    static func renameType(_ t: ExerciseType, to name: String, in ctx: ModelContext) -> Bool {
        let trimmed = name.trimmed
        let key = Logic.nameKey(trimmed)
        guard !key.isEmpty else { return false }
        if allTypes(in: ctx).contains(where: { $0.id != t.id && $0.nameKey == key }) { return false }
        t.name = trimmed
        t.nameKey = key
        try? ctx.save()
        return true
    }

    /// Delete a type only when no session uses it.
    static func deleteType(_ t: ExerciseType, in ctx: ModelContext) {
        guard (t.sessions ?? []).isEmpty else { return }
        ctx.delete(t)
        try? ctx.save()
    }

    /// Two devices can each create a type with the same name before they sync.
    /// After sync this merges them: every device keeps the same one (oldest
    /// createdAt, then lowest id), moves its sessions over, and deletes the rest.
    static func dedupeTypes(in ctx: ModelContext) {
        let groups = Dictionary(grouping: allTypes(in: ctx), by: { $0.nameKey.isEmpty ? Logic.nameKey($0.name) : $0.nameKey })
        var changed = false
        for (_, types) in groups where types.count > 1 {
            let sorted = types.sorted {
                $0.createdAt != $1.createdAt ? $0.createdAt < $1.createdAt : $0.id.uuidString < $1.id.uuidString
            }
            let keep = sorted[0]
            for dupe in sorted.dropFirst() {
                for s in dupe.sessions ?? [] { s.exerciseType = keep }
                ctx.delete(dupe)
            }
            changed = true
        }
        if changed { try? ctx.save() }
    }
}
