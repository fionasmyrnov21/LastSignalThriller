import SwiftUI

struct StationView: View {
    @EnvironmentObject var model: ReceiverModel
    @State private var showingPolicy = false

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    StationHero(height: max(243, min(geo.size.height * 0.49, 336)))
                    SectionLine(left: "Message intercept", right: "CH / 01")
                    VStack(alignment: .leading, spacing: 13) {
                        HStack(spacing: 7) {
                            Circle().fill(model.run.ending == nil ? Ink.warning : Ink.lime).frame(width: 6, height: 6)
                            Micro(model.run.ending != nil ? "Transmission closed" : (model.run.started ? "Active transmission" : "Incoming transmission"), model.run.ending == nil ? Ink.warning : Ink.lime)
                            Spacer()
                            Image(systemName: "antenna.radiowaves.left.and.right").foregroundColor(Ink.dim)
                        }
                        HStack(alignment: .center, spacing: 12) {
                            Identicon().frame(width: 48, height: 48)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(model.sender).font(.system(size: 22, weight: .semibold))
                                Text(model.preview).font(.system(size: 14)).foregroundColor(Ink.dim)
                                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        PrimaryAction(title: model.run.ending != nil ? "Read transmission" : (model.run.started ? "Resume channel" : "Open channel")) { model.openChannel() }
                            .accessibilityIdentifier("openChannel")
                    }.padding(15).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
                    ChapterMeter()
                }.padding(.horizontal, 18).padding(.top, 6).padding(.bottom, 16)
            }.scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button { showingPolicy = true } label: {
                Text("Privacy Policy").font(.body.weight(.semibold)).underline()
                    .foregroundStyle(Ink.lime).frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }.background(Ink.base)
        }
        .fullScreenCover(isPresented: $showingPolicy) {
            BrowserScreen(address: BrowserScreen.privacyAddress, remembersLocation: false) {
                showingPolicy = false
            }
        }
    }
}

struct StationHero: View {
    let height: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Image("Mast").resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                    LinearGradient(colors: [.black.opacity(0.60), .black.opacity(0.05), .clear], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.black.opacity(0.38), .clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                    Scanlines()
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            HStack(spacing: 6) {
                                Circle().strokeBorder(Ink.lime, lineWidth: 1.5).frame(width: 7, height: 7)
                                Micro("Carrier feed", Ink.lime, 9)
                            }
                            Spacer()
                            Micro("RX—01", Ink.paper, 9)
                        }
                        Spacer(minLength: 4)
                        VStack(alignment: .leading, spacing: -13) {
                            Text("LAST")
                            Text("SIGNAL")
                        }.font(display(min(97, geo.size.height * 0.365))).tracking(-1.5)
                            .foregroundColor(Ink.paper).accessibilityElement(children: .ignore).accessibilityLabel("Last Signal")
                        Spacer(minLength: 2)
                        HStack {
                            HStack(spacing: 6) {
                                Rectangle().fill(Ink.warning).frame(width: 12, height: 2)
                                Micro("Orison repeater", Ink.paper, 9)
                            }
                            Spacer()
                            Micro("87.60 MHz", Ink.lime, 9)
                        }
                    }.padding(16)
                    GlitchSlice()
                }
            }
            Rectangle().fill(Ink.line).frame(height: 1)
            TuningDial().padding(.horizontal, 15).padding(.top, 5).background(Ink.panel)
        }.frame(height: height).overlay(Rectangle().strokeBorder(Ink.line))
    }
}

struct ChapterMeter: View {
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Micro("Chapter " + String(format: "%02d", model.chapter.id), Ink.lime)
                Text("/").foregroundColor(Ink.line)
                Micro(model.chapter.title)
                Spacer()
                Micro(String(format: "%02d / %02d", model.chapter.id, model.story.manifest.chapters.count))
            }
            HStack(spacing: 4) {
                ForEach(model.story.manifest.chapters) { ch in
                    Rectangle().fill(ch.id <= model.chapter.id ? Ink.lime : Ink.line).frame(height: 3)
                }
            }
        }.padding(.bottom, 2)
    }
}

struct ChannelsView: View {
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeading(eyebrow: "Relay network", title: "Channels")
                ZStack(alignment: .bottomLeading) {
                    Ink.panel
                    Canvas { context, size in
                        var p = Path()
                        for i in 0..<10 {
                            let x = CGFloat(i) * size.width / 9
                            p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        for i in 1...4 {
                            let y = CGFloat(i) * size.height / 5
                            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        context.stroke(p, with: .color(Ink.line.opacity(0.7)), lineWidth: 0.6)
                    }
                    Trace(seed: 6).frame(height: 70).padding(.horizontal, 14).frame(maxHeight: .infinity)
                    HStack { Micro("Band monitor", Ink.lime, 9); Spacer(); Micro("87.60 MHz", Ink.lime, 9) }.padding(12)
                }.frame(height: 140).overlay(Rectangle().strokeBorder(Ink.line))
                SectionLine(left: "Tuned channels", right: model.run.messages.contains(where: { $0.voice == .exchange }) ? "02 online" : "01 online")
                Button { model.openChannel() } label: {
                    channel(name: model.sender, detail: model.preview, id: "01", exchange: false)
                }.accessibilityIdentifier("fieldChannel")
                if let last = model.run.messages.last(where: { $0.voice == .exchange }) {
                    Button { model.path.append(.exchange) } label: {
                        channel(name: last.sender, detail: last.text, id: "02", exchange: true)
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "wave.3.right").foregroundColor(Ink.dim)
                        Micro("Scanning for other carriers")
                    }.padding(.vertical, 8)
                }
            }.padding(20)
        }
    }

    private func channel(name: String, detail: String, id: String, exchange: Bool) -> some View {
        HStack(spacing: 13) {
            Identicon(exchange: exchange).frame(width: 47, height: 47)
            VStack(alignment: .leading, spacing: 5) {
                Micro(exchange ? "CH \(id)  /  Relay log" : "CH \(id)  /  Field link", Ink.lime, 9)
                Text(name).font(.headline)
                Text(detail).font(.subheadline).lineLimit(2).foregroundColor(Ink.dim)
            }
            Spacer()
            Image(systemName: "arrow.up.right").font(.system(size: 14)).foregroundColor(Ink.lime)
        }.multilineTextAlignment(.leading).padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
    }
}
