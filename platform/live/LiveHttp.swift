// Requests over the web, by iOS's own networking. Foundation only, so the Mac harness sends real
// ones through it.
import Foundation

/// Requests sent by a `URLSession`.
@MainActor
final class LiveHttp: HttpService {
    private let session: URLSession

    /// By default a session that keeps nothing on the phone: no cookies, cache or passwords.
    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    func send(_ request: Http.Request, redirects: Redirects) async -> Result<Http.Response, Http.Failure> {
        guard let sent = Self.urlRequest(request) else { return .failure(.badUrl(request.url)) }
        do {
            let (body, answer) = try await session.data(for: sent, delegate: Self.follower(redirects))
            // A boundary: the answer to an http(s) URL is always an `HTTPURLResponse`.
            guard let answer = answer as? HTTPURLResponse else { return .failure(.failed("not a web response")) }
            let headers = answer.allHeaderFields.map { name, value in
                Http.Header(name: String(describing: name), value: String(describing: value))
            }
            return .success(
                Http.Response(
                    body: [UInt8](body), headers: headers.sorted { $0.name < $1.name },
                    status: UInt16(clamping: answer.statusCode)))
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff: return .failure(.offline)
            case .timedOut: return .failure(.timedOut)
            default: return .failure(.failed(error.localizedDescription))
            }
        } catch {
            return .failure(.failed(error.localizedDescription))
        }
    }

    /// What decides where a redirect may lead; none lets it lead anywhere.
    private static func follower(_ redirects: Redirects) -> OnlyListed? {
        switch redirects {
        case .anywhere: nil
        case .only(let sites): OnlyListed(sites)
        }
    }

    /// `request` as Foundation has it; nil when its URL is no web address.
    private static func urlRequest(_ request: Http.Request) -> URLRequest? {
        guard let url = URL(string: request.url), let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme), url.host() != nil
        else { return nil }
        var sent = URLRequest(url: url)
        func carrying(_ method: String, _ bytes: [UInt8], _ contentType: String) {
            sent.httpMethod = method
            sent.httpBody = Data(bytes)
            sent.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        switch request.method {
        case .get: sent.httpMethod = "GET"
        case .head: sent.httpMethod = "HEAD"
        case .delete: sent.httpMethod = "DELETE"
        case .post(let bytes, let contentType): carrying("POST", bytes, contentType)
        case .put(let bytes, let contentType): carrying("PUT", bytes, contentType)
        case .patch(let bytes, let contentType): carrying("PATCH", bytes, contentType)
        }
        for header in request.headers { sent.addValue(header.value, forHTTPHeaderField: header.name) }
        return sent
    }
}

/// Follows a redirect only to a website the app lists. Any other is handed back as the answer, and nothing is
/// sent there.
private final class OnlyListed: NSObject, URLSessionTaskDelegate {
    private let listed: Set<Site>

    init(_ sites: [String]) {
        listed = Set(sites.compactMap { URL(string: $0).flatMap(Site.init) })
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        guard let to = request.url.flatMap(Site.init), listed.contains(to) else { return nil }
        return request
    }

    /// Where a URL is, the port its scheme implies written out. Read from the URL's parts, so that no way of writing
    /// one passes for another.
    private struct Site: Hashable {
        let scheme: String
        let host: String
        let port: Int

        init?(_ url: URL) {
            guard let scheme = url.scheme?.lowercased(), let host = url.host()?.lowercased() else { return nil }
            self.scheme = scheme
            self.host = host
            port = url.port ?? (scheme == "https" ? 443 : 80)
        }
    }
}
