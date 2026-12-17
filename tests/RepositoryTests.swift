import Foundation

// Offline by construction. No test creates a session or calls Repository.fetch.
func testRepository() {
    let source = "https://github.com/test-user/Demo_01"
    let raw = "https://raw.githubusercontent.com/test-user/Demo_01"
    for suffix in ["", "/", ".git", ".git/"] {
        let url = try? Repository.source(" \(source)\(suffix)\n")
        precondition(url?.absoluteString == raw + "/HEAD/chavder.app.json")
    }
    for file in ["main/examples/grid.json", "v1.2.0/App.JSON", "0bbaf33/.samples/probe.json"] {
        for url in [source + "/blob/" + file, source + "/raw/" + file, raw + "/" + file] {
            precondition((try? Repository.source(url))?.absoluteString == raw + "/" + file)
        }
    }

    for address in [
        "", "owner/repo", "file:///tmp/manifest.json", "http://github.com/a/b",
        "https://github.com.evil.example/a/b", "https://github.com@evil.example/a/b",
        "https://private-value@github.com/a/b", "https://github.com:443/a/b",
        "https://github.com//repo", "https://github.com/owner/.git", "https://github.com/a/...",
        "https://github.com/a/..", "https://github.com/a/a%2fb", "https://github.com/a/ä",
        raw, raw + "/file.json", raw + "/main/../file.json", source + "/tree/main/a.json",
        source + "?token=private-value", source + "#private-value", source + "//", source + "/blob/a.json",
        source + "/blob/./x.json", source + "/blob/../x.json", source + "/blob/main/../x.json",
        source + "/blob/main//x.json", source + "/blob/main/..\\x.json", source + "/blob/main/x.json/",
        source + "/blob/main/x.zip", source + "/blob/main/x.json?private-value",
        source + "/blob/main/%2e%2e/x.json", source + "/blob/main/x%00.json",
        source + "/blob/main/\nprivate-value.json", source + String(repeating: "a", count: 2048),
    ] {
        do {
            _ = try Repository.source(address)
            preconditionFailure("Accepted an invalid GitHub address")
        } catch {
            precondition(!error.localizedDescription.contains("private-value"))
        }
    }

    let expected = URL(string: raw + "/HEAD/chavder.app.json")!
    func body(_ status: Int = 200, at url: URL? = nil, length: Int? = nil) throws -> Repository.Body {
        let response = HTTPURLResponse(
            url: url ?? expected, statusCode: status, httpVersion: nil,
            headerFields: length.map { ["Content-Length": String($0)] })!
        return try Repository.Body(response: response, expected: expected)
    }
    for status in [204, 206, 301, 302, 307, 308, 401, 403, 404, 429, 500] {
        precondition((try? body(status)) == nil)
    }
    precondition((try? body(200, at: URL(string: "https://example.org/a.json"))) == nil)
    precondition((try? body(length: 32_769)) == nil)
    precondition((try? body(length: 32_768)) != nil)
    var bounded = try! body()
    precondition((try? bounded.finish()) == nil)
    for _ in 0..<32_768 { try! bounded.append(65) }
    precondition((try? bounded.finish())?.count == 32_768)
    precondition((try? bounded.append(65)) == nil)
}
