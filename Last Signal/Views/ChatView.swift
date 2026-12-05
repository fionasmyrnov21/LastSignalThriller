import SwiftUI

struct ChatView: View {
    @EnvironmentObject var model: ReceiverModel
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    let exchange: Bool
    @State private var showDetails = false

    private var messages: [Transmission] {
        exchange ? model.run.messages.filter { $0.voice == .exchange } : model.run.messages
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                CircleControl(icon: "chevron.left", label: "Back") { dismiss() }
                Identicon(exchange: exchange).frame(width: 37, height: 37)
                VStack(alignment: .leading, spacing: 3) {
                    Text(exchange ? model.story.manifest.contact.relay : model.sender).font(.system(size: 17, weight: .semibold))
                    HStack(spacing: 5) {
                        Circle().fill(model.run.disconnected ? Ink.warning : Ink.lime).frame(width: 5, height: 5)
                        Micro(exchange ? "Relay log" : model.run.disconnected ? "Carrier lost" : model.run.ending != nil ? "Line closed" : "Field link", model.run.disconnected ? Ink.warning : Ink.lime, 8)
                    }
                }
                Spacer()
                CircleControl(icon: "info", label: "Channel details") { showDetails = true }
            }.padding(.horizontal, 15).padding(.vertical, 8)
            Divider().overlay(Ink.line)
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                            if index == 0 || messages[index-1].chapter != message.chapter,
                               let ch = model.story.manifest.chapters.first(where: { $0.id == message.chapter }) {
                                ChapterStamp(chapter: ch)
                            }
                            MessageBubble(message: message)
                                .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : 5)))
                        }
                        if !exchange && !model.run.pending.isEmpty {
                            HStack(spacing: 7) {
                                if model.run.disconnected {
                                    Image(systemName: "antenna.radiowaves.left.and.right.slash").foregroundColor(Ink.warning)
                                    Micro("Reacquiring carrier", Ink.warning)
                                } else {
                                    TypingDots()
                                    Micro("Receiving", Ink.dim, 9)
                                }
                            }.padding(.vertical, 4)
                        }
                        Color.clear.frame(height: 1).id("tail")
                    }.padding(.horizontal, 18).padding(.vertical, 16)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.run.messages.count)
                }.onAppear {
                    DispatchQueue.main.async { if !messages.isEmpty { reader.scrollTo("tail", anchor: .bottom) } }
                }.onChange(of: model.run.messages.count) { _ in
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { reader.scrollTo("tail", anchor: .bottom) }
                }.onChange(of: model.choices.count) { _ in
                    DispatchQueue.main.async { reader.scrollTo("tail", anchor: .bottom) }
                }
            }
            if !exchange {
                responseTray
            } else {
                SectionLine(left: "Read-only relay log", right: "CH / 02").padding(18)
            }
        }.background(Ink.base).toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showDetails) {
            VStack(alignment: .leading, spacing: 20) {
                SectionLine(left: "Channel details", right: exchange ? "02" : "01")
                Text(exchange ? model.story.manifest.contact.relay : model.sender).font(display(40))
                Text(exchange ? "Archived transmissions from the municipal switchboard. Replies travel through the field link." : "A two-way connection to the Orison waterfront. Incoming files are saved in Evidence.")
                    .foregroundColor(Ink.dim)
                ChapterMeter()
                PrimaryAction(title: "Return to channel", icon: "arrow.turn.down.left") { showDetails = false }
            }.padding(24).frame(maxHeight: .infinity).background(Ink.base).presentationDetents([.medium])
        }
    }

    private var responseTray: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let end = model.run.ending {
                SectionLine(left: "Transmission complete", right: "Filed")
                PrimaryAction(title: "View recovered ending") { model.path.append(.ending(end)) }
            } else if model.choices.isEmpty {
                HStack { Micro("Receiver open"); Spacer(); Trace().frame(width: 55, height: 15) }
                    .padding(.vertical, 6)
            } else {
                HStack {
                    Image(systemName: "arrow.turn.up.left").font(.caption2).foregroundColor(Ink.lime)
                    Micro("Your reply", Ink.lime)
                    Spacer()
                    Micro(String(format: "%02d options", model.choices.count), Ink.dim, 9)
                }.padding(.bottom, 3)
                ForEach(Array(model.choices.enumerated()), id: \.element.id) { i, choice in
                    Button { model.choose(choice.id) } label: {
                        HStack(spacing: 12) {
                            Micro(String(format: "%02d", i+1), Ink.lime, 10)
                            Rectangle().fill(Ink.line).frame(width: 1, height: 16)
                            Text(choice.text).font(.system(size: 15, weight: .medium)).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.system(size: 11)).foregroundColor(Ink.dim)
                        }.padding(.horizontal, 13).padding(.vertical, 11).frame(minHeight: 44)
                            .background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
                    }.accessibilityIdentifier("reply" + String(i))
                }
            }
        }.padding(.horizontal, 17).padding(.top, 14).padding(.bottom, 9)
            .background(Ink.base).overlay(alignment: .top) { Rectangle().fill(Ink.line).frame(height: 1) }
    }
}

