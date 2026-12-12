import Foundation

/// Lightweight YAML summary parser for `/api/v1/config` and `/api/headscale/v0/config` responses.
public enum ServerConfigParser {
    public static func parseYAML(_ yaml: String) -> HSServerConfigSummary {
        var summary = HSServerConfigSummary()
        var currentTopSection: String?
        var currentSubSection: String?

        for rawLine in yaml.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }

            let indent = rawLine.prefix { $0 == " " }.count
            guard let colonIndex = trimmed.firstIndex(of: ":") else { continue }
            let key = String(trimmed[..<colonIndex]).trimmingCharacters(in: .whitespaces)
            let rawValue = stripInlineComment(String(trimmed[trimmed.index(after: colonIndex)...]))

            if indent == 0 {
                currentTopSection = key
                currentSubSection = nil
                if key == "server_url", !rawValue.isEmpty {
                    summary.serverURL = unquote(rawValue)
                }
            } else if indent == 2 {
                currentSubSection = rawValue.isEmpty ? key : nil
                switch (currentTopSection, key) {
                case ("dns", "magic_dns"):
                    summary.magicDNSEnabled = parseBool(rawValue)
                case ("dns", "base_domain") where !rawValue.isEmpty:
                    summary.baseDomain = unquote(rawValue)
                case ("policy", "mode") where !rawValue.isEmpty:
                    summary.policyMode = unquote(rawValue)
                default:
                    break
                }
            } else if indent >= 4 {
                if currentTopSection == "derp", currentSubSection == "server", key == "enabled" {
                    summary.embeddedDERPEnabled = parseBool(rawValue)
                }
            }
        }

        return summary
    }

    private static func stripInlineComment(_ raw: String) -> String {
        var inSingleQuote = false
        var inDoubleQuote = false
        var result = ""
        for ch in raw {
            if ch == "'" && !inDoubleQuote {
                inSingleQuote.toggle()
            } else if ch == "\"" && !inSingleQuote {
                inDoubleQuote.toggle()
            } else if ch == "#" && !inSingleQuote && !inDoubleQuote {
                break
            }
            result.append(ch)
        }
        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func unquote(_ raw: String) -> String {
        var value = raw
        if (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
           (value.hasPrefix("'") && value.hasSuffix("'")), value.count >= 2 {
            value.removeFirst()
            value.removeLast()
        }
        return value
    }

    private static func parseBool(_ raw: String) -> Bool? {
        switch unquote(raw).lowercased() {
        case "true", "yes", "1": return true
        case "false", "no", "0": return false
        default: return nil
        }
    }
}
