import SwiftData
import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Sessions", systemImage: "list.bullet") {
                SessionsListView()
            }
            Tab("Trends", systemImage: "chart.xyaxis.line") {
                TrendsView()
            }
            Tab("Settings", systemImage: "slider.horizontal.3") {
                SettingsView()
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(SyncMonitor())
        .modelContainer(for: [ExerciseType.self, Session.self, ExerciseSet.self], inMemory: true)
        .preferredColorScheme(.dark)
}
