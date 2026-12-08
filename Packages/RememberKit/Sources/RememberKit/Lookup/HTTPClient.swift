import Foundation

/// Fetches the body of a URL. The lookup clients take one so tests can swap
/// in canned responses.
public protocol HTTPClient: Sendable {
    func get(_ url: URL, headers: [String: String]) async throws -> Data
}

public extension HTTPClient {
    func get(_ url: URL) async throws -> Data {
        try await get(url, headers: [:])
    }
}

/// What went wrong with a lookup. A plain set of cases: it never carries a
/// URL or a header, so a key or login can't leak through an error.
public enum LookupError: Error, Equatable, Sendable {
    case badStatus(Int)
    case network
    case decoding
    case timedOut
    /// No Metron username or password saved.
    case missingLogin
    /// Metron answered 401.
    case unauthorized
    /// Metron answered 429.
    case busy

    /// What the add screen shows for a Metron problem: on its own for a
    /// barcode lookup, or as a note above the books for a title search.
    public func userMessage(forUPC: Bool) -> String {
        switch self {
        case .missingLogin:
            forUPC ? "Single issues need a Metron login" : "Series results need a Metron login"
        case .unauthorized: "Metron didn't accept your login"
        case .busy: "Metron is busy, try again in a minute"
        default: "Couldn't reach Metron"
        }
    }
}

/// The real client. Gives up after 5 seconds with no data, and sends a
/// generic User-Agent with no personal details.
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func get(_ url: URL, headers: [String: String]) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        request.setValue("Remember (macOS)", forHTTPHeaderField: "User-Agent")
        // Authorization is one of URLSession's reserved headers, but setting
        // it by hand is expected to work for Basic auth (manual check M1).
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LookupError.network
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw LookupError.badStatus(http.statusCode)
        }
        return data
    }
}

/// Decodes JSON, turning any failure into `.decoding`.
func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
    do {
        return try JSONDecoder().decode(type, from: data)
    } catch {
        // Which field didn't fit, for when a real reply surprises us.
        LookupService.log.error("Couldn't read \(String(describing: type), privacy: .public): \(String(describing: error), privacy: .public)")
        throw LookupError.decoding
    }
}

/// Builds a URL with query items. URLComponents leaves "+" alone, but both
/// APIs read it as a space, so "C++" would be searched as "C  ".
func queryURL(_ base: String, _ items: [URLQueryItem]) -> URL {
    var parts = URLComponents(string: base)!
    parts.queryItems = items
    parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
    return parts.url!
}

/// Providers sometimes say 0 pages. Treat that as unknown, since a saved
/// count has to be 1 or more.
func positive(_ count: Int?) -> Int? {
    guard let count, count > 0 else { return nil }
    return count
}
