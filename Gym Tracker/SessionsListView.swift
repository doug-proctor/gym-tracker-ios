import SwiftData
import SwiftUI

struct EditorRoute: Hashable {
    let id: UUID
    let isNew: Bool
    /// Day key ("yyyy-MM-dd") to start a new session on. Nil means today.
    var day: String? = nil
}

struct SessionsListView: View {
    @Query(sort: \Session.createdAt, order: .reverse) private var sessions: [Session]

    @State private var path: [EditorRoute] = []

    private struct Group: Identifiable {
        let day: String
        let sessions: [Session]
        var id: String { day }
    }

    /// Sessions grouped by day, latest day first. Within a day, newest first.
    private var groups: [Group] {
        let byDay = Dictionary(grouping: sessions, by: \.day)
        return byDay.keys.sorted(by: >).map { Group(day: $0, sessions: byDay[$0]!) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                ScreenHeader(title: "Sessions") { addButton }

                ActivityGridView()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 22)

                if sessions.isEmpty {
                    emptyState
                } else {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(groups) { g in
                            VStack(alignment: .leading, spacing: 10) {
                                Button {
                                    path.append(EditorRoute(id: UUID(), isNew: true, day: g.day))
                                } label: {
                                    Text(Day.groupLabel(g.day))
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(Theme.fg3)
                                        .padding(.leading, 8)
                                }
                                .buttonStyle(.plain)
                                .accessibilityHint("Adds an exercise on this date")
                                VStack(spacing: 0) {
                                    ForEach(Array(g.sessions.enumerated()), id: \.element.id) { i, s in
                                        if i > 0 { Divider().overlay(Theme.border1).padding(.leading, 18) }
                                        row(s)
                                    }
                                }
                                .card()
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
            .scrollIndicators(.hidden)
            .background(Theme.bg0)
            .navigationTitle("Sessions")
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: EditorRoute.self) { route in
                SessionEditorView(route: route)
            }
        }
    }

    private func row(_ s: Session) -> some View {
        Button {
            path.append(EditorRoute(id: s.id, isNew: false))
        } label: {
            HStack(spacing: 12) {
                Text(displayName(s))
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.fg1)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                let labels = Logic.setLabels(s.orderedSets)
                if !labels.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                            VStack(spacing: 0) {
                                Text(label.kg)
                                    .font(.system(size: 15, weight: .medium).monospacedDigit())
                                    .foregroundStyle(Theme.fg2)
                                // A blank line when there are no reps keeps every pill the same height.
                                Text(label.reps.isEmpty ? " " : label.reps)
                                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                                    .foregroundStyle(Theme.fg3)
                            }
                            .lineLimit(1)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Theme.bg3, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                    .fixedSize()
                    .layoutPriority(1)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func displayName(_ s: Session) -> String {
        let n = s.exerciseType?.name.trimmed ?? ""
        return n.isEmpty ? "Untitled exercise" : n
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Text("begin")
                .font(.system(size: 44, weight: .light, design: .serif))
                .italic()
                .foregroundStyle(Theme.accent)
            Text("No sessions yet. Start your first one whenever you’re ready.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.fg3)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .padding(.top, 120)
        .frame(maxWidth: .infinity)
    }

    private var addButton: some View {
        Button {
            path.append(EditorRoute(id: UUID(), isNew: true))
        } label: {
            Label("Add", systemImage: "plus")
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .foregroundStyle(Theme.onAccent)
                .background(Theme.accent, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
