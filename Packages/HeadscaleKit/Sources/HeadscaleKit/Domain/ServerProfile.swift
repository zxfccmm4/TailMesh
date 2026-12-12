import Foundation

public enum ServerBadgeColor: String, Sendable, Hashable, Codable, CaseIterable {
    case blue
    case teal
    case green
    case orange
    case purple
    case pink

    public var displayName: String {
        switch self {
        case .blue:
            return String(localized: "server_color.blue", defaultValue: "Ocean Blue", bundle: .module)
        case .teal:
            return String(localized: "server_color.teal", defaultValue: "Teal", bundle: .module)
        case .green:
            return String(localized: "server_color.green", defaultValue: "Emerald", bundle: .module)
        case .orange:
            return String(localized: "server_color.orange", defaultValue: "Warm Orange", bundle: .module)
        case .purple:
            return String(localized: "server_color.purple", defaultValue: "Star Purple", bundle: .module)
        case .pink:
            return String(localized: "server_color.pink", defaultValue: "Crimson", bundle: .module)
        }
    }
}

public struct ServerProfile: Sendable, Hashable, Identifiable, Codable {
    public let id: UUID
    public var name: String
    public var baseURLString: String
    public var allowInsecureTLS: Bool
    public var badgeColor: ServerBadgeColor
    public var magicDNSDomainOverride: String?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        baseURLString: String,
        allowInsecureTLS: Bool = false,
        badgeColor: ServerBadgeColor = .blue,
        magicDNSDomainOverride: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.baseURLString = Self.normalizeBaseURL(baseURLString)
        self.allowInsecureTLS = allowInsecureTLS
        self.badgeColor = badgeColor
        self.magicDNSDomainOverride = magicDNSDomainOverride
        self.createdAt = createdAt
    }

    public var baseURL: URL? {
        URL(string: Self.normalizeBaseURL(baseURLString))
    }

    public var hostDisplay: String {
        guard let url = baseURL, let host = url.host else { return baseURLString }
        if let port = url.port {
            return "\(host):\(port)"
        }
        return host
    }

    public static func normalizeBaseURL(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !trimmed.contains("://") {
            trimmed = "https://\(trimmed)"
        }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }
}
