import SwiftUI
import WebKit

struct BrowserScreen: View {
    static let privacyAddress = "https://lastsignal-thriller.top"
    private let location: ContentLocationStore?
    private let address: String
    @EnvironmentObject private var orientation: OrientationDelegate
    let close: () -> Void
    @Environment(\.scenePhase) private var phase
    @State private var failed = false
    @State private var loading = true
    @State private var attempt = 0

    init(address: String, remembersLocation: Bool, close: @escaping () -> Void) {
        location = remembersLocation ? ContentLocationStore(initialAddress: address) : nil
        self.address = address
        self.close = close
    }

    var body: some View {
        ZStack {
            BrowserFrame(address: location?.restore() ?? address, location: location,
                         failed: $failed, loading: $loading)
                .id(attempt)
                .ignoresSafeArea(.container)
            if failed {
                VStack(spacing: 16) {
                    Text("Unable to open this page").font(.headline)
                    Button("Retry") { failed = false; loading = true; attempt += 1 }
                    if location != nil { Button("Open game", action: close) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.base.ignoresSafeArea())
            } else if loading {
                ProgressView().accessibilityLabel("Loading")
            }
        }
        .overlay(alignment: .topTrailing) {
            if location == nil {
                Button("Done", action: close)
                    .padding(.horizontal, 16).frame(minHeight: 44)
                    .background(.regularMaterial, in: Capsule())
                    .padding(8)
            }
        }
        .statusBarHidden()
        .onAppear { orientation.setBrowserVisible(true) }
        .onDisappear { orientation.setBrowserVisible(false) }
        .onChange(of: phase) { phase in
            if phase == .background { ContentSession.shared.saveForBackground() }
        }
    }
}

private struct BrowserFrame: UIViewRepresentable {
    let address: String
    let location: ContentLocationStore?
    @Binding var failed: Bool
    @Binding var loading: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = ContentSession.shared.dataStore
        let view = WKWebView(frame: .zero, configuration: config)
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        view.allowsBackForwardNavigationGestures = true
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        context.coordinator.task = Task { @MainActor [weak view] in
            await ContentSession.shared.prepare()
            guard !Task.isCancelled, let url = URL(string: address) else { return }
            if location == nil { view?.accessibilityIdentifier = "browser:" + url.absoluteString }
            view?.load(RequestPolicy.fresh(URLRequest(url: url)))
        }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.task?.cancel()
        view.navigationDelegate = nil
        view.stopLoading()
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let frame: BrowserFrame
        var task: Task<Void, Never>?
        init(_ frame: BrowserFrame) { self.frame = frame }

        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            frame.loading = false
            if let address = view.url?.absoluteString { frame.location?.remember(address) }
            Task { await ContentSession.shared.capture() }
        }

        func webView(_ view: WKWebView, decidePolicyFor response: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
                frame.failed = true
                decisionHandler(.cancel)
            } else { decisionHandler(.allow) }
        }

        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { report(error) }
        func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { report(error) }
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) { frame.failed = true }

        private func report(_ error: Error) {
            let failure = error as NSError
            if failure.domain != NSURLErrorDomain || failure.code != NSURLErrorCancelled { frame.failed = true }
        }

        func webView(_ view: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil { view.load(navigationAction.request) }
            return nil
        }
    }
}
