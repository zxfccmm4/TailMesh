import Foundation

/// Persists the most recent successful snapshot per server so nodes/IPs remain inspectable offline.
public actor SnapshotCache {
    private let directoryURL: URL

    public init(directoryURL: URL? = nil) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.directoryURL = appSupport.appendingPathComponent("TailMesh/Snapshots", isDirectory: true)
        }
    }

    public func save(_ snapshot: ServerSnapshot) {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(snapshot)
            try data.write(to: fileURL(for: snapshot.serverID), options: .atomic)
        } catch {
            // Snapshot caching is best-effort and must not fail primary operations.
        }
    }

    public func load(serverID: UUID) -> ServerSnapshot? {
        let url = fileURL(for: serverID)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(ServerSnapshot.self, from: data)
    }

    public func delete(serverID: UUID) {
        try? FileManager.default.removeItem(at: fileURL(for: serverID))
    }

    private func fileURL(for serverID: UUID) -> URL {
        directoryURL.appendingPathComponent("\(serverID.uuidString).json")
    }
}
