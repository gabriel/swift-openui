import SwiftUI

struct OpenUIForm: View {
    let title: String
    let fields: [OpenUIComponent.Field]
    let submit: OpenUIComponent.Button
    let allowsActions: Bool
    let session: OpenUISession
    let onAction: (OpenUIAction) -> Void
    @State private var edits: [Int: String] = [:]

    @FocusState private var focusedField: Int?

    var body: some View {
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
