import SwiftUI

@main
struct LastSignalApp: App {
    @UIApplicationDelegateAdaptor(OrientationDelegate.self) private var orientation

    var body: some Scene {
        WindowGroup {
            BootReceiver().preferredColorScheme(.dark)
                .foregroundColor(Ink.paper).tint(Ink.lime).buttonStyle(.plain)
        }
    }
}

@MainActor
final class OrientationDelegate: NSObject, UIApplicationDelegate, ObservableObject {
    private var mask: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        mask
    }

    func setBrowserVisible(_ visible: Bool) {
        mask = visible ? .allButUpsideDown : .portrait
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            guard let root = scene.keyWindow?.rootViewController else { continue }
            root.setNeedsUpdateOfSupportedInterfaceOrientations()
            root.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
        }
    }
}

struct BootReceiver: View {
    @StateObject private var startup = makeStartup()

    @MainActor private static func makeStartup() -> StartupViewModel {
        #if DEBUG
        if let slot = ProcessInfo.processInfo.environment["RECEIVER_TEST_SLOT"] {
            return StartupViewModel(store: EntryStore(key: "savedEntry." + slot), client: GameTestEntry(), parameters: SystemParameters.current)
        }
        #endif
        return StartupViewModel(store: EntryStore(), client: EntryClient(), parameters: SystemParameters.current)
    }

    var body: some View {
        switch startup.route {
        case .loading: StartupView().task { await startup.start() }
        case .game: GameReceiver()
        case .content(let address):
            BrowserScreen(address: address, remembersLocation: true, close: startup.openGame)
        }
    }
}

#if DEBUG
private struct GameTestEntry: EntryFetching {
    func fetch(_ parameters: EntryParameters) async throws -> SavedEntry? { nil }
}
#endif

private struct GameReceiver: View {
    @State private var model: ReceiverModel?
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let model {
                ReceiverRoot(model: model)
            } else if let error {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeading(eyebrow: "Receiver offline", title: "Read error")
                    Text(error).foregroundColor(Ink.dim)
                    PrimaryAction(title: "Retry connection") { self.error = nil; attempt += 1 }
                }.padding(24).frame(maxHeight: .infinity).background(Ink.base)
            } else { StartupView() }
        }.task(id: attempt) {
            guard model == nil else { return }
            do {
                let manifest = Bundle.main.object(forInfoDictionaryKey: "LSStoryManifest") as? String ?? "orison"
                let story = try Story.load(manifest: manifest)
                var slot = "player"
                #if DEBUG
                if let scope = ProcessInfo.processInfo.environment["RECEIVER_TEST_SLOT"] { slot = scope }
                #endif
                let receiver = try ReceiverModel(story: story, store: Storage.open(storyID: story.manifest.id, namespace: slot))
                try await Task.sleep(nanoseconds: 1_050_000_000)
                model = receiver
            } catch is CancellationError {
                return
            } catch { self.error = error.localizedDescription }
        }
    }
}
