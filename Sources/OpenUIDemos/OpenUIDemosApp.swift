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

    var body: some View {
        NavigationSplitView {
            List(Demo.allCases, selection: $selection) { item in
                Label(item.rawValue, systemImage: item.symbol)
                    .tag(item)
            }
            .navigationTitle("OpenUI Demos")
            .navigationSplitViewColumnWidth(min: 160, ideal: 188)
        } detail: {
            let demo = selection ?? .sales
            DemoPage(demo: demo)
                .id(demo)
                .navigationTitle(demo.rawValue)
        }
    }
}

private struct DemoPage: View {
    let demo: Demo

    @State private var session: OpenUISession?
    @State private var isEdited = false
    @State private var showsSource = false
    @State private var lastPatch: String?
    @State private var editError = false
    @State private var replayID: UUID?
    @State private var followUp: FollowUp?

    private struct FollowUp {
        var draft: String
        let reply: String
        var submitted = false
    }
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session {
                    if demo == .atoms {
                        DesignAtomsView(session: session)
                    } else {
                        OpenUIProgramView(session, onAction: handle)
                    }
                    if showsSource {
                        if let lastPatch { codeSection("Last patch", source: lastPatch) }
                        codeSection("Current OpenUI program", source: session.source)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 1040)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .safeAreaInset(edge: .bottom) {
            if let item = Binding($followUp) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Offline demo").font(.caption).foregroundStyle(.secondary)
                        if item.wrappedValue.submitted {
                            Text(item.wrappedValue.draft).fontWeight(.medium).lineLimit(2)
                            Text(item.wrappedValue.reply).textSelection(.enabled)
                        } else {
                            TextField("Follow-up draft", text: item.draft)
                                .textFieldStyle(.roundedBorder)
                                .onSubmit { submitFollowUp() }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !item.wrappedValue.submitted {
                        Button("Submit") { submitFollowUp() }
                            .openUIControlStyle(prominent: true)
                            .disabled(trimmedDraft.isEmpty)
                    }
                    Button("Dismiss") { followUp = nil }
                        .openUIControlStyle()
                        .keyboardShortcut(.cancelAction)
                }
                .padding(14)
                .background(.bar)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(isEdited ? "Undo" : "Edit layout",
                       systemImage: isEdited ? "arrow.uturn.backward" : "rectangle.badge.plus",
                       action: applyEdit)
                    .labelStyle(.titleAndIcon)
                    .accessibilityLabel(isEdited ? "Undo layout edit" : demo.scenario.editTitle)
                    .help(isEdited ? "Undo layout edit" : demo.scenario.editTitle)
                    .disabled(session == nil || session?.isStreaming == true)
            }

            ToolbarItemGroup(placement: .automatic) {
                Button("Replay", systemImage: "play", action: startReplay)
                    .labelStyle(.titleAndIcon)
                    .help("Replay stream")
                    .disabled(session == nil || session?.isStreaming == true)

                Toggle("Show OpenUI source", systemImage: "chevron.left.forwardslash.chevron.right", isOn: $showsSource)
                    .help("Show the OpenUI program and last patch below the demo")
            }
        }
        .alert("The layout edit could not be applied", isPresented: $editError) {
            Button("OK", role: .cancel) {}
        }
        .task {
            guard session == nil else { return }
            let scenario = demo.scenario
            session = OpenUISession(scenario.program, tools: scenario.makeTools())
        }
        .task(id: replayID) {
            guard replayID != nil, let session else { return }
            var source = ""
            for line in demo.scenario.program.split(separator: "\n", omittingEmptySubsequences: false) {
                do { try await Task.sleep(for: .milliseconds(65)) }
                catch { return }
                source += line + "\n"
                session.updateProgram(source, isStreaming: true)
            }
            session.updateProgram(source, isStreaming: false)
        }
    }

    private func codeSection(_ title: String, source: String) -> some View {
        GroupBox(title) {
            ScrollView(.horizontal) {
                Text(verbatim: source)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func startReplay() {
        guard let session else { return }
        session.replaceProgram("", isStreaming: true)
        isEdited = false
        lastPatch = nil
        followUp = nil
        replayID = UUID()
    }

    private func applyEdit() {
        guard let session else { return }
        let scenario = demo.scenario
        let patch = isEdited ? scenario.undoPatch : scenario.patch
        guard session.applyPatch(patch) else {
            editError = true
            return
        }
        lastPatch = patch
        isEdited.toggle()
    }

    private var trimmedDraft: String {
        followUp?.draft.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private func submitFollowUp() {
        guard !trimmedDraft.isEmpty else { return }
        followUp?.submitted = true
    }

    private func handle(_ action: OpenUIAction) {
        switch action {
        case .followUp(let message, _, let context):
            followUp = FollowUp(draft: message, reply: context?.text ?? "No sample reply available.")
        case .openURL(let url): openURL(url)
        }
    }
}
