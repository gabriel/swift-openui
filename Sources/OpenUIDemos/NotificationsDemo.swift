import FormsUI
import OpenUI
import SwiftUI
import SwiftUIRoutes
#if os(macOS)
import ToastUI
#endif

enum NotificationsDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, summary, preview])
        $frequency = "Weekly"
        $mentions = true
        title = Heading("Project notifications")
        summary = Card("Preferences", [LabeledContent("Email digest", $frequency), LabeledContent("Instant mentions", $mentions ? "On" : "Off")])
        preview = Card($frequency + " digest", [Heading("Studio launch"), updates, mention])
        updates = Table(["Activity", "Item"], [["Task completed", "Approve the launch copy"], ["Task completed", "Test the signup flow"], ["Task completed", "Schedule the announcement"], ["File shared", "Launch brief.pdf"], ["File shared", "Studio preview.mov"]])
        mention = $mentions ? TextContent("Maya mentioned you in Design review.") : null
        """,
        editTitle: "Show activity breakdown",
        patch: """
        root = Stack([title, summary, preview, activity])
        activity = BarChart("Project activity", [["Tasks completed", 3], ["Files shared", 2], ["Mentions", 1]])
        """,
        undoPatch: """
        root = Stack([title, summary, preview])
        activity = null
        """,
        makeTools: { OpenUITools() }
    )
}

struct NotificationsView: View {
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
        VStack(alignment: .trailing, spacing: 12) {
            OpenUIProgramView(session)
            Button("Edit notifications…") { sheet = Route("/notifications") }
                .openUIControlStyle()
                .disabled(session.isStreaming)
        }
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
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
                    FormRow("Email digest") {
                        Picker("Email digest", selection: $frequency) {
                            Text("Daily").tag("Daily")
                            Text("Weekly").tag("Weekly")
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .openUIControlStyle()
                    }
                    FormToggle("Instant mentions", subtitle: "Notify me when someone tags me.", isOn: $mentions)
                }
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .openUIControlStyle()
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    session.setValue(.string(frequency), for: "$frequency")
                    session.setValue(.bool(mentions), for: "$mentions")
                    dismiss()
                    onSave()
                }
                .openUIControlStyle(prominent: true)
                .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        #if os(macOS)
        .frame(width: 440, height: 300)
        #endif
    }
}
