import SwiftData
import SwiftUI

/// Sheet to pick an exercise type, or create one by typing a new name.
struct ExerciseTypePickerView: View {
    let currentID: UUID?
    let onSelect: (UUID) -> Void

    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ExerciseType.name) private var types: [ExerciseType]
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var trimmed: String { query.trimmed }
    private var filtered: [ExerciseType] {
        let q = trimmed.lowercased()
        let list = q.isEmpty ? types : types.filter { $0.name.lowercased().contains(q) }
        return list.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }
    private var canCreate: Bool {
        !trimmed.isEmpty && !types.contains { $0.nameKey == Logic.nameKey(trimmed) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Search or add an exercise…", text: $query)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($searchFocused)
                        .submitLabel(.done)
                        .onSubmit { if canCreate { create() } }
                        .listRowBackground(Theme.bg3)
                }

                Section {
                    if canCreate {
                        Button(action: create) {
                            Label("Create “\(trimmed)”", systemImage: "plus")
                                .foregroundStyle(Theme.accent)
                        }
                        .listRowBackground(Theme.bg2)
                    }
                    ForEach(filtered) { t in
                        Button {
                            onSelect(t.id)
                        } label: {
                            HStack {
                                Text(t.name).foregroundStyle(Theme.fg1)
                                Spacer()
                                if t.id == currentID {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                                }
                            }
                        }
                        .listRowBackground(t.id == currentID ? Theme.accentSoft : Theme.bg2)
                    }
                    if filtered.isEmpty && !canCreate {
                        Text("No exercises yet. Type a name above to add one.")
                            .foregroundStyle(Theme.fg3)
                            .listRowBackground(Theme.bg2)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg0)
            .navigationTitle("Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { searchFocused = true }
        }
        .presentationDetents([.large])
    }

    private func create() {
        if let id = Store.createType(trimmed, in: ctx) { onSelect(id) }
    }
}
