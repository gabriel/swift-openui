import SwiftUI

/// A host can present a form in a sheet while keeping the program's submit action.
@MainActor
package struct OpenUIFormRequest: Identifiable {
    package let id = UUID()
    package let title: String
    let fields: [OpenUIComponent.Field]
    let button: OpenUIComponent.Button
    let session: OpenUISession
    let onAction: (OpenUIAction) -> Void

    package var submitLabel: String { button.label }
    package var values: [String] { fields.map { $0.binding.map(session.bindingText) ?? $0.initialValue } }
    package func label(at index: Int) -> String { fields[index].label }
    package func isAmount(at index: Int) -> Bool { fields[index].isAmount }

    /// Preserve the original bindings if the mutation rejects the sheet draft.
    package func submit(_ draft: [String], mutation: String) async -> String? {
        let failure = "Couldn’t save changes. Try again."
        guard draft.count == fields.count, !session.isStreaming else { return failure }
        let bindings = fields.compactMap(\.binding)
        let originals = bindings.map { session.value(for: $0) }
        for (field, value) in zip(fields, draft) {
            if let name = field.binding { session.setValue(.string(value), for: name) }
        }
        await session.perform(button.action, fields: {
            zip(fields, draft).map { OpenUIFieldValue(label: $0.label, value: $1) }
        }, onAction: onAction)
        let result = session.value(for: mutation)
        if case .object(let data) = result, data["status"] == .string("success") { return nil }
        for (name, original) in zip(bindings, originals) { session.setValue(original, for: name) }
        if case .object(let data) = result, case .string(let error) = data["error"] { return error }
        return failure
    }
}

package extension EnvironmentValues {
    @Entry var openUIFormRequest: Binding<OpenUIFormRequest?>? = nil
}

struct OpenUIForm: View {
    @Environment(\.openUIFormRequest) private var request
    let title: String
    let fields: [OpenUIComponent.Field]
    let submit: OpenUIComponent.Button
    let allowsActions: Bool
    let session: OpenUISession
    let onAction: (OpenUIAction) -> Void
    @State private var edits: [Int: String] = [:]

    @FocusState private var focusedField: Int?

    var body: some View {
        if let request {
            Button(title + "…") {
                request.wrappedValue = OpenUIFormRequest(
                    title: title, fields: fields, button: submit, session: session, onAction: onAction
                )
            }
            .openUIControlStyle()
            .disabled(!allowsActions)
        } else {
            inlineForm
        }
    }

    private var inlineForm: some View {
        VStack(alignment: .trailing, spacing: 10) {
            GroupBox(title) {
                VStack(spacing: 0) {
                    ForEach(fields.indices, id: \.self) { index in
                        if index > 0 { Divider() }
                        let field = fields[index]
                        OpenUIFieldRow(field: field) {
                            TextField(field.label, text: Binding(
                                get: { value(at: index) },
                                set: { setValue($0, at: index) }
                            ), prompt: Text(""))
                            .labelsHidden()
                            .focused($focusedField, equals: index)
                            .onSubmit {
                                if index + 1 < fields.count {
                                    focusedField = index + 1
                                } else {
                                    submitForm()
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 6)
            }
            Button(submit.label, action: submitForm)
                .openUIControlStyle(prominent: true)
        }
        .disabled(!allowsActions)
    }

    private func submitForm() {
        guard allowsActions else { return }
        Task {
            await session.perform(submit.action, fields: {
                fields.indices.map { index in
                    OpenUIFieldValue(label: fields[index].label, value: value(at: index))
                }
            }, onAction: onAction)
        }
    }

    private func value(at index: Int) -> String {
        let field = fields[index]
        if let name = field.binding { return session.bindingText(for: name) }
        return edits[index] ?? field.initialValue
    }

    private func setValue(_ value: String, at index: Int) {
        if let name = fields[index].binding {
            session.setValue(.string(value), for: name)
        } else {
            edits[index] = value
        }
    }
}

struct OpenUIStandaloneField: View {
    let field: OpenUIComponent.Field
    let session: OpenUISession
    @State private var edit: String?

    var body: some View {
        OpenUIFieldRow(field: field) {
            TextField(field.label, text: Binding(
                get: {
                    if let name = field.binding { return session.bindingText(for: name) }
                    return edit ?? field.initialValue
                },
                set: {
                    if let name = field.binding { session.setValue(.string($0), for: name) }
                    else { edit = $0 }
                }
            ))
            .labelsHidden()
        }
    }
}

private struct OpenUIFieldRow<Content: View>: View {
    let field: OpenUIComponent.Field
    @ViewBuilder let content: Content

    var body: some View {
        LabeledContent(field.label) {
            content
                .openUIInputStyle()
                .frame(maxWidth: field.isAmount ? 132 : 360)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .frame(minHeight: 42)
    }
}
