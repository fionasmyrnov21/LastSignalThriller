import SwiftUI

struct SignalPrint: View {
    let seed: Int
    var color = Ink.lime
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width, size.height) * 0.43
            for line in 0..<18 {
                var curve = Path()
                for i in 0...220 {
                    let a = Double(i) / 220 * 2 * Double.pi
                    let t = Double(line) / 17
                    let r = scale * (0.42 + 0.45*t) * (1 + 0.23*sin(a * Double(2+seed%4) + t*3) + 0.13*cos(a*3 - t*3.1 + Double(seed)))
                    let point = CGPoint(x: size.width/2 + r*cos(a), y: size.height/2 + r*sin(a)*0.91)
                    if i == 0 { curve.move(to: point) } else { curve.addLine(to: point) }
                }
                curve.closeSubpath()
                ctx.stroke(curve, with: .color(color.opacity(0.56 + 0.4*Double(line%3)/2)), lineWidth: max(0.55,size.height/240))
            }
        }.accessibilityHidden(true)
    }
}

struct ArchiveView: View {
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeading(eyebrow: "Terminal records", title: "Archive")
                HStack(spacing: 15) {
                    SignalPrint(seed: 3).frame(width: 76, height: 76)
                    VStack(alignment: .leading, spacing: 5) {
                        Micro("Recovered endings", Ink.lime)
                        Text(String(format: "%02d / %02d", model.save.archive.count, model.story.manifest.endings.count)).font(display(40))
                    }
                    Spacer()
                }.padding(12).background(Ink.panel).overlay(Rectangle().strokeBorder(Ink.line))
                SectionLine(left: "Outcome index", right: "All runs")
                VStack(spacing: 0) {
                    ForEach(Array(model.story.manifest.endings.enumerated()), id: \.element.id) { index, end in
                        if model.save.archive.contains(end.id) {
                            Button { model.path.append(.ending(end.id)) } label: {
                                record(end, index, open: true)
                            }
                        } else { record(end, index, open: false) }
                        Divider().overlay(Ink.line)
                    }
                }
            }.padding(20)
        }
    }

    private func record(_ ending: Ending, _ index: Int, open: Bool) -> some View {
        HStack(spacing: 16) {
            Micro(String(format: "%02d", index+1), open ? Ink.lime : Ink.dim)
            VStack(alignment: .leading, spacing: 5) {
                Micro(open ? ending.type : "Encrypted", open ? Ink.lime : Ink.dim, 8)
                Text(open ? ending.title : "Unrecovered signal").font(.system(size: 17, weight: .medium)).foregroundColor(open ? Ink.paper : Ink.dim)
            }
            Spacer()
            Image(systemName: open ? "arrow.up.right" : "lock").font(.system(size: 13)).foregroundColor(open ? Ink.lime : Ink.dim)
        }.padding(.vertical, 11).contentShape(Rectangle())
    }
}

struct EndingView: View {
    let ending: Ending
    @EnvironmentObject var model: ReceiverModel
    var seed: Int { (model.story.manifest.endings.firstIndex { $0.id == ending.id } ?? 0) + 1 }
    var body: some View {
        VStack(spacing: 0) {
            BackBar(label: "Recovered ending")
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ZStack {
                        Ink.panel
                        SignalPrint(seed: seed, color: ending.type == "Loss" ? Ink.warning : Ink.lime).padding(22)
                        VStack {
                            HStack { Micro("Signal imprint"); Spacer(); Micro(String(format: "No. %02d", seed)) }
                            Spacer()
                            HStack { Micro("87.60 MHz"); Spacer(); Micro(ending.type, Ink.lime) }
                        }.padding(12)
                    }.frame(height: 255).overlay(Rectangle().strokeBorder(Ink.line))
                    ScreenHeading(eyebrow: "Transmission complete", title: ending.title)
                    Text(ending.summary).font(.body).lineSpacing(4)
                    SectionLine(left: "Permanent archive", right: "Filed")
                    PrimaryAction(title: "Open archive", icon: "archivebox") { model.path.removeAll(); model.tab = .archive }
                }.padding(20)
            }
        }.background(Ink.base).toolbar(.hidden, for: .navigationBar)
    }
}
