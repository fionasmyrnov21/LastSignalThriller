import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: ReceiverModel
    @State private var confirmRestart = false
    var body: some View {
        VStack(spacing: 0) {
            BackBar(label: "Receiver controls")
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ScreenHeading(eyebrow: "Configuration", title: "Settings")
                    SectionLine(left: "Transmission", right: "Playback")
                    setting("Fast delivery", "Receive messages and reconnect almost instantly.", "forward.end", \.fast)
                    SectionLine(left: "Feedback", right: "Device")
                    VStack(spacing: 0) {
                        setting("Sound effects", "Receiver tones and carrier interference.", "speaker.wave.2", \.sound)
                        setting("Haptics", "Tactile pulses for incoming signals.", "waveform.path", \.haptics)
                    }
                    SectionLine(left: "Local progress", right: "Autosave")
                    VStack(alignment: .leading, spacing: 11) {
                        HStack { Image(systemName: "internaldrive"); Text("Stored on this iPhone").font(.headline) }.foregroundColor(Ink.lime)
                        Text("Starting again clears this conversation and its evidence. Recovered endings stay in your archive.").font(.subheadline).foregroundColor(Ink.dim)
                        Button { confirmRestart = true } label: {
                            HStack {
                                Image(systemName: "arrow.counterclockwise"); Text("Restart story").fontWeight(.semibold)
                                Spacer(); Image(systemName: "chevron.right").font(.caption)
                            }.padding(.vertical, 11).foregroundColor(Ink.warning).contentShape(Rectangle())
                        }.accessibilityIdentifier("restartStory")
                    }.padding(15).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
                }.padding(20)
            }
        }.background(Ink.base).toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Restart this story?", isPresented: $confirmRestart, titleVisibility: .visible) {
                Button("Erase conversation", role: .destructive) { model.restart() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Your current conversation and evidence will be erased. Archived endings will be kept.") }
    }

    private func setting(_ title: String, _ detail: String, _ symbol: String, _ key: WritableKeyPath<ReceiverSettings, Bool>) -> some View {
        Toggle(isOn: Binding(get: { model.save.settings[keyPath: key] }, set: { model.set(key, $0) })) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: symbol).frame(width: 19).padding(.top, 2).foregroundColor(Ink.lime)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    Text(detail).font(.footnote).foregroundColor(Ink.dim)
                }
            }
        }.tint(Ink.lime).padding(14).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
            .accessibilityIdentifier(title)
    }
}
