import SwiftUI

enum Ink {
    static let base = Color(red: 0.037, green: 0.045, blue: 0.040)
    static let panel = Color(red: 0.075, green: 0.086, blue: 0.074)
    static let lifted = Color(red: 0.11, green: 0.13, blue: 0.105)
    static let line = Color(red: 0.19, green: 0.215, blue: 0.185)
    static let dim = Color(red: 0.57, green: 0.60, blue: 0.55)
    static let paper = Color(red: 0.91, green: 0.92, blue: 0.87)
    static let lime = Color(red: 0.72, green: 0.82, blue: 0.62)
    static let warning = Color(red: 0.94, green: 0.50, blue: 0.40)
}

func display(_ size: CGFloat) -> Font { .custom("DINCondensed-Bold", size: size, relativeTo: .title) }

struct Micro: View {
    let text: String
    var color: Color
    var size: CGFloat
    init(_ text: String, _ color: Color = Ink.dim, _ size: CGFloat = 10) {
        self.text = text
        self.color = color
        self.size = size
    }
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: size, weight: .semibold, design: .monospaced))
            .tracking(0.9).foregroundColor(color)
    }
}

struct WaveMark: View {
    var color = Ink.lime
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array([8, 15, 23, 30, 18, 11, 6].enumerated()), id: \.offset) { _, h in
                Rectangle().fill(color).frame(width: 2.8, height: CGFloat(h))
            }
        }.accessibilityHidden(true)
    }
}

struct CircleControl: View {
    let icon: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium))
                .frame(width: 42, height: 42).background(Ink.panel)
                .clipShape(Circle()).overlay(Circle().strokeBorder(Ink.line, lineWidth: 1))
        }.foregroundColor(Ink.paper).accessibilityLabel(label)
    }
}

struct BrandBar: View {
    @EnvironmentObject var model: ReceiverModel
    var body: some View {
        HStack(spacing: 11) {
            WaveMark()
            Text("RELAY").font(.system(size: 17, weight: .black)).tracking(1.6)
            Rectangle().fill(Ink.line).frame(width: 1, height: 14)
            Micro("Messenger", Ink.dim, 9)
            Spacer()
            CircleControl(icon: "slider.horizontal.3", label: "Settings") { model.path.append(.settings) }
        }.padding(.horizontal, 20).padding(.vertical, 8)
    }
}

struct BackBar: View {
    @Environment(\.dismiss) var dismiss
    let label: String
    var body: some View {
        HStack {
            CircleControl(icon: "chevron.left", label: "Back") { dismiss() }
            Spacer()
            Micro(label)
            Spacer()
            WaveMark().scaleEffect(0.65).frame(width: 42)
        }.padding(.horizontal, 18).padding(.vertical, 8)
    }
}

struct SectionLine: View {
    let left: String
    let right: String
    var tint = Ink.dim
    var body: some View {
        HStack(spacing: 10) {
            Micro(left, tint)
            Rectangle().fill(Ink.line).frame(height: 1)
            Micro(right, Ink.dim, 9)
        }
    }
}

struct PrimaryAction: View {
    let title: String
    var icon: String = "arrow.up.right"
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 16, weight: .bold))
                Spacer()
                Image(systemName: icon).font(.system(size: 16, weight: .bold))
            }.padding(.horizontal, 17).frame(minHeight: 49)
                .frame(maxWidth: .infinity).foregroundColor(Ink.base).background(Ink.lime)
        }.buttonStyle(.plain)
    }
}

struct Trace: View {
    var seed = 1
    var tint = Ink.lime
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let n = max(2, Int(size.width / 3.4))
            for i in 0..<n {
                let x = Double(i) / Double(n)
                let v = abs(sin(Double(i * 19 + seed) * 2.7) * cos(Double(i + seed) * 0.36))
                let envelope = 0.12 + 0.88 * pow(abs(sin(x * 8.6 + Double(seed))), 2)
                let h = max(1.5, size.height * envelope * (0.12 + 0.88 * v))
                path.move(to: CGPoint(x: x * size.width, y: (size.height - h) / 2))
                path.addLine(to: CGPoint(x: x * size.width, y: (size.height + h) / 2))
            }
            context.stroke(path, with: .color(tint), lineWidth: 1.8)
        }.accessibilityHidden(true)
    }
}

struct Identicon: View {
    var exchange = false
    var body: some View {
        Canvas { context, size in
            let cell = size.width / 9
            let dots = exchange ? [[2,3,4,5,6],[1,7],[1,3,4,5,7],[1,3,5,7],[1,3,4,5,7],[1,7],[2,3,4,5,6]] : [[2,3,5,6],[1,2,4,6,7],[1,3,4,5,7],[2,3,5,6],[1,2,6,7],[2,4,6],[3,4,5]]
            for (row, columns) in dots.enumerated() {
                for col in columns {
                    context.fill(Path(CGRect(x: CGFloat(col)*cell, y: CGFloat(row+1)*cell, width: cell-0.8, height: cell-0.8)), with: .color(exchange ? Ink.warning : Ink.lime))
                }
            }
        }.padding(4).background(Ink.lifted).overlay(Rectangle().strokeBorder(Ink.line))
            .accessibilityHidden(true)
    }
}

struct Scanlines: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for y in stride(from: 0.0, to: size.height, by: 3.5) {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(.black.opacity(0.22)), lineWidth: 0.6)
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct TuningDial: View {
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    for i in 0...80 {
                        let x = Double(i) / 80 * size.width
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: i % 10 == 0 ? 13 : (i % 5 == 0 ? 9 : 5)))
                        context.stroke(p, with: .color(Ink.lime.opacity(i % 5 == 0 ? 0.9 : 0.48)), lineWidth: 1)
                    }
                }
                ForEach(0..<5) { i in
                    Micro(["87.2","87.4","87.6","87.8","88.0"][i], i == 2 ? Ink.lime : Ink.dim, 8)
                        .position(x: max(12, min(width-12, CGFloat(i) * width/4)), y: 23)
                }
                Rectangle().fill(Ink.warning).frame(width: 2, height: 17).position(x: width/2, y: 5)
            }
        }.frame(height: 33).accessibilityLabel("Tuned to 87.6 megahertz")
    }
}

struct ScreenHeading: View {
    let eyebrow: String
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Rectangle().fill(Ink.lime).frame(width: 14, height: 2)
                Micro(eyebrow, Ink.lime)
            }
            Text(title).font(display(62)).tracking(-1.5).foregroundColor(Ink.paper)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GlitchSlice: View {
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        if !reduced {
            TimelineView(.periodic(from: .now, by: 0.17)) { timeline in
                GeometryReader { geo in
                    let tick = Int(timeline.date.timeIntervalSinceReferenceDate * 5)
                    if tick % 37 == 0 || tick % 37 == 2 {
                        Rectangle().fill(.white.opacity(0.12)).frame(height: tick.isMultiple(of: 2) ? 2 : 5)
                            .offset(y: geo.size.height * (tick.isMultiple(of: 2) ? 0.62 : 0.39))
                    }
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
