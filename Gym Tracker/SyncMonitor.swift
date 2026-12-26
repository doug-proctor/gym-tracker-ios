import CoreData
import Foundation
import Observation
import SwiftData

/// Watches iCloud sync. SwiftData syncs through NSPersistentCloudKitContainer,
/// which posts an event notification for every setup, import and export.
@Observable
final class SyncMonitor {
    enum Account { case unknown, available, unavailable }

    var account: Account = .unknown
    var lastSync: Date?
    var lastError: String?
    var isSyncing = false

    private var started = false

    func start(_ container: ModelContainer) {
        guard !started else { return }
        started = true
        refreshAccount()

        Store.dedupeTypes(in: container.mainContext)

        Task { @MainActor [weak self] in
            for await note in NotificationCenter.default.notifications(named: NSPersistentCloudKitContainer.eventChangedNotification) {
                guard let self else { return }
                guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { continue }
                if event.endDate == nil {
                    self.isSyncing = true
                } else {
                    self.isSyncing = false
                    if event.succeeded {
                        if event.type != .setup { self.lastSync = event.endDate }
                        self.lastError = nil
                    } else {
                        self.lastError = event.error?.localizedDescription
                    }
                    if event.type == .import {
                        Store.dedupeTypes(in: container.mainContext)
                    }
                }
            }
        }

        Task { @MainActor [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .NSUbiquityIdentityDidChange) {
                self?.refreshAccount()
            }
        }
    }

    func refreshAccount() {
        account = FileManager.default.ubiquityIdentityToken == nil ? .unavailable : .available
    }
}
