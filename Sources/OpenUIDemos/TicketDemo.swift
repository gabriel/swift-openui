import OpenUI
import SwiftUI

struct TicketDemo: View {
    @State private var session: OpenUISession?
    @State private var showsCount = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let session {
                Button(showsCount ? "Remove ticket count" : "Show ticket count") {
                    let patch = showsCount ? """
                        root = Stack([title, filter, form, status, table])
                        count = null
                        """ : """
                        root = Stack([title, count, filter, form, status, table])
                        count = Metric("Visible tickets", "" + @Count(tickets.rows), "Filter: " + $filter)
                        """
                    if session.applyPatch(patch) { showsCount.toggle() }
                }
                OpenUIProgramView(session)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            guard session == nil else { return }
            let store = TicketStore()
            session = OpenUISession(Demo.tickets.program, tools: OpenUITools(
                queries: ["list_tickets": { args in await store.list(args["filter"]) }],
                mutations: ["create_ticket": { args in try await store.create(args["title"]) }]
            ))
        }
    }
}

private actor TicketStore {
    private var tickets: [(title: String, status: String)] = [
        ("Confirm mobile layout", "Open"),
        ("Review monthly totals", "Closed"),
    ]

    func list(_ filter: OpenUIValue?) -> OpenUIValue {
        let rows: [OpenUIValue] = tickets
            .filter { filter != .string("open") || $0.status == "Open" }
            .map { .object(["title": .string($0.title), "status": .string($0.status)]) }
        return .object(["rows": .array(rows)])
    }

    func create(_ value: OpenUIValue?) throws -> OpenUIValue {
        guard case .string(let input) = value else { throw TicketError.missingTitle }
        let title = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw TicketError.missingTitle }
        tickets.append((title, "Open"))
        return .object(["title": .string(title)])
    }

    private enum TicketError: LocalizedError {
        case missingTitle

        var errorDescription: String? { "Enter a title for the new ticket." }
    }
}
