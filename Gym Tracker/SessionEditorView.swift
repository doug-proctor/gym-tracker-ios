import SwiftData
import SwiftUI

/// Edits one session. Changes are written to the database as they happen.
/// A new session is only written once a set row has both a weight and reps.
/// If a new session is closed without such a row, it is removed.
struct SessionEditorView: View {
    let route: EditorRoute

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ExerciseType.name) private var types: [ExerciseType]

    @State private var value: SessionValue
    @State private var loaded = false
    @State private var deleted = false
    @State private var showPicker = false
    @State private var confirmDelete = false
    @FocusState private var focus: Field?

    enum Field: Hashable { case kg(UUID), reps(UUID) }

    init(route: EditorRoute) {
        self.route = route
        var initial = SessionValue.blank(id: route.id)
        if let day = route.day { initial.day = day }
        _value = State(initialValue: initial)
    }

    private var currentType: ExerciseType? {
        guard let id = value.typeID else { return nil }
        return types.first { $0.id == id }
    }

    var body: some View {
        ScrollView {
            ScreenHeader(title: route.isNew ? "Add exercise" : "Edit exercise")
                .padding(.top, -18)

            VStack(spacing: 14) {
                typeButton
                dateField
                ForEach($value.sets) { $set in
                    SetRowView(
                        set: $set,
                        focus: $focus,
                        onDuplicate: { duplicate(set.id) },
                        onDelete: { value.sets.removeAll { $0.id == set.id } }
                    )
                }
                addSetButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg0)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Delete", role: .destructive) { confirmDelete = true }
                    .tint(Theme.danger)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { dismiss() }
                    .fontWeight(.semibold)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
        .confirmationDialog(
            "Delete this exercise and all its sets? This cannot be undone.",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete exercise", role: .destructive) {
                deleted = true
                Store.deleteSession(id: value.id, in: ctx)
                dismiss()
            }
        }
        .sheet(isPresented: $showPicker) {
            ExerciseTypePickerView(currentID: value.typeID) { id in
                value.typeID = id
                showPicker = false
            }
        }
        .onAppear(perform: load)
        .onChange(of: value) { _, _ in persist() }
        .onDisappear(perform: close)
    }

    // MARK: Pieces

    private var typeButton: some View {
        Button { showPicker = true } label: {
            HStack {
                Text(currentType?.name ?? "Choose exercise")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(currentType == nil ? Theme.fg3 : Theme.fg1)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .card()
        }
        .buttonStyle(.plain)
    }

    private var dateField: some View {
        HStack {
            Image(systemName: "calendar")
                .foregroundStyle(Theme.fg3)
            DatePicker(
                "Date",
                selection: Binding(
                    get: { Day.date(value.day) },
                    set: { value.day = Day.key($0) }
                ),
                displayedComponents: .date
            )
            .labelsHidden()
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .card()
    }

    private var addSetButton: some View {
        Button {
            value.sets.append(SetValue())
        } label: {
            Label("Add set", systemImage: "plus")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.borderAccent, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func duplicate(_ id: UUID) {
        guard let i = value.sets.firstIndex(where: { $0.id == id }) else { return }
        var copy = value.sets[i]
        copy.id = UUID()
        value.sets.insert(copy, at: i + 1)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let s = Store.session(id: route.id, in: ctx) {
            value = SessionValue(s)
        }
    }

    private func persist() {
        guard loaded, !deleted else { return }
        if route.isNew && !value.hasCompleteRow { return }
        Store.apply(value, in: ctx)
    }

    private func close() {
        guard !deleted else { return }
        if route.isNew && !value.hasCompleteRow {
            // Never keep an empty exercise. Remove any earlier saved version.
            if let s = Store.session(id: value.id, in: ctx) { ctx.delete(s) }
        } else {
            Store.apply(value, in: ctx)
        }
        try? ctx.save()
    }
}

struct SetRowView: View {
    @Binding var set: SetValue
    var focus: FocusState<SessionEditorView.Field?>.Binding
    let onDuplicate: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            valueBox("KG", text: $set.kg, keyboard: .decimalPad, field: .kg(set.id))
            valueBox("Reps", text: $set.reps, keyboard: .numberPad, field: .reps(set.id))

            Button(action: onDuplicate) {
                Image(systemName: "plus.square.on.square")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.fg3)
                    .frame(width: 40, height: 34)
                    .overlay(Capsule().stroke(Theme.border2))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Duplicate set")

            Menu {
                Toggle(isOn: $set.warmup) { Label("Warm-up", systemImage: "flame") }
                Button(role: .destructive, action: onDelete) { Label("Delete set", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis")
                    .rotationEffect(.degrees(90))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.fg3)
                    .frame(width: 30, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Set options")
        }
        .padding(10)
        .card()
    }

    private func valueBox(_ label: String, text: Binding<String>, keyboard: UIKeyboardType, field: SessionEditorView.Field) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(label.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Theme.fg3)
                if set.warmup && field == .kg(set.id) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.accent)
                        .accessibilityLabel("Warm-up set")
                }
            }
            TextField("0", text: text)
                .keyboardType(keyboard)
                .font(.system(size: 20, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.fg1)
                .focused(focus, equals: field)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.bg3, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
