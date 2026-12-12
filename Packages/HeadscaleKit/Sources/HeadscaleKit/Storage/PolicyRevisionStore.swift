import Foundation

/// Stores timestamped local ACL policy snapshots per server so admins can inspect diffs or roll back safely.
public actor PolicyRevisionStore {
    private let directoryURL: URL
    private let maxRevisionsPerServer: Int

    public init(directoryURL: URL? = nil, maxRevisionsPerServer: Int = 30) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.directoryURL = appSupport.appendingPathComponent("TailMesh/PolicyHistory", isDirectory: true)
        }
        self.maxRevisionsPerServer = max(1, maxRevisionsPerServer)
    }

    public func list(serverID: UUID) -> [HSPolicyRevision] {
        let url = fileURL(for: serverID)
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([HSPolicyRevision].self, from: data)) ?? []
    }

    /// Appends a new revision unless the newest stored revision already has identical policy text.
    @discardableResult
    public func record(serverID: UUID, policy: String, note: String) -> [HSPolicyRevision] {
        var existing = list(serverID: serverID)
        if let latest = existing.first, latest.policy == policy {
            return existing
        }

        let revision = HSPolicyRevision(serverID: serverID, policy: policy, savedAt: Date(), note: note)
        existing.insert(revision, at: 0)
        if existing.count > maxRevisionsPerServer {
            existing = Array(existing.prefix(maxRevisionsPerServer))
        }
        persist(existing, for: serverID)
        return existing
    }

    public func clear(serverID: UUID) {
        try? FileManager.default.removeItem(at: fileURL(for: serverID))
    }

    private func persist(_ revisions: [HSPolicyRevision], for serverID: UUID) {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(revisions)
            try data.write(to: fileURL(for: serverID), options: .atomic)
        } catch {
            // Local policy revision history is best-effort.
        }
    }

    private func fileURL(for serverID: UUID) -> URL {
        directoryURL.appendingPathComponent("\(serverID.uuidString).json")
    }
}
