# Gym Tracker (iPhone)

Native SwiftUI gym tracker app.

- Storage: SwiftData.
- Backup: SwiftData syncs to the user's private iCloud database through CloudKit.
  Data is saved on the iPhone first. It uploads when an iCloud account is signed in.
- Minimum iOS: 27.0. iPhone only. Portrait only.

## Files

| File | What it does |
| --- | --- |
| `Models.swift` | `ExerciseType`, `Session`, `ExerciseSet` models. Plain `SessionValue` / `SetValue` used by the editor. |
| `Store.swift` | All database writes. |
| `Logic.swift` | Day keys (`yyyy-MM-dd`), kg labels, trend data (estimated one rep max of the heaviest set per day, Epley formula, or volume per day). |
| `SyncMonitor.swift` | iCloud account state and last sync time. Merges duplicate exercise types after a sync. |
| `SessionsListView.swift` | Sessions tab. |
| `ActivityGridView.swift` | Grid at the top of the Sessions tab. One square per day. Grey if no session. Otherwise light grey (lowest volume) to white (highest volume). Scrolls sideways. |
| `SessionEditorView.swift` | Edit one session and its sets. |
| `ExerciseTypePickerView.swift` | Pick or create an exercise type. |
| `TrendsView.swift` | Trends tab (Swift Charts). An exercise dropdown and a "1 rep max" / "Volume" dropdown. |
| `SettingsView.swift` | Exercise types, iCloud status. |
| `../GymTracker.entitlements` | iCloud (CloudKit) and push entitlements. |
| `../Info.plist` | `UIBackgroundModes = remote-notification`, so iCloud changes from other devices arrive in the background. |

## iCloud setup (one time, in Xcode)

1. Open `Gym Tracker.xcodeproj`. Select the **Gym Tracker** target, **Signing & Capabilities**.
2. Set **Team** to your Apple developer team.
3. Change **Bundle Identifier** from the `devplaceholder…` value to your own, for example `com.yourname.gymtracker`.
4. In the **iCloud** capability, tick **CloudKit** and make sure the container `iCloud.<your bundle id>` is ticked.
   Press **+** to create it if it is not listed.
5. Run on an iPhone that is signed in to iCloud.

Before releasing to the App Store, open the CloudKit Console
(https://icloud.developer.apple.com), select the container, and **Deploy Schema Changes** to Production.
Without this step, sync works in development builds only.

## CloudKit rules the models follow

- Every attribute has a default value.
- Every relationship is optional.
- No unique constraints. Exercise type names are kept unique in code. If two devices create the
  same name before syncing, `Store.dedupeTypes` merges them after the next sync.

## Backup

There is no export or import. All data is backed up by iCloud sync.
