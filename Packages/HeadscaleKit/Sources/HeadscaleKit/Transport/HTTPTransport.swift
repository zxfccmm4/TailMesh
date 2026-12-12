import Foundation

public struct HTTPResponseData: Sendable {
    public let statusCode: Int
    public let data: Data
    public let headers: [String: String]

    public init(statusCode: Int, data: Data, headers: [String: String] = [:]) {
        self.statusCode = statusCode
        self.data = data
        self.headers = headers
    }
}

final class InsecureTLSDelegate: NSObject, URLSessionDelegate, Sendable {
    private let allowInsecure: Bool

    init(allowInsecure: Bool) {
        self.allowInsecure = allowInsecure
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if allowInsecure,
           challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            return (.useCredential, URLCredential(trust: trust))
        }
        return (.performDefaultHandling, nil)
    }
}

public actor HTTPTransport {
    public let baseURL: URL
    private let apiKey: String
    private let session: URLSession
    private let delegate: InsecureTLSDelegate?

    public init(
        baseURL: URL,
        apiKey: String,
        allowInsecureTLS: Bool = false,
        sessionConfiguration: URLSessionConfiguration? = nil,
        timeoutInterval: TimeInterval = 15
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey

        let config = sessionConfiguration ?? {
            let c = URLSessionConfiguration.ephemeral
            c.timeoutIntervalForRequest = timeoutInterval
            c.timeoutIntervalForResource = timeoutInterval * 2
            c.waitsForConnectivity = false
            return c
        }()

        if allowInsecureTLS {
            let tlsDelegate = InsecureTLSDelegate(allowInsecure: true)
            self.delegate = tlsDelegate
            self.session = URLSession(configuration: config, delegate: tlsDelegate, delegateQueue: nil)
        } else {
            self.delegate = nil
            self.session = URLSession(configuration: config)
        }
    }

    deinit {
        session.finishTasksAndInvalidate()
    }

    public func makeURL(path: String, queryItems: [URLQueryItem] = []) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw HeadscaleError.invalidURL(baseURL.absoluteString)
        }
        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        components.path = basePath + normalizedPath
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw HeadscaleError.invalidURL(baseURL.absoluteString + normalizedPath)
        }
        return url
    }

    public func sendRaw(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: Data? = nil,
        contentType: String? = "application/json",
        accept: String? = "application/json",
        authenticated: Bool = true
    ) async throws -> HTTPResponseData {
        let url = try makeURL(path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData

        if authenticated {
            guard !apiKey.isEmpty else {
                throw HeadscaleError.missingAPIKey
            }
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        if let accept {
            request.setValue(accept, forHTTPHeaderField: "Accept")
        }
        if let body {
            request.httpBody = body
            if let contentType {
                request.setValue(contentType, forHTTPHeaderField: "Content-Type")
            }
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw HeadscaleError.networkFailure(Self.localizedURLError(error))
        } catch {
            throw HeadscaleError.networkFailure(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw HeadscaleError.networkFailure(
                String(localized: "transport.non_http_response", defaultValue: "Received a non-HTTP response", bundle: .module)
            )
        }

        var headers: [String: String] = [:]
        for (k, v) in http.allHeaderFields {
            headers[String(describing: k).lowercased()] = String(describing: v)
        }

        return HTTPResponseData(statusCode: http.statusCode, data: data, headers: headers)
    }

    public func request<Response: Decodable>(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        authenticated: Bool = true
    ) async throws -> Response {
        let response = try await sendRaw(
            method: method,
            path: path,
            queryItems: queryItems,
            body: nil,
            contentType: nil,
            authenticated: authenticated
        )
        return try decodeJSON(Response.self, from: response)
    }

    public func request<Body: Encodable, Response: Decodable>(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: Body,
        contentType: String = "application/json",
        authenticated: Bool = true
    ) async throws -> Response {
        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(body)
        } catch {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "transport.serialization_failed",
                    defaultValue: "Failed to encode request: \(error.localizedDescription)",
                    bundle: .module
                )
            )
        }
        let response = try await sendRaw(
            method: method,
            path: path,
            queryItems: queryItems,
            body: encoded,
            contentType: contentType,
            authenticated: authenticated
        )
        return try decodeJSON(Response.self, from: response)
    }

    public func requestNoContent(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        authenticated: Bool = true
    ) async throws {
        let response = try await sendRaw(
            method: method,
            path: path,
            queryItems: queryItems,
            body: nil,
            contentType: nil,
            authenticated: authenticated
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
    }

    public func requestNoContent<Body: Encodable>(
        method: String,
        path: String,
        queryItems: [URLQueryItem] = [],
        body: Body,
        contentType: String = "application/json",
        authenticated: Bool = true
    ) async throws {
        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(body)
        } catch {
            throw HeadscaleError.validationFailed(
                String(
                    localized: "transport.serialization_failed",
                    defaultValue: "Failed to encode request: \(error.localizedDescription)",
                    bundle: .module
                )
            )
        }
        let response = try await sendRaw(
            method: method,
            path: path,
            queryItems: queryItems,
            body: encoded,
            contentType: contentType,
            authenticated: authenticated
        )
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
    }

    public func probeStatus(path: String, authenticated: Bool = false) async -> Int? {
        guard let response = try? await sendRaw(
            method: "GET",
            path: path,
            accept: "*/*",
            authenticated: authenticated
        ) else {
            return nil
        }
        return response.statusCode
    }

    private func decodeJSON<T: Decodable>(_ type: T.Type, from response: HTTPResponseData) throws -> T {
        guard (200...299).contains(response.statusCode) else {
            throw HeadscaleError.fromHTTPResponse(statusCode: response.statusCode, data: response.data)
        }
        do {
            return try JSONDecoder().decode(T.self, from: response.data)
        } catch {
            throw HeadscaleError.decodingFailed("\(T.self): \(error.localizedDescription)")
        }
    }

    private static func localizedURLError(_ error: URLError) -> String {
        switch error.code {
        case .timedOut:
            return String(
                localized: "transport.timeout",
                defaultValue: "Request timed out; please check your network or server URL",
                bundle: .module
            )
        case .cannotFindHost:
            return String(
                localized: "transport.cannot_find_host",
                defaultValue: "Unable to resolve server hostname",
                bundle: .module
            )
        case .cannotConnectToHost:
            return String(
                localized: "transport.cannot_connect",
                defaultValue: "Unable to connect to server port",
                bundle: .module
            )
        case .notConnectedToInternet:
            return String(
                localized: "transport.no_internet",
                defaultValue: "This device is not connected to the internet",
                bundle: .module
            )
        case .serverCertificateUntrusted, .serverCertificateHasUnknownRoot, .secureConnectionFailed:
            return String(
                localized: "transport.tls_failed",
                defaultValue: "TLS certificate verification failed (enable insecure TLS in server settings for self-signed certificates)",
                bundle: .module
            )
        default:
            return error.localizedDescription
        }
    }
}

/// Decodes JSON IDs that may be encoded as either String ("12") or UInt64 (12) across Headscale versions.
struct FlexibleStringID: Decodable, Sendable {
    let value: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            self.value = str
        } else if let intVal = try? container.decode(UInt64.self) {
            self.value = String(intVal)
        } else if let signedVal = try? container.decode(Int64.self) {
            self.value = String(signedVal)
        } else {
            throw DecodingError.typeMismatch(
                String.self,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Expected String or Integer ID")
            )
        }
    }
}
