import SwiftData
import SwiftUI

@main struct MyApp: App {
    let container: ModelContainer
    @State private var sync = SyncMonitor()

    init() {
        let schema = Schema([ExerciseType.self, Session.self, ExerciseSet.self])
        // `.automatic` uses the iCloud container named in the app's
        // entitlements. Data is stored on the device first and synced to the
        // user's private iCloud database when an iCloud account is signed in.
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        do {
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Could not open the database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(sync)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task { sync.start(container) }
        }
        .modelContainer(container)
    }
}
