import Foundation
import CloudKit
import Observation

@Observable
final class HouseholdService {

    enum HouseholdRole: String {
        case owner, member
    }

    private(set) var role: HouseholdRole?
    private(set) var shareURL: URL?
    private(set) var activeShare: CKShare?
    private(set) var isLoading = false
    private(set) var error: Error?

    private let ckContainer = CKContainer(identifier: "iCloud.com.filipmilotic.Pantry")
    private let roleKey = "household_role"
    private let shareURLKey = "household_share_url"

    init() {
        restorePersistedState()
    }

    // MARK: - Public API

    func refresh() async {
        await MainActor.run { isLoading = true; error = nil }
        defer { Task { @MainActor in isLoading = false } }
        do {
            switch role {
            case .owner:  try await refreshOwnerShare()
            case .member: try await verifyMembership()
            case .none:   break
            }
        } catch {
            await MainActor.run { self.error = error }
        }
    }

    /// Creates a zone-level CKShare so a household member can accept the invite.
    /// Returns the share so the caller can present UICloudSharingController.
    @discardableResult
    func createHousehold() async throws -> CKShare {
        await MainActor.run { isLoading = true; error = nil }
        defer { Task { @MainActor in isLoading = false } }

        let zoneID = try await pantryZoneID()
        let share = CKShare(recordZoneID: zoneID)
        share[CKShare.SystemFieldKey.title] = "Pantry" as CKRecordValue
        share.publicPermission = .none

        let savedShare = try await save(share, in: ckContainer.privateCloudDatabase)

        await MainActor.run {
            self.activeShare = savedShare
            self.shareURL = savedShare.url
            self.role = .owner
        }
        if let url = savedShare.url { persistState(role: .owner, shareURL: url) }
        return savedShare
    }

    func leaveOrDissolveHousehold() async throws {
        await MainActor.run { isLoading = true; error = nil }
        defer { Task { @MainActor in isLoading = false } }

        switch role {
        case .owner:
            if let share = activeShare {
                _ = try await ckContainer.privateCloudDatabase.deleteRecord(withID: share.recordID)
            }
        case .member:
            let zones = try await sharedZones()
            for zone in zones {
                let shareID = CKRecord.ID(recordName: "cloudkit.share", zoneID: zone.zoneID)
                _ = try? await ckContainer.sharedCloudDatabase.deleteRecord(withID: shareID)
            }
        case .none:
            break
        }

        await MainActor.run { activeShare = nil; shareURL = nil; role = nil }
        clearPersistedState()
    }

    func acceptShare(metadata: CKShare.Metadata) async throws {
        await MainActor.run { isLoading = true; error = nil }
        defer { Task { @MainActor in isLoading = false } }

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            ckContainer.accept(metadata) { _, error in
                if let error { cont.resume(throwing: error) }
                else { cont.resume() }
            }
        }

        await MainActor.run { role = .member; shareURL = nil; activeShare = nil }
        persistState(role: .member, shareURL: nil)
    }

    // MARK: - Private helpers

    private func pantryZoneID() async throws -> CKRecordZone.ID {
        let zones = try await allZones(in: ckContainer.privateCloudDatabase)
        let pantryZone = zones.first { $0.zoneID != CKRecordZone.default().zoneID }
        guard let zone = pantryZone else { throw HouseholdError.zoneNotFound }
        return zone.zoneID
    }

    private func refreshOwnerShare() async throws {
        let zoneID = try await pantryZoneID()
        let shareRecordID = CKRecord.ID(recordName: "cloudkit.share", zoneID: zoneID)
        do {
            let record = try await ckContainer.privateCloudDatabase.record(for: shareRecordID)
            let share = record as? CKShare
            await MainActor.run {
                self.activeShare = share
                if let url = share?.url { self.shareURL = url }
            }
        } catch let ckError as CKError where ckError.code == .unknownItem {
            await MainActor.run { role = nil; shareURL = nil; activeShare = nil }
            clearPersistedState()
        }
    }

    private func verifyMembership() async throws {
        let zones = try await sharedZones()
        if zones.isEmpty {
            await MainActor.run { role = nil; shareURL = nil; activeShare = nil }
            clearPersistedState()
        }
    }

    private func sharedZones() async throws -> [CKRecordZone] {
        try await allZones(in: ckContainer.sharedCloudDatabase)
    }

    private func allZones(in db: CKDatabase) async throws -> [CKRecordZone] {
        try await withCheckedThrowingContinuation { cont in
            db.fetchAllRecordZones { zones, error in
                if let error { cont.resume(throwing: error) }
                else { cont.resume(returning: zones ?? []) }
            }
        }
    }

    private func save(_ record: CKRecord, in db: CKDatabase) async throws -> CKShare {
        try await withCheckedThrowingContinuation { cont in
            db.save(record) { savedRecord, error in
                if let error {
                    cont.resume(throwing: error)
                } else if let share = savedRecord as? CKShare {
                    cont.resume(returning: share)
                } else {
                    cont.resume(throwing: HouseholdError.shareCreationFailed)
                }
            }
        }
    }

    // MARK: - Persistence

    private func restorePersistedState() {
        if let raw = UserDefaults.standard.string(forKey: roleKey),
           let restored = HouseholdRole(rawValue: raw) {
            role = restored
        }
        if let urlString = UserDefaults.standard.string(forKey: shareURLKey) {
            shareURL = URL(string: urlString)
        }
    }

    private func persistState(role: HouseholdRole, shareURL: URL?) {
        UserDefaults.standard.set(role.rawValue, forKey: roleKey)
        UserDefaults.standard.set(shareURL?.absoluteString, forKey: shareURLKey)
    }

    private func clearPersistedState() {
        UserDefaults.standard.removeObject(forKey: roleKey)
        UserDefaults.standard.removeObject(forKey: shareURLKey)
    }
}

// MARK: - Errors

enum HouseholdError: LocalizedError {
    case zoneNotFound
    case shareCreationFailed

    var errorDescription: String? {
        switch self {
        case .zoneNotFound:
            return "Pantry zone not found. Make sure iCloud sync is enabled and the app has synced at least once."
        case .shareCreationFailed:
            return "Failed to create household share."
        }
    }
}
