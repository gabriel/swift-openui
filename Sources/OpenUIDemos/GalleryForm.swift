import FormsUI
import OpenUI
import SwiftUI

struct GallerySheet<Content: View>: View {
    let submitLabel: String
    let height: CGFloat
    var canSubmit = true
    var busy = false
    let submit: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            content.disabled(busy)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .openUIControlStyle()
                    .keyboardShortcut(.cancelAction)
                    .disabled(busy)
                Button(submitLabel, action: submit)
                    .openUIControlStyle(prominent: true)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSubmit || busy)
            }
            .padding()
        }
        .interactiveDismissDisabled(busy)
        #if os(macOS)
        .frame(width: 480, height: height)
        #endif
    }
}

enum GalleryEditor {
    case target, note, ticket, stop

    var mutation: String {
        switch self {
        case .target, .note: "save"
        case .ticket: "create"
        case .stop: "add"
        }
    }
}

struct GalleryForm: View {
    let editor: GalleryEditor
    let request: OpenUIFormRequest
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String]
    @State private var saving = false
    @State private var error: String?
    @FocusState private var focus: Int?

    init(editor: GalleryEditor, request: OpenUIFormRequest, session: OpenUISession) {
        self.editor = editor
        self.request = request
        var draft = request.values
        if editor == .note, case .object(let race) = session.value(for: "race"),
           let note = race["note"]?.text { draft = [note] }
        if editor == .target, case .object(let report) = session.value(for: "report"),
           let target = report["targetAmount"]?.text { draft = [target] }
        _values = State(initialValue: draft)
    }

    private var canSubmit: Bool {
        values.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var body: some View {
        GallerySheet(submitLabel: request.submitLabel, height: editor == .note ? 280 : values.count > 1 ? 250 : 210,
                     canSubmit: canSubmit, busy: saving, submit: save) {
            GroupedForm {
                Section {
                    ForEach(values.indices, id: \.self) { index in
                        let label = request.label(at: index)
                        if editor == .note {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(label)
                                TextField(label, text: $values[index], axis: .vertical)
                                    .lineLimit(4...6)
                                    .focused($focus, equals: index)
                                    .openUIInputStyle()
                            }
                        } else {
                            FormRow("\(label)") {
                                TextField(label, text: $values[index], prompt: Text(""))
                                    .labelsHidden()
                                    .focused($focus, equals: index)
                                    .openUIInputStyle()
                                    .frame(maxWidth: request.isAmount(at: index) ? 132 : 280)
                                    .onSubmit {
                                        if index + 1 < values.count { focus = index + 1 }
                                        else { save() }
                                    }
                            }
                        }
                    }
                } header: {
                    Text(request.title)
                } footer: {
                    if let error { Text(error).foregroundStyle(.red) }
                }
            }
        }
        .onAppear { focus = 0 }
    }

    private func save() {
        guard canSubmit, !saving else { return }
        saving = true
        Task {
            error = await request.submit(values, mutation: editor.mutation)
            saving = false
            if error == nil { dismiss() }
            else { focus = values.indices.last }
        }
    }
}
