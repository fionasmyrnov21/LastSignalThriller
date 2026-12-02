import SwiftUI

struct ReceiverRoot: View {
    @ObservedObject var model: ReceiverModel
    @Environment(\.scenePhase) var phase
    var body: some View {
        NavigationStack(path: $model.path) {
            VStack(spacing: 0) {
                BrandBar()
                Group {
                    switch model.tab {
                    case .station: StationView()
                    case .channels: ChannelsView()
                    case .evidence: EvidenceView()
                    case .archive: ArchiveView()
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                VStack(spacing: 0) {
                    Divider().overlay(Ink.line)
                    HStack(spacing: 0) {
                        ForEach(StationTab.allCases, id: \.self) { tab in
                            let selected = model.tab == tab
                            Button { model.tab = tab } label: {
                                VStack(spacing: 5) {
                                    Rectangle().fill(selected ? Ink.lime : .clear).frame(width: 21, height: 2)
                                    Image(systemName: tab.icon).font(.system(size: 17, weight: selected ? .semibold : .regular)).frame(height: 22)
                                    Text(tab.rawValue).font(.system(size: 10, weight: selected ? .semibold : .regular))
                                }.padding(.bottom, 1).frame(maxWidth: .infinity)
                                    .foregroundColor(selected ? Ink.lime : Ink.dim)
                            }.accessibilityLabel(tab.rawValue).accessibilityAddTraits(selected ? .isSelected : [])
                                .accessibilityIdentifier("tab" + tab.rawValue)
                        }
                    }.frame(minHeight: 55)
                }.background(Ink.base)
            }.background(Ink.base)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Screen.self) { screen in
                    switch screen {
                    case .chat: ChatView(exchange: false)
                    case .exchange: ChatView(exchange: true)
                    case .settings: SettingsView()
                    case .clue(let id): if let clue = model.story.clue(id) { ClueDetail(clue: clue) }
                    case .ending(let id): if let ending = model.story.ending(id) { EndingView(ending: ending) }
                    }
                }
        }.environmentObject(model)
            .onAppear { model.setActive(phase == .active) }
            .onChange(of: phase) { model.setActive($0 == .active) }
            .alert("Progress could not be saved", isPresented: Binding(get: { model.saveError != nil }, set: { if !$0 { model.saveError = nil } })) {
                Button("Retry") { model.persist() }
            } message: { Text(model.saveError ?? "") }
    }
}

struct StartupView: View {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var live = false
    var body: some View {
        ZStack {
            Ink.base.ignoresSafeArea()
            VStack(spacing: 23) {
                WaveMark().scaleEffect(2.2).frame(height: 65)
                Text("LAST SIGNAL").font(display(66))
                Trace(seed: 2).frame(width: 140, height: 22).scaleEffect(x: live ? 1 : 0.1, y: 1)
                Micro("Acquiring carrier", Ink.lime)
            }
            GlitchSlice()
        }.onAppear { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.9)) { live = true } }
    }
}
