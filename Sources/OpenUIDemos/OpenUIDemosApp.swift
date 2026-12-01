import OpenUI
import SwiftUI

@main
struct OpenUIDemosApp: App {
    var body: some Scene {
        WindowGroup("OpenUI Demos") {
            DemoGallery()
                .frame(minWidth: 580, minHeight: 460)
        }
        .defaultSize(width: 1040, height: 800)
    }
}

private struct DemoGallery: View {
    @State private var selection: Demo? = .sales
    @State private var response = Demo.sales.program
    @State private var isStreaming = false
    @State private var replayID = UUID()
    @State private var draft = ""
    @Environment(\.openURL) private var openURL

    private var demo: Demo { selection ?? .sales }

    var body: some View {
        NavigationSplitView {
            List(Demo.allCases, selection: $selection) { item in
                Label(item.rawValue, systemImage: item.symbol)
                    .tag(item)
            }
            .navigationTitle("OpenUI Demos")
            .navigationSplitViewColumnWidth(min: 160, ideal: 188)
        } detail: {
            ScrollView {
                Group {
                    if demo == .tickets {
                        TicketDemo()
                    } else {
                        OpenUIResponseView(response, format: .program, isStreaming: isStreaming, onAction: handle)
                            .id(demo)
                    }
                }
                .padding(24)
                .frame(maxWidth: 1040)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(demo.rawValue)
            .safeAreaInset(edge: .bottom) {
                if !draft.isEmpty {
                    TextField("Follow-up draft", text: $draft)
                        .textFieldStyle(.roundedBorder)
                        .padding(14)
                        .background(.bar)
                }
            }
            .toolbar {
                if demo != .tickets {
                    Button("Replay stream", systemImage: "play.circle") {
                        response = ""
                        isStreaming = true
                        replayID = UUID()
                    }
                    .disabled(isStreaming)
                }
            }
            .tint(demo.tint)
        }
        .onChange(of: selection) {
            response = demo.program
            isStreaming = false
            draft = ""
            replayID = UUID()
        }
        .task(id: replayID) {
            guard isStreaming else { return }
            for line in demo.program.split(separator: "\n", omittingEmptySubsequences: false) {
                do { try await Task.sleep(for: .milliseconds(120)) }
                catch { return }
                response.append(contentsOf: line)
                response.append("\n")
            }
            isStreaming = false
        }
    }

    private func handle(_ action: OpenUIAction) {
        switch action {
        case .followUp(let message, _, _):
            draft = message
        case .openURL(let url):
            openURL(url)
        }
    }
}
