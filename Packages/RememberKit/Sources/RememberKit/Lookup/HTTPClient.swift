import Foundation

/// Fetches the body of a URL. The lookup clients take one so tests can swap
/// in canned responses.
public protocol HTTPClient: Sendable {
    func get(_ url: URL) async throws -> Data
}

public enum LookupError: Error, Equatable, Sendable {
    case badStatus(Int)
    case network
    case decoding
    case timedOut
}

/// The real client. Gives up after 5 seconds with no data, and sends a
/// generic User-Agent with no personal details.
public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        request.setValue("Remember (macOS)", forHTTPHeaderField: "User-Agent")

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
        throw LookupError.decoding
    }
}
