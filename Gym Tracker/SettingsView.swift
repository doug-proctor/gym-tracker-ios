import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(SyncMonitor.self) private var sync
    @Query(sort: \ExerciseType.name) private var types: [ExerciseType]

    @State private var newName = ""

    private var sortedTypes: [ExerciseType] {
        types.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    private var canAdd: Bool {
        let key = Logic.nameKey(newName)
        return !key.isEmpty && !types.contains { $0.nameKey == key }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                ScreenHeader(title: "Settings")

                VStack(alignment: .leading, spacing: 12) {
                    sectionLabel("Exercise types")

                    HStack(spacing: 10) {
                        TextField("New exercise type", text: $newName)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit(add)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .card()
                        Button(action: add) {
                            Label("Add", systemImage: "plus")
                                .font(.system(size: 15, weight: .semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .foregroundStyle(canAdd ? Theme.onAccent : Theme.fgDisabled)
                                .background(canAdd ? Theme.accent : Theme.bg3, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(!canAdd)
                    }

                    if sortedTypes.isEmpty {
                        Text("No exercise types yet. Add one above.")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.fg3)
                            .padding(.vertical, 12)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(sortedTypes.enumerated()), id: \.element.id) { i, t in
                                if i > 0 { Divider().overlay(Theme.border1).padding(.leading, 16) }
                                TypeRow(type: t)
                            }
                        }
                        .card()

                        Text("An exercise type can only be deleted once it has no sessions.")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.fg3)
                            .padding(.horizontal, 4)
                    }

                    sectionLabel("iCloud backup")
                        .padding(.top, 20)
                    syncCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg0)
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .medium))
            .tracking(2)
            .foregroundStyle(Theme.fg3)
            .padding(.horizontal, 4)
    }

    private var syncCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: syncIcon)
                    .foregroundStyle(sync.account == .available && sync.lastError == nil ? Theme.accent : Theme.danger)
                Text(syncTitle)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.fg1)
                Spacer()
                if sync.isSyncing { ProgressView().controlSize(.small) }
            }
            Text(syncDetail)
                .font(.system(size: 13))
                .foregroundStyle(Theme.fg3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var syncIcon: String {
        switch sync.account {
        case .available: sync.lastError == nil ? "checkmark.icloud" : "exclamationmark.icloud"
        case .unavailable: "icloud.slash"
        case .unknown: "icloud"
        }
    }

    private var syncTitle: String {
        switch sync.account {
        case .available: sync.lastError == nil ? "Backing up to iCloud" : "iCloud sync problem"
        case .unavailable: "iCloud is off"
        case .unknown: "Checking iCloud…"
        }
    }

    private var syncDetail: String {
        if sync.account == .unavailable {
            return "Sign in to iCloud in the Settings app to back up your data. Your data is saved on this iPhone until then."
        }
        if let e = sync.lastError { return e }
        if let d = sync.lastSync {
            return "Last synced \(d.formatted(date: .abbreviated, time: .shortened)). Changes are uploaded automatically."
        }
        return "Changes are uploaded automatically."
    }

    private func add() {
        guard canAdd else { return }
        Store.createType(newName, in: ctx)
        newName = ""
    }
}

private struct TypeRow: View {
    let type: ExerciseType

    @Environment(\.modelContext) private var ctx
    @State private var name = ""
    @State private var clash = false
    @FocusState private var focused: Bool

    private var count: Int { type.sessions?.count ?? 0 }

    var body: some View {
        HStack(spacing: 10) {
            TextField("Exercise type name", text: $name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused)
                .foregroundStyle(Theme.fg1)
                .onSubmit(commit)
                .onChange(of: focused) { _, isFocused in
                    if isFocused { clash = false } else { commit() }
                }
                .onChange(of: name) { _, _ in if clash { clash = false } }

            Text(clash ? "Name already used" : "\(count) \(count == 1 ? "session" : "sessions")")
                .font(.system(size: 13))
                .foregroundStyle(clash ? Theme.danger : Theme.fg3)
                .lineLimit(1)
                .fixedSize()

            Button {
                Store.deleteType(type, in: ctx)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(count == 0 ? Theme.danger : Theme.fgDisabled)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .disabled(count > 0)
            .accessibilityLabel(count == 0 ? "Delete exercise type" : "Cannot delete, has sessions")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onAppear { name = type.name }
        .onChange(of: type.name) { _, newValue in if !focused { name = newValue } }
    }

    private func commit() {
        let trimmed = name.trimmed
        if trimmed.isEmpty || trimmed == type.name {
            name = type.name
            return
        }
        if !Store.renameType(type, to: trimmed, in: ctx) {
            name = type.name
            clash = true
        }
    }
}
