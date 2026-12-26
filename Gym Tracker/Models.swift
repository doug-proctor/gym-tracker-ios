import Foundation
import SwiftData

// SwiftData models. These sync to the user's private iCloud database through
// CloudKit. CloudKit has rules for synced models:
//   - every attribute needs a default value (or must be optional),
//   - every relationship must be optional,
//   - unique constraints are not allowed.
// Exercise type names are kept unique in code instead (see Store.dedupeTypes).

@Model
final class ExerciseType {
    var id: UUID = UUID()
    var name: String = ""
    /// name.trim().lowercased(). Used for case-insensitive uniqueness.
    var nameKey: String = ""
    var createdAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \Session.exerciseType)
    var sessions: [Session]? = []

    init(id: UUID = UUID(), name: String, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.nameKey = Logic.nameKey(name)
        self.createdAt = createdAt
    }
}

@Model
final class Session {
    var id: UUID = UUID()
    /// Calendar day as "yyyy-MM-dd".
    var day: String = ""
    var createdAt: Date = Date()
    var exerciseType: ExerciseType?

    @Relationship(deleteRule: .cascade, inverse: \ExerciseSet.session)
    var sets: [ExerciseSet]? = []

    init(id: UUID = UUID(), day: String, createdAt: Date = Date()) {
        self.id = id
        self.day = day
        self.createdAt = createdAt
    }

    /// Sets in display order. SwiftData relationships have no order, so each
    /// set stores its own `order` number.
    var orderedSets: [ExerciseSet] {
        (sets ?? []).sorted { $0.order < $1.order }
    }
}

@Model
final class ExerciseSet {
    var id: UUID = UUID()
    var kg: String = ""
    var reps: String = ""
    var warmup: Bool = false
    var order: Int = 0
    var session: Session?

    init(id: UUID = UUID(), kg: String, reps: String, warmup: Bool, order: Int) {
        self.id = id
        self.kg = kg
        self.reps = reps
        self.warmup = warmup
        self.order = order
    }
}

// MARK: - Plain values used by the editor

/// One set row as a plain value. The editor works on these, then writes them
/// to the models with Store.apply.
struct SetValue: Identifiable, Equatable, Hashable {
    var id = UUID()
    var kg = ""
    var reps = ""
    var warmup = false
}

struct SessionValue: Equatable {
    var id: UUID
    var day: String
    var typeID: UUID?
    var sets: [SetValue]
    var createdAt: Date

    static func blank(id: UUID) -> SessionValue {
        SessionValue(id: id, day: Day.today(), typeID: nil, sets: [SetValue()], createdAt: Date())
    }

    init(id: UUID, day: String, typeID: UUID?, sets: [SetValue], createdAt: Date) {
        self.id = id
        self.day = day
        self.typeID = typeID
        self.sets = sets
        self.createdAt = createdAt
    }

    init(_ s: Session) {
        id = s.id
        day = s.day
        typeID = s.exerciseType?.id
        sets = s.orderedSets.map { SetValue(id: $0.id, kg: $0.kg, reps: $0.reps, warmup: $0.warmup) }
        createdAt = s.createdAt
    }

    /// A new exercise is only saved once at least one row has both a weight and reps.
    var hasCompleteRow: Bool {
        sets.contains { !$0.kg.trimmed.isEmpty && !$0.reps.trimmed.isEmpty }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
