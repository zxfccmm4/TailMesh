import Foundation

public enum ParsedAuthKind: Sendable, Hashable {
    case registerAuthID(authID: String, suggestedUser: String?)
    case approveOrRejectAuthID(authID: String)
    case legacyNodeKey(key: String, suggestedUser: String?)
}

/// Extracts Headscale auth IDs or legacy machine/node keys from registration URLs,
/// `headscale` CLI snippets, or raw IDs pasted from the clipboard.
public enum AuthInputParser {
    public static func parse(_ raw: String) -> ParsedAuthKind? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Check Headscale URL: https://.../register/<auth_id> or /auth/<auth_id>
        if let urlMatch = firstCapture(
            in: trimmed,
            pattern: #"https?://[^\s]+/(register|auth)/([A-Za-z0-9_-]{8,128})"#
        ) {
            let segment = urlMatch[1]
            let token = urlMatch[2]
            if segment == "auth" {
                return .approveOrRejectAuthID(authID: token)
            }
            if token.hasPrefix("mkey:") || token.hasPrefix("nodekey:") {
                return .legacyNodeKey(key: token, suggestedUser: nil)
            }
            return .registerAuthID(authID: token, suggestedUser: nil)
        }

        // 2. Check legacy `headscale nodes register --user <U> --key <K>`
        if trimmed.contains("nodes register") || trimmed.contains("node register") {
            let key = flagValue(in: trimmed, names: ["--key", "-k"])
            let user = flagValue(in: trimmed, names: ["--user", "-u"])
            if let key, !key.isEmpty {
                if key.hasPrefix("mkey:") || key.hasPrefix("nodekey:") {
                    return .legacyNodeKey(key: key, suggestedUser: user)
                }
                return .registerAuthID(authID: key, suggestedUser: user)
            }
        }

        // 3. Check `headscale auth approve|reject --auth-id <ID>` or positional `headscale auth approve <ID>`
        if trimmed.contains("auth approve") || trimmed.contains("auth reject") {
            if let authID = flagValue(in: trimmed, names: ["--auth-id", "--id"]) {
                return .approveOrRejectAuthID(authID: authID)
            }
            if let positional = firstCapture(
                in: trimmed,
                pattern: #"auth\s+(?:approve|reject)\s+([A-Za-z0-9_-]{6,128})"#
            ) {
                return .approveOrRejectAuthID(authID: positional[1])
            }
        }

        // 4. Check `headscale auth register --auth-id <ID> --user <U>` or positional `headscale auth register <ID> <U>`
        if trimmed.contains("auth register") {
            if let authID = flagValue(in: trimmed, names: ["--auth-id", "--key", "--id"]) {
                let user = flagValue(in: trimmed, names: ["--user", "-u"])
                return .registerAuthID(authID: authID, suggestedUser: user)
            }
            if let pos = firstCapture(
                in: trimmed,
                pattern: #"auth\s+register\s+([A-Za-z0-9_-]{6,128})(?:\s+([a-z0-9][a-z0-9._-]{0,62}))?"#
            ) {
                let user = pos.count > 2 && !pos[2].isEmpty ? pos[2] : nil
                return .registerAuthID(authID: pos[1], suggestedUser: user)
            }
        }

        // 5. Raw legacy nodekey / mkey
        if trimmed.hasPrefix("mkey:") || trimmed.hasPrefix("nodekey:") {
            let token = trimmed.components(separatedBy: .whitespacesAndNewlines).first ?? trimmed
            return .legacyNodeKey(key: token, suggestedUser: nil)
        }

        // 6. Plain auth ID token (single token without spaces)
        if trimmed.range(of: #"^[A-Za-z0-9_-]{8,128}$"#, options: .regularExpression) != nil {
            return .registerAuthID(authID: trimmed, suggestedUser: nil)
        }

        return nil
    }

    private static func flagValue(in text: String, names: [String]) -> String? {
        for flag in names {
            let escaped = NSRegularExpression.escapedPattern(for: flag)
            let pattern = #"(?:^|\s)"# + escaped + #"(?:=|\s+)["']?([^\s"']+)["']?"#
            if let match = firstCapture(in: text, pattern: pattern), match.count > 1 {
                return match[1]
            }
        }
        return nil
    }

    private static func firstCapture(in text: String, pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange) else { return nil }
        var groups: [String] = []
        for idx in 0..<match.numberOfRanges {
            let r = match.range(at: idx)
            if let swiftRange = Range(r, in: text) {
                groups.append(String(text[swiftRange]))
            } else {
                groups.append("")
            }
        }
        return groups
    }
}
