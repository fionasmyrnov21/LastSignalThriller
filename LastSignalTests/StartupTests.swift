import XCTest
@testable import LastSignal

private final class StubResponse: URLProtocol {
    static var respond: (URLRequest) throws -> (Int, String) = { _ in (200, "") }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (code, body) = try Self.respond(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}

@MainActor final class StartupTests: XCTestCase {
    let parameters = EntryParameters(systemVersion: "18.6", language: "en", deviceModel: "arm64", country: "AE")
    let initial = "https://example.org/start?auth=123#first"

    func startup(_ defaults: UserDefaults) -> StartupViewModel {
        let config = RequestPolicy.configuration()
        config.protocolClasses = [StubResponse.self]
        return StartupViewModel(store: EntryStore(storage: defaults), client: EntryClient(session: URLSession(configuration: config)), parameters: parameters)
    }

    func testFreshEntryAndRestoration() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data([0]), forKey: "savedEntry")
        ContentLocationStore(initialAddress: initial, storage: defaults).remember("https://example.org/stale")
        let initial = self.initial
        StubResponse.respond = { req in
            XCTAssertEqual(req.httpMethod, "GET")
            let url = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)!
            XCTAssertEqual(url.host, "gtappinfo.top")
            XCTAssertEqual(url.path, "/ios-vdm-35/server.php")
            let encoded = url.queryItems!.first { $0.name == "token" }!.value!
            XCTAssertEqual(String(data: Data(base64Encoded: encoded)!, encoding: .utf8), "p=Bs2675kDjkb5Ga&os=18.6&lng=en&devicemodel=arm64&country=AE")
            return (200, "abc#" + initial)
        }
        let first = startup(defaults)
        await first.start()
        XCTAssertEqual(first.route, .content(initial))
        XCTAssertEqual(EntryStore(storage: defaults).load()?.token, "abc")
        StubResponse.respond = { _ in XCTFail("Unexpected repeat request"); return (500, "") }
        let second = startup(defaults)
        XCTAssertEqual(second.route, .content(initial))
        await second.start()
        let location = ContentLocationStore(initialAddress: initial, storage: defaults)
        XCTAssertEqual(location.restore(), initial)
        location.remember("https://example.org/next?q=1#frag")
        location.remember("https://other.example/foreign")
        location.remember("https://example.org:444/foreign")
        XCTAssertEqual(ContentLocationStore(initialAddress: initial, storage: defaults).restore(), "https://example.org/next")
        XCTAssertEqual(BrowserScreen.privacyAddress, "https://gtappinfo.top/a-vdm-30/privacy-policy/")
    }

    func testFallbackAndRetryOnNextLaunch() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for (code, body) in [(200, "#https://example.org"), (200, "abc#http://example.org"), (500, "abc#https://example.org"), (0, "")] {
            StubResponse.respond = { _ in
                if code == 0 { throw URLError(.timedOut) }
                return (code, body)
            }
            let launch = startup(defaults)
            await launch.start()
            XCTAssertEqual(launch.route, .game)
            XCTAssertNil(EntryStore(storage: defaults).load())
        }
        StubResponse.respond = { _ in (200, "ok#https://example.org") }
        let launch = startup(defaults)
        await launch.start()
        XCTAssertEqual(launch.route, .content("https://example.org"))
    }
}
