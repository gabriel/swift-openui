import Foundation
import OpenUI

enum SalesDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, periods, metrics, trend, breakdown, orders, form, feedback, action])
        $period = "H1"
        $draft = ""
        title = Heading("Sales overview · " + $period)
        periods = Grid([Button("First half", @Set($period, "H1"), $period == "H1"), Button("Second half", @Set($period, "H2"), $period == "H2"), Button("Refresh", @Run(report))])
        report = Query("sales_report", {period: $period}, {revenue: "—", orders: "—", average: "—", target: "—", period: null, series: [], channels: [], segments: []})
        products = Query("sales_products", {period: report.period}, [])
        metrics = Grid([Metric("Net revenue", report.revenue), Metric("Orders", report.orders), Metric("Average order", report.average), Metric("Revenue target", report.target)])
        trend = LineChart("Monthly revenue", "Month", "Revenue ($)", report.series, $period == "H1" ? ["Jan", "Feb", "Mar", "Apr", "May", "Jun"] : ["Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])
        breakdown = Grid([DonutChart("Revenue by channel", report.channels), BarChart("Orders by segment", report.segments)])
        orders = Card("Best sellers", [Table(["Product", "Units", "Revenue"], products)])
        save = Mutation("save_target", {period: $period, target: $draft})
        form = Form("Set a revenue target", [Field("Target in dollars", $draft)], Button("Save target", Action([@Run(save), @Run(report), @Reset($draft)])))
        feedback = save.status == "error" ? TextContent(save.error) : save.status == "success" && save.data.period == $period ? TextContent("Target saved for " + $period + ".") : null
        action = Button("Explain the revenue change", @ToAssistant("What contributed most to the change in " + $period + " revenue?", insight))
        insight = $period == "H1" ? "May saw the largest year-over-year gain in H1, up $7,520 from $41,200 to $48,720." : "December saw the largest year-over-year gain in H2, up $8,610 from $68,400 to $77,010."
        """,
        editTitle: "Add target comparison",
        patch: """
        root = Stack([title, periods, metrics, comparison, trend, breakdown, orders, form, feedback, action])
        comparison = Metric("Revenue vs. target", report.gap)
        """,
        undoPatch: """
        root = Stack([title, periods, metrics, trend, breakdown, orders, form, feedback, action])
        comparison = null
        """,
        makeTools: {
            let store = SalesStore()
            return OpenUITools(
                queries: [
                    "sales_report": { args in await store.report(try SalesPeriod(args["period"])) },
                    "sales_products": { args in try SalesPeriod(args["period"]).products },
                ],
                mutations: ["save_target": { args in try await store.save(args) }]
            )
        }
    )
}

private enum SalesPeriod: String {
    case H1, H2

    init(_ value: OpenUIValue?) throws {
        guard let name = value?.text, let period = Self(rawValue: name) else {
            throw DemoInputError.invalid("Choose a sales period.")
        }
        self = period
    }

    var actual: [Int] {
        switch self {
        case .H1: [29_420, 33_210, 38_250, 42_880, 48_720, 55_880]
        case .H2: [53_100, 49_550, 54_600, 61_240, 70_500, 77_010]
        }
    }

    var previous: [Int] {
        switch self {
        case .H1: [25_390, 29_880, 32_980, 36_400, 41_200, 50_700]
        case .H2: [47_500, 45_900, 49_600, 53_700, 65_800, 68_400]
        }
    }

    var orders: Int { self == .H1 ? 3_184 : 4_350 }
    var firstMonth: Int { self == .H1 ? 1 : 7 }
    var initialTarget: Int { self == .H1 ? 250_000 : 350_000 }

    var products: OpenUIValue {
        switch self {
        case .H1: .rows([["Studio Kit", "812", "$64,960"], ["Field Pack", "604", "$42,280"], ["Desk Set", "472", "$36,816"]])
        case .H2: .rows([["Field Pack", "1,060", "$74,200"], ["Studio Kit", "877", "$70,160"], ["Desk Set", "598", "$46,644"]])
        }
    }
}

private actor SalesStore {
    private var targets: [SalesPeriod: Int] = [:]

    func report(_ period: SalesPeriod) -> OpenUIValue {
        let revenue = period.actual.reduce(0, +)
        let target = targets[period] ?? period.initialTarget
        let gap = revenue - target
        let gapText = gap == 0 ? "On target" : "\(Self.currency(abs(gap))) \(gap > 0 ? "above" : "below") target"
        let direct = revenue * 48 / 100
        let marketplace = revenue * 34 / 100
        let consumer = period.orders / 2
        let smallBusiness = period.orders * 34 / 100

        func series(_ label: String, _ values: [Int]) -> OpenUIValue {
            .array([.string(label), .array(values.enumerated().map { offset, value in
                .array([.number(Double(period.firstMonth + offset)), .number(Double(value))])
            })])
        }

        return .object([
            "period": .string(period.rawValue), "revenue": .string(Self.currency(revenue)),
            "orders": .string(period.orders.formatted()), "average": .string(Self.currency(revenue / period.orders)),
            "target": .string(Self.currency(target)), "gap": .string(gapText),
            "series": .array([series("2026", period.actual), series("2025", period.previous)]),
            "channels": Self.points([("Direct", direct), ("Marketplace", marketplace), ("Retail", revenue - direct - marketplace)]),
            "segments": Self.points([("Consumer", consumer), ("Small business", smallBusiness), ("Enterprise", period.orders - consumer - smallBusiness)]),
        ])
    }

    func save(_ args: [String: OpenUIValue]) throws -> OpenUIValue {
        let period = try SalesPeriod(args["period"])
        let text = args["target"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let target = text.flatMap(Int.init), (1...100_000_000).contains(target) else {
            throw DemoInputError.invalid("Enter a whole-dollar target between 1 and 100,000,000.")
        }
        targets[period] = target
        return .object(["period": .string(period.rawValue)])
    }

    private static func currency(_ dollars: Int) -> String {
        dollars.formatted(.currency(code: "USD").precision(.fractionLength(0)))
    }

    private static func points(_ values: [(String, Int)]) -> OpenUIValue {
        .array(values.map { label, value in .array([.string(label), .number(Double(value))]) })
    }
}
