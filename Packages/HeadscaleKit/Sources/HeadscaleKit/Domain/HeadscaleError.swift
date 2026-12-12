import Foundation

public enum HeadscaleError: Error, Sendable, LocalizedError, Equatable {
    case invalidURL(String)
    case missingAPIKey
    case unauthorized(String?)
    case forbidden(String?)
    case notFound(String?)
    case unsupportedOperation(String)
    case validationFailed(String)
    case serverError(statusCode: Int, message: String, code: String? = nil)
    case decodingFailed(String)
    case networkFailure(String)
    case keychainFailure(Int32)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let url):
            return String(localized: "error.invalid_url", defaultValue: "Invalid server URL: \(url)", bundle: .module)
        case .missingAPIKey:
            return String(localized: "error.missing_api_key", defaultValue: "API key is not configured", bundle: .module)
        case .unauthorized(let detail):
            let hint = String(
                localized: "error.unauthorized_hint",
                defaultValue: "Please verify you entered a full API key (hskey-api-…), not a pre-auth key (hskey-auth-…) or a masked prefix",
                bundle: .module
            )
            if let detail {
                return String(
                    localized: "error.unauthorized_with_detail",
                    defaultValue: "Authentication failed (\(detail)): \(hint)",
                    bundle: .module
                )
            }
            return String(
                localized: "error.unauthorized",
                defaultValue: "Authentication failed: \(hint)",
                bundle: .module
            )
        case .forbidden(let detail):
            if let detail {
                return String(
                    localized: "error.forbidden_with_detail",
                    defaultValue: "Permission denied: \(detail)",
                    bundle: .module
                )
            }
            return String(localized: "error.forbidden", defaultValue: "Permission denied", bundle: .module)
        case .notFound(let detail):
            if let detail {
                return String(
                    localized: "error.not_found_with_detail",
                    defaultValue: "Resource not found: \(detail)",
                    bundle: .module
                )
            }
            return String(localized: "error.not_found", defaultValue: "Resource not found", bundle: .module)
        case .unsupportedOperation(let msg):
            return String(
                localized: "error.unsupported_operation",
                defaultValue: "This feature is not supported by your Headscale version: \(msg)",
                bundle: .module
            )
        case .validationFailed(let msg):
            return msg
        case .serverError(let statusCode, let message, let code):
            if let code, !code.isEmpty {
                return String(
                    localized: "error.server_error_with_code",
                    defaultValue: "Server error (HTTP \(statusCode) · \(code)): \(message)",
                    bundle: .module
                )
            }
            return String(
                localized: "error.server_error",
                defaultValue: "Server error (HTTP \(statusCode)): \(message)",
                bundle: .module
            )
        case .decodingFailed(let detail):
            return String(
                localized: "error.decoding_failed",
                defaultValue: "Failed to decode API response: \(detail)",
                bundle: .module
            )
        case .networkFailure(let detail):
            return String(
                localized: "error.network_failure",
                defaultValue: "Network connection failed: \(detail)",
                bundle: .module
            )
        case .keychainFailure(let status):
            return String(
                localized: "error.keychain_failure",
                defaultValue: "Keychain access failed (OSStatus \(status))",
                bundle: .module
            )
        }
    }

    public static func fromHTTPResponse(statusCode: Int, data: Data) -> HeadscaleError {
        let extracted = extractErrorMessage(from: data)
        let message = extracted.message ?? HTTPURLResponse.localizedString(forStatusCode: statusCode)
        switch statusCode {
        case 401:
            return .unauthorized(extracted.message)
        case 403:
            return .forbidden(extracted.message)
        case 404:
            return .notFound(extracted.message)
        default:
            return .serverError(statusCode: statusCode, message: message, code: extracted.code)
        }
    }

    /// Handles Huma RFC 9457 Problem Details (v0 & v1 in 0.30+), gRPC-gateway v1 errors, and Tailscale v2 errors.
    static func extractErrorMessage(from data: Data) -> (message: String?, code: String?) {
        guard !data.isEmpty else { return (nil, nil) }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let code = json["code"] as? String

            // Huma Problem Details: { title, detail, errors: [{ message, location }] }
            if let errors = json["errors"] as? [[String: Any]],
               let firstMsg = errors.first?["message"] as? String, !firstMsg.isEmpty {
                if let detail = json["detail"] as? String, !detail.isEmpty {
                    return ("\(detail): \(firstMsg)", code)
                }
                return (firstMsg, code)
            }
            if let detail = json["detail"] as? String, !detail.isEmpty {
                return (detail, code)
            }
            // Tailscale v2 / gRPC-gateway v1: { message }
            if let message = json["message"] as? String, !message.isEmpty {
                return (message, code)
            }
            if let errorDesc = json["error_description"] as? String, !errorDesc.isEmpty {
                return (errorDesc, json["error"] as? String ?? code)
            }
            if let title = json["title"] as? String, !title.isEmpty {
                return (title, code)
            }
        }

        if let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return (String(text.prefix(240)), nil)
        }

        return (nil, nil)
    }
}
