import Foundation
import OpenUI

enum TicketDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, filters, search, table, form, feedback])
        $filter = "All"
        $search = ""
        $title = ""
        title = Heading("Support tickets · " + $filter)
        filters = Grid([Button("All tickets", @Set($filter, "All"), $filter == "All"), Button("Open tickets", @Set($filter, "Open"), $filter == "Open"), Button("Clear filters", @Reset($filter, $search))])
        search = Field("Search by title", $search)
        tickets = Query("list_tickets", {filter: $filter, search: $search}, {rows: []})
        rows = @Each(tickets.rows, "ticket", [ticket.title, ticket.status])
        table = Table(["Title", "Status"], rows)
        create = Mutation("create_ticket", {title: $title})
        form = Form("New ticket", [Field("Title", $title)], Button("Add ticket", Action([@Run(create), @Run(tickets), @Reset($title)])))
        feedback = create.status == "error" ? TextContent(create.error) : create.status == "success" ? TextContent("Added: " + create.data.title) : null
        """,
        editTitle: "Add visible ticket count",
        patch: """
        root = Stack([title, filters, search, count, table, form, feedback])
        count = Metric("Visible tickets", "" + @Count(tickets.rows), "Filter: " + $filter)
        """,
        undoPatch: """
        root = Stack([title, filters, search, table, form, feedback])
        count = null
        """,
        makeTools: {
            let store = TicketStore()
            return OpenUITools(
                queries: ["list_tickets": { args in await store.list(args) }],
                mutations: ["create_ticket": { args in try await store.create(args["title"]) }]
            )
        }
    )
}

private actor TicketStore {
    private var tickets = [
        (title: "Confirm mobile layout", status: "Open"),
        (title: "Review monthly totals", status: "Closed"),
        (title: "Refresh the help center guide", status: "Open"),
    ]

    func list(_ args: [String: OpenUIValue]) -> OpenUIValue {
        let openOnly = args["filter"] == .string("Open")
        let search = args["search"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let rows: [OpenUIValue] = tickets
            .filter { (!openOnly || $0.status == "Open") && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search)) }
            .map { .object(["title": .string($0.title), "status": .string($0.status)]) }
        return .object(["rows": .array(rows)])
    }

    func create(_ value: OpenUIValue?) throws -> OpenUIValue {
        guard let title = value?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            throw DemoInputError.invalid("Enter a title for the new ticket.")
        }
        tickets.append((title, "Open"))
        return .object(["title": .string(title)])
    }
}
