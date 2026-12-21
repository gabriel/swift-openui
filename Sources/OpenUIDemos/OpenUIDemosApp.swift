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
        #if os(macOS)
        .commands { TicketCommands() }
        #endif
    }
}

private struct DemoGallery: View {
    @State private var selection: Demo? = .language
    @State private var showsSource = false

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(Demo.Category.allCases, id: \.self) { category in
                    Section(category.rawValue) {
                        ForEach(Demo.allCases.filter { $0.category == category }) { item in
                            Label(item.rawValue, systemImage: item.symbol)
                                .tag(item)
                        }
                    }
                }
            }
            .navigationTitle("OpenUI Demos")
            .navigationSplitViewColumnWidth(min: 160, ideal: 188)
        } detail: {
            let demo = selection ?? .language
            DemoPage(demo: demo, showsSource: $showsSource)
                .id(demo)
                .navigationTitle(demo.rawValue)
        }
    }
}

private struct DemoPage: View {
    let demo: Demo
    @Binding var showsSource: Bool

    @State private var session: OpenUISession?
    @State private var isEdited = false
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
        GeometryReader { geometry in
            page
                .environment(\.openUITableMinHeight, tableHeight(in: geometry.size.height))
        }
        .modifier(TicketSearch(session: demo == .tickets ? session : nil))
        .inspector(isPresented: $showsSource) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let lastPatch { codeSection("Last patch", source: lastPatch) }
                    if let session { codeSection("OpenUI program", source: session.source) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .inspectorColumnWidth(min: 260, ideal: 360, max: 640)
        }
    }

    private func tableHeight(in height: CGFloat) -> CGFloat {
        switch demo {
        case .tickets: max(200, min(height - 280, 380))
        case .trip: max(140, min(height - 380, 260))
        default: 0
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let session {
                    if demo == .notifications {
                        NotificationsView(session: session)
                    } else {
                        OpenUIProgramView(session, onAction: handle)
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
                    .labelStyle(.iconOnly)
                    .accessibilityLabel(isEdited ? "Undo layout edit" : demo.scenario.editTitle)
                    .help(isEdited ? "Undo layout edit" : demo.scenario.editTitle)
                    .disabled(session == nil || session?.isStreaming == true)
            }

            ToolbarItemGroup(placement: .automatic) {
                Button("Replay", systemImage: "play", action: startReplay)
                    .labelStyle(.iconOnly)
                    .help("Replay stream")
                    .disabled(session == nil || session?.isStreaming == true)

                Toggle("Show OpenUI source", systemImage: "chevron.left.forwardslash.chevron.right", isOn: $showsSource)
                    .labelStyle(.iconOnly)
                    .help(showsSource ? "Hide OpenUI source" : "Show OpenUI source")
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
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(verbatim: source)
                .font(.system(.callout, design: .monospaced))
                .textSelection(.enabled)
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

#if os(macOS)
private extension FocusedValues {
    @Entry var findTicket: FocusState<Bool>.Binding?
}

private struct TicketCommands: Commands {
    @FocusedValue(\.findTicket) private var findTicket

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Button("Find Tickets…") { findTicket?.wrappedValue = true }
                .keyboardShortcut("f")
                .disabled(findTicket == nil)
        }
    }
}
#endif

private struct TicketSearch: ViewModifier {
    let session: OpenUISession?
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        if let session {
            let search = Binding<String>(
                get: { session.value(for: "$search").text ?? "" },
                set: { if !session.isStreaming { session.setValue(.string($0), for: "$search") } }
            )
            content
                .environment(\.openUITableSearch, search.wrappedValue)
                .searchable(text: search, placement: .toolbar, prompt: "Search by title")
                #if os(macOS)
                .searchFocused($focused)
                .focusedSceneValue(\.findTicket, $focused)
                #endif
        } else {
            content
        }
    }
}
