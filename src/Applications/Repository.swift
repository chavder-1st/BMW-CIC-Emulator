import Foundation

/// A one-shot, anonymous download. Only the application's explicit import action calls fetch.
enum Repository {
    private static let raw = "https://raw.githubusercontent.com/"
    private static let limit = 32 * 1024

    enum Failure: LocalizedError {
        case address, redirected, length, unavailable(Int), timeout, transport

        func message(de: Bool) -> String {
            switch self {
            case .address:
                return de
                    ? "Öffentliches GitHub-Repository oder direkten JSON-Link angeben."
                    : "Enter a public GitHub repository or a direct JSON file link."
            case .redirected:
                return de
                    ? "Weiterleitung abgelehnt. Bitte den direkten Link verwenden."
                    : "Redirect blocked. Use the direct link."
            case .length:
                return de
                    ? "Die JSON-Datei muss 1 Byte bis 32 KiB groß sein."
                    : "The JSON file must contain 1 byte to 32 KiB."
            case .unavailable(let code):
                return de
                    ? "JSON-Datei fehlt oder Repository nicht verfügbar (HTTP \(code))."
                    : "Missing app manifest or repository unavailable (HTTP \(code))."
            case .timeout:
                return de ? "Zeitüberschreitung beim Abruf von GitHub." : "GitHub request timed out."
            case .transport:
                return de ? "GitHub ist nicht erreichbar." : "Could not reach GitHub."
            }
        }

        var errorDescription: String? {
            message(de: Locale.preferredLanguages.first?.hasPrefix("de") == true)
        }
    }

    /// Build a fresh URL from ASCII path elements. Never pass the pasted address to URLSession.
    static func source(_ address: String) throws -> URL {
        guard address.utf8.count <= 2048 else { throw Failure.address }
        let text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let web = "https://github.com/"
        let isRaw = text.hasPrefix(raw)
        guard isRaw || text.hasPrefix(web) else { throw Failure.address }

        let suffix = text.dropFirst(isRaw ? raw.count : web.count)
        var parts = suffix.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if !isRaw && parts.count == 3 && parts.last == "" { parts.removeLast() }
        guard parts.count >= 2 else { throw Failure.address }
        if !isRaw && parts.count == 2 {
            if parts[1].hasSuffix(".git") { parts[1].removeLast(4) }
            parts += ["HEAD", "chavder.app.json"]
        } else if !isRaw {
            guard parts.count >= 5, parts[2] == "blob" || parts[2] == "raw" else {
                throw Failure.address
            }
            parts.remove(at: 2)
        }

        guard parts.count >= 4, parts[0].utf8.count <= 39, parts[1].utf8.count <= 100,
            parts[0].range(of: #"\A[a-zA-Z0-9]+(?:-[a-zA-Z0-9]+)*\z"#, options: .regularExpression) != nil,
            parts.allSatisfy({ part in
                part.utf8.count <= 255 && part.contains(where: { $0 != "." })
                    && part.range(of: #"\A[a-zA-Z0-9._-]+\z"#, options: .regularExpression) != nil
            }),
            let filename = parts.last, filename.count > 5, filename.lowercased().hasSuffix(".json"),
            let url = URL(string: raw + parts.joined(separator: "/"))
        else { throw Failure.address }
        return url
    }

    // Check both the declared and observed size. A chunked response may omit Content-Length.
    struct Body {
        private var bytes = Data()

        init(response: URLResponse, expected: URL) throws {
            guard let http = response as? HTTPURLResponse else { throw Failure.transport }
            guard http.url == expected, !(300..<400).contains(http.statusCode) else {
                throw Failure.redirected
            }
            guard http.statusCode == 200 else { throw Failure.unavailable(http.statusCode) }
            guard http.expectedContentLength <= limit else { throw Failure.length }
        }

        mutating func append(_ byte: UInt8) throws {
            guard bytes.count < limit else { throw Failure.length }
            bytes.append(byte)
        }

        func finish() throws -> Data {
            guard !bytes.isEmpty else { throw Failure.length }
            return bytes
        }
    }

    /// Returns untrusted bytes. The local manifest loader handles schema and content checks.
    static func fetch(_ address: String) async throws -> Data {
        let url = try source(address)
        let settings = URLSessionConfiguration.ephemeral
        settings.urlCache = nil
        settings.urlCredentialStorage = nil
        settings.httpCookieStorage = nil
        settings.httpShouldSetCookies = false
        settings.timeoutIntervalForRequest = 15
        settings.timeoutIntervalForResource = 15
        let session = URLSession(configuration: settings, delegate: AnonymousDownload(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpMethod = "GET"
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        do {
            try Task.checkCancellation()
            let (stream, response) = try await session.bytes(for: request)
            var body = try Body(response: response, expected: url)
            for try await byte in stream { try body.append(byte) }
            try Task.checkCancellation()
            return try body.finish()
        } catch let failure as Failure {
            throw failure
        } catch {
            if Task.isCancelled { throw CancellationError() }
            if (error as? URLError)?.code == .timedOut { throw Failure.timeout }
            // Never put a pasted URL, host response body or transport details into the app log.
            throw Failure.transport
        }
    }
}

private final class AnonymousDownload: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? { nil }

    func urlSession(
        _ session: URLSession, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust {
            return (.performDefaultHandling, nil)
        }
        return (.cancelAuthenticationChallenge, nil)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        await urlSession(session, didReceive: challenge)
    }
}
