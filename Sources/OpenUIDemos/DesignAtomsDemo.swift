import FormsUI
import OpenUI
import SwiftUI
import SwiftUIRoutes
#if os(macOS)
import ToastUI
#endif

enum DesignAtomsDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, summary, preview, edit])
        $frequency = "Weekly"
        $mentions = true
        title = Heading("Project notifications")
        summary = Grid([Metric("Email digest", $frequency), Metric("Instant mentions", $mentions ? "On" : "Off")])
        preview = Card($frequency + " digest", [Heading("Studio launch"), TextContent("3 tasks completed · 2 files shared"), mention])
        mention = $mentions ? TextContent("Maya mentioned you in Design review.") : null
        edit = Button("Edit notifications", @OpenUrl("https://demo.example/notifications"))
        """,
        editTitle: "Show activity breakdown",
        patch: """
        root = Stack([title, summary, preview, activity, edit])
        activity = BarChart("Project activity", [["Tasks completed", 3], ["Files shared", 2], ["Mentions", 1]])
        """,
        undoPatch: """
        root = Stack([title, summary, preview, edit])
        activity = null
        """,
        makeTools: { OpenUITools() }
    )
}

struct DesignAtomsView: View {
    let session: OpenUISession
    @State private var sheet: (any Routable)?
    #if os(macOS)
    @State private var toasts = ToastCenter()
    #endif

    private var routes: Routes {
        let routes = Routes()
        routes.register(path: "/notifications") { _ in
            NotificationForm(session: session) {
                #if os(macOS)
                toasts.show("Notification preferences saved.")
                #endif
            }
        }
        return routes
    }

    var body: some View {
        OpenUIProgramView(session) { action in
            if case .openURL(let url) = action, url.host == "demo.example" {
                sheet = Route(url.path)
            }
        }
        .routeSheet(routes: routes, item: $sheet)
        #if os(macOS)
        .toastHost(toasts)
        #endif
    }
}

private struct NotificationForm: View {
    let session: OpenUISession
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var frequency: String
    @State private var mentions: Bool

    init(session: OpenUISession, onSave: @escaping () -> Void) {
        self.session = session
        self.onSave = onSave
        _frequency = State(initialValue: session.value(for: "$frequency").text ?? "Weekly")
        _mentions = State(initialValue: session.value(for: "$mentions") == .bool(true))
    }

    var body: some View {
        VStack(spacing: 0) {
            GroupedForm {
                Section("Notification preferences") {
                    FormRow("Project") { Text("Studio launch") }
                    FormPicker("Email digest", selection: $frequency) {
                        Text("Daily").tag("Daily")
                        Text("Weekly").tag("Weekly")
                    }
                    FormToggle("Instant mentions", subtitle: "Notify me when someone tags me.", isOn: $mentions)
                }
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    session.setValue(.string(frequency), for: "$frequency")
                    session.setValue(.bool(mentions), for: "$mentions")
                    dismiss()
                    onSave()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        #if os(macOS)
        .frame(width: 440, height: 300)
        #endif
    }
}