struct ChapterStamp: View {
    let chapter: Chapter
    var body: some View {
        HStack(spacing: 12) {
            Text(String(format: "%02d", chapter.id)).font(display(43)).foregroundColor(Ink.lime)
            Rectangle().fill(Ink.line).frame(width: 1, height: 29)
            VStack(alignment: .leading, spacing: 2) {
                Micro("Chapter / " + chapter.location, Ink.dim, 8)
                Text(chapter.title).font(.system(size: 18, weight: .semibold))
            }
            Spacer()
            Image(systemName: "waveform.path").foregroundColor(Ink.dim)
        }.padding(13).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
    }
}

struct TypingDots: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.28)) { tick in
            HStack(spacing: 3) {
                ForEach(0..<3) { i in
                    Circle().fill(Ink.lime.opacity(reduceMotion || Int(tick.date.timeIntervalSinceReferenceDate / 0.28) % 3 == i ? 1 : 0.32))
                        .frame(width: 4, height: 4)
                }
            }
        }
    }
}

struct MessageBubble: View {
    @EnvironmentObject var model: ReceiverModel
    let message: Transmission
    var body: some View {
        if message.voice == .system {
            HStack { Spacer(); Micro(message.text, Ink.warning, 9); Spacer() }.padding(.vertical, 6)
        } else {
            let mine = message.voice == .player
            HStack {
                if mine { Spacer(minLength: 40) }
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Micro(message.sender, mine ? Ink.lime : (message.voice == .exchange ? Ink.warning : Ink.dim), 8)
                        Text(message.date, style: .time).font(.system(size: 9, design: .monospaced)).foregroundColor(Ink.dim)
                    }
                    Text(message.text).font(.body).foregroundColor(Ink.paper).fixedSize(horizontal: false, vertical: true)
                    if let id = message.clue, let clue = model.story.clue(id) {
                        Button { model.path.append(.clue(id)) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                EvidenceArt(clue: clue).frame(height: 94).clipped()
                                HStack { Micro(clue.title, Ink.lime, 8); Spacer(); Image(systemName: "arrow.up.right").font(.caption2) }
                                    .padding(8).background(Ink.base)
                            }.overlay(Rectangle().strokeBorder(Ink.line))
                        }.accessibilityLabel("Open " + clue.title)
                    }
                }.padding(12)
                    .background(mine ? Ink.lifted : Ink.panel)
                    .overlay(alignment: .leading) { Rectangle().fill(mine ? Ink.lime : (message.voice == .exchange ? Ink.warning : Ink.line)).frame(width: 2) }
                if !mine { Spacer(minLength: 29) }
            }
        }
    }
}
