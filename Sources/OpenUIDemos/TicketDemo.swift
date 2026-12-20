import Foundation
import OpenUI

enum TicketDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, filters, table, form, feedback])
        $filter = "All"
        $search = ""
        $title = ""
        title = Heading("Support tickets · " + $filter)
        filters = Grid([SegmentedPicker("Status", $filter, [["All tickets", "All"], ["Open tickets", "Open"]]), Button("Clear filters", @Reset($filter, $search))])
        tickets = Query("list_tickets", {filter: $filter, search: $search}, {rows: []})
        rows = @Each(tickets.rows, "ticket", [ticket.title, ticket.status])
        table = Table(["Title", "Status"], rows)
        create = Mutation("create_ticket", {title: $title})
        form = Form("New ticket", [Field("Title", $title)], Button("Add ticket", Action([@Run(create), @Run(tickets), @Reset($title)])))
        feedback = create.status == "error" ? TextContent(create.error) : create.status == "success" ? TextContent("Added: " + create.data.title) : null
        """,
        editTitle: "Add visible ticket count",
        patch: """
        root = Stack([title, filters, count, table, form, feedback])
        count = Metric("Visible tickets", "" + @Count(tickets.rows), "Filter: " + $filter)
        """,
        undoPatch: """
        root = Stack([title, filters, table, form, feedback])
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
        (title: "Check keyboard navigation", status: "Open"),
        (title: "Restore archived reports", status: "Closed"),
        (title: "Update invoice addresses", status: "Open"),
        (title: "Test reminder emails", status: "Closed"),
        (title: "Review export permissions", status: "Open"),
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
