import SwiftUI

struct EvidenceArt: View {
    let clue: Clue
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Ink.lifted
                switch clue.kind {
                case .image:
                    Image(clue.payload).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped()
                    Scanlines()
                case .location:
                    SurveyMap()
                case .audio:
                    VStack(spacing: 8) {
                        Trace(seed: Int(clue.code) ?? 1).frame(height: geo.size.height * 0.43)
                        HStack { Micro("1", Ink.lime, 8); Rectangle().fill(Ink.lime.opacity(0.35)).frame(height: 1); Micro("2", Ink.lime, 8) }
                    }.padding(16)
                case .document:
                    VStack(alignment: .leading, spacing: 5) {
                        Micro("ORISON / MUNICIPAL", Ink.base, 8)
                        Rectangle().fill(Ink.base).frame(height: 1)
                        Text(clue.payload).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundColor(Ink.base)
                    }.padding(13).frame(width: max(130, geo.size.width * 0.74), alignment: .leading)
                        .background(Ink.lime.opacity(0.85)).rotationEffect(.degrees(-5))
                }
            }.clipped()
        }.accessibilityHidden(true)
    }
}

struct SurveyMap: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Ink.lifted))
            var grid = Path()
            for i in 0...12 {
                let x = w * CGFloat(i) / 12
                grid.move(to: CGPoint(x: x, y: 0)); grid.addLine(to: CGPoint(x: x, y: h))
                let y = h * CGFloat(i) / 10
                grid.move(to: CGPoint(x: 0, y: y)); grid.addLine(to: CGPoint(x: w, y: y))
            }
            context.stroke(grid, with: .color(Ink.lime.opacity(0.15)), lineWidth: 0.7)
            for i in -5...13 {
                var shoreline = Path()
                for j in 0...120 {
                    let t = Double(j) / 120
                    let x = w * (0.66 + 0.10 * sin(t*6) + 0.13 * cos(t*4.3 + Double(i)*0.07) + Double(i)*0.038 + 0.018*cos(t*22 + Double(i)*0.4))
                    let point = CGPoint(x: x, y: t*h)
                    if j == 0 { shoreline.move(to: point) } else { shoreline.addLine(to: point) }
                }
                context.stroke(shoreline, with: .color(Ink.lime.opacity(i == 0 ? 0.95 : 0.35)), lineWidth: i == 0 ? 1.8 : 1)
            }
            let x = w*0.49, y = h*0.58
            var cross = Path()
            cross.move(to: CGPoint(x: x-14, y: y)); cross.addLine(to: CGPoint(x: x+14, y: y))
            cross.move(to: CGPoint(x: x, y: y-14)); cross.addLine(to: CGPoint(x: x, y: y+14))
            context.stroke(cross, with: .color(Ink.warning), lineWidth: 1.25)
            context.stroke(Path(ellipseIn: CGRect(x: x-7, y: y-7, width: 14, height: 14)), with: .color(Ink.warning), lineWidth: 1.25)
        }
    }
}

struct EvidenceView: View {
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                ScreenHeading(eyebrow: "Signal intelligence", title: "Evidence")
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text(String(format: "%02d", model.run.clues.count)).font(display(58)).foregroundColor(Ink.lime)
                    Micro("/ " + String(format: "%02d files recovered", model.story.manifest.clues.count))
                    Spacer()
                    Image(systemName: "folder").font(.system(size: 27, weight: .light)).foregroundColor(Ink.lime)
                }.padding(.horizontal, 15).padding(.vertical, 8).background(Ink.panel)
                    .overlay(Rectangle().strokeBorder(Ink.line))
                SectionLine(left: "Field journal", right: "This run")
                if model.run.clues.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No files received").font(.headline)
                        Text("Photos, recordings and field notes appear here as your contact sends them.").foregroundColor(Ink.dim)
                        Button("Open field channel") { model.openChannel() }.foregroundColor(Ink.lime).padding(.vertical, 8)
                    }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 146), spacing: 11)], alignment: .leading, spacing: 12) {
                        ForEach(model.run.clues.compactMap(model.story.clue)) { clue in
                            Button { model.path.append(.clue(clue.id)) } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    ZStack(alignment: .topLeading) {
                                        EvidenceArt(clue: clue).frame(height: 88)
                                        Micro("EV / " + clue.code, Ink.paper, 8).padding(5).background(Ink.base.opacity(0.83)).padding(7)
                                    }
                                    VStack(alignment: .leading, spacing: 6) {
                                        Micro(clue.kind.label, Ink.lime, 8)
                                        HStack {
                                            Text(clue.title).font(.system(size: 15, weight: .semibold)).multilineTextAlignment(.leading)
                                            Spacer(minLength: 2)
                                            Image(systemName: "arrow.up.right").font(.system(size: 10))
                                        }
                                    }.padding(10)
                                }.background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
                            }.accessibilityIdentifier("clue-" + clue.id)
                        }
                    }
                }
            }.padding(20)
        }
    }
}

struct ClueDetail: View {
    let clue: Clue
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        VStack(spacing: 0) {
            BackBar(label: "Evidence file / " + clue.code)
            ScrollView {
                VStack(alignment: .leading, spacing: 21) {
                    ScreenHeading(eyebrow: clue.kind.label, title: clue.title)
                    EvidenceArt(clue: clue).frame(height: clue.kind == .image ? 285 : 207)
                        .overlay(Rectangle().strokeBorder(Ink.line))
                    if clue.kind == .audio {
                        VoicePlayback(audio: model.audio, clue: clue)
                    } else if clue.kind == .location || clue.kind == .document {
                        Text(clue.payload).font(.system(.subheadline, design: .monospaced)).foregroundColor(Ink.lime).textSelection(.enabled)
                    }
                    SectionLine(left: "Field notes", right: "EV / " + clue.code)
                    Text(clue.detail).font(.body).foregroundColor(Ink.paper).lineSpacing(4)
                    Divider().overlay(Ink.line)
                    HStack { Micro("Recovered"); Spacer(); Micro(String(format: "Chapter %02d", clue.chapter), Ink.lime) }
                }.padding(20)
            }
        }.background(Ink.base).toolbar(.hidden, for: .navigationBar)
            .onDisappear { model.audio.stop() }
    }
}

struct VoicePlayback: View {
    @ObservedObject var audio: ReceiverAudio
    let clue: Clue
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PrimaryAction(title: audio.playing == clue.id ? "Stop playback" : "Play voice record", icon: audio.playing == clue.id ? "stop.fill" : "play.fill") { audio.toggle(clue) }
            if let error = audio.playbackError { Text(error).font(.footnote).foregroundColor(Ink.warning) }
            Micro("Transcript")
            Text("“" + clue.payload + "”").font(.body.italic()).foregroundColor(Ink.dim)
        }
    }
}
