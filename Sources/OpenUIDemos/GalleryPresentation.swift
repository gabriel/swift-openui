import OpenUI
import SwiftUI

enum GalleryWidth: CGFloat {
    case example = 600
    case table = 760
    case dashboard = 1040
}

extension Demo {
    var contentWidth: GalleryWidth {
        switch self {
        case .language, .layout, .controls, .notifications: .example
        case .tables, .tickets, .trip: .table
        case .charts, .sales, .race: .dashboard
        }
    }

    var editor: GalleryEditor? {
        switch self {
        case .sales: .target
        case .race: .note
        case .tickets: .ticket
        case .trip: .stop
        default: nil
        }
    }
}

struct GalleryContainer<Content: View>: View {
    let width: GalleryWidth
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: width.rawValue, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
    }
}

struct FollowUp: Identifiable {
    let id = UUID()
    let message: String
    let reply: String
}

struct FollowUpComposer: View {
    let item: FollowUp
    let dismiss: () -> Void
    @State private var draft: String
    @State private var submitted = false

    init(item: FollowUp, dismiss: @escaping () -> Void) {
        self.item = item
        self.dismiss = dismiss
        _draft = State(initialValue: item.message)
    }

    private var isEmpty: Bool {
        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GalleryContainer(width: .example) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Offline demo").font(.caption).foregroundStyle(.secondary)
                if submitted {
                    Text(draft).fontWeight(.medium).lineLimit(2)
                    Text(item.reply).textSelection(.enabled)
                } else {
                    TextField("Follow-up draft", text: $draft)
                        .openUIInputStyle()
                        .onSubmit { if !isEmpty { submitted = true } }
                }
                HStack {
                    Spacer()
                    Button("Dismiss", action: dismiss)
                        .openUIControlStyle()
                        .keyboardShortcut(.cancelAction)
                    if !submitted {
                        Button("Submit") { submitted = true }
                            .openUIControlStyle(prominent: true)
                            .disabled(isEmpty)
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .background(.bar)
    }
}
