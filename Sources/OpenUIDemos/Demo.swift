import SwiftUI

enum Demo: String, CaseIterable, Identifiable {
    case sales = "Sales Dashboard"
    case race = "F1 Dashboard"
    case tickets = "Ticket Tracker"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .sales: "chart.bar.xaxis"
        case .race: "flag.checkered"
        case .tickets: "checklist"
        }
    }

    var tint: Color {
        switch self {
        case .sales: .indigo
        case .race: .red
        case .tickets: .teal
        }
    }

    var program: String {
        switch self {
        case .sales:
            """
            root = Stack([title, metrics, trend, breakdown, orders, action])
            title = Heading("Sales overview")
            metrics = Grid([revenue, purchases, average])
            revenue = Metric("Net revenue", "$248,360", "↑ 14.2% from the previous half")
            purchases = Metric("Orders", "3,184", "↑ 8.6% from the previous half")
            average = Metric("Average order", "$78.00", "↑ 5.2% from the previous half")
            trend = LineChart("Monthly revenue", "Month", "Revenue ($)", [["2026", [[1,29420],[2,33210],[3,38280],[4,42850],[5,48710],[6,55890]]],["2025", [[1,25390],[2,29880],[3,32800],[4,37720],[5,42900],[6,48780]]]])
            breakdown = Grid([channels, segments])
            channels = DonutChart("Revenue by channel", [["Direct", 118400], ["Marketplace", 83400], ["Retail", 46560]])
            segments = BarChart("Orders by segment", [["Consumer", 1580], ["Small business", 1054], ["Enterprise", 550]])
            orders = Card("Best sellers", [products])
            products = Table(["Product", "Units", "Revenue"], [["Studio Kit", "812", "$64,960"], ["Field Pack", "604", "$42,280"], ["Desk Set", "472", "$36,816"]])
            action = Button("Explain the revenue change", @ToAssistant("What contributed most to the change in revenue?"))
            """
        case .tickets:
            """
            root = Stack([title, filter, form, status, table])
            title = Heading("Support tickets")
            $filter = "all"
            $title = ""
            filter = Grid([Button("All tickets", @Set($filter, "all")), Button("Open tickets", @Set($filter, "open"))])
            tickets = Query("list_tickets", {filter: $filter}, {rows: []})
            create = Mutation("create_ticket", {title: $title})
            form = Form("New ticket", [Field("Title", $title)], submit)
            submit = Button("Add ticket", Action([@Run(create), @Run(tickets), @Reset($title)]))
            status = create.status == "error" ? TextContent(create.error) : null
            rows = @Each(tickets.rows, "row", [row.title, row.status])
            table = Table(["Title", "Status"], rows)
            """
        case .race:
            """
            root = Stack([race, metrics, laps, results, strategy, action])
            race = Heading("Silverstone race analysis")
            metrics = Grid([winner, margin, fastest])
            winner = Metric("Race winner", "A. Moreau", "52 laps completed")
            margin = Metric("Winning margin", "+2.371 s", "Gap to second place")
            fastest = Metric("Fastest lap", "1:28.642", "K. Tanaka · lap 48")
            laps = LineChart("Final-stint pace", "Lap", "Lap time (s)", [["A. Moreau", [[45,90.52],[46,89.28],[47,88.91],[48,88.78],[49,88.95],[50,89.19],[51,88.96],[52,89.20]]],["K. Tanaka", [[45,89.91],[46,89.81],[47,89.38],[48,88.642],[49,88.81],[50,89.23],[51,89.06],[52,89.42]]]])
            results = Card("Final classifications", [positions])
            positions = Table(["Position", "Driver", "Team", "Gap"], [["1", "A. Moreau", "Apex Racing", "—"], ["2", "K. Tanaka", "Northstar GP", "+2.371 s"], ["3", "M. Conti", "Scuderia Veloce", "+9.806 s"], ["4", "R. Silva", "Apex Racing", "+13.809 s"]])
            strategy = Disclosure("Tire strategy", [TextContent("Moreau switched to mediums on lap 34. Tanaka waited two laps and recorded the fastest lap on the newer tires.")])
            action = Button("Compare the final stints", @ToAssistant("Compare Moreau and Tanaka’s pace and tire strategy over the final stint."))
            """
        }
    }
}
