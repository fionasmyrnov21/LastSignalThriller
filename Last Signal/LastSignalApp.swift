import SwiftUI

@main
struct LastSignalApp: App {
    var body: some Scene {
        WindowGroup {
            BootReceiver().preferredColorScheme(.dark)
                .foregroundColor(Ink.paper).tint(Ink.lime).buttonStyle(.plain)
        }
    }
}

struct BootReceiver: View {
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
