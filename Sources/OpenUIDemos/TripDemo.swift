import Foundation
import OpenUI

enum TripDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, days, plan, form, feedback, action])
        $day = "Saturday"
        $stop = ""
        $cost = ""
        title = Heading("A weekend in Lisbon")
        days = SegmentedPicker("Day", $day, [["Saturday", "Saturday"], ["Sunday", "Sunday"]])
        itinerary = Query("itinerary", {day: $day}, {stops: [], total: "—"})
        rows = @Each(itinerary.stops, "stop", [stop.name, stop.price])
        plan = Card($day + " itinerary", [Table(["Stop", "Estimated cost"], rows, ["Estimated cost"])])
        add = Mutation("add_stop", {day: $day, name: $stop, cost: $cost})
        form = Form("Add a stop", [Field("Place or activity", $stop), Field("Cost (€)", $cost, "amount")], Button("Add to itinerary", Action([@Run(add), @Run(itinerary), @Reset($stop, $cost)])))
        feedback = add.status == "error" ? TextContent(add.error) : add.status == "success" && add.data.day == $day ? TextContent("Added " + add.data.name + " to " + $day + ".") : null
        action = Button("Ask for a rainy-day option", @ToAssistant("What is an indoor alternative for " + $day + " in Lisbon?", alternative))
        alternative = $day == "Saturday" ? "For Saturday, swap the Alfama walk for the nearby Fado Museum." : "For Sunday, visit the National Coach Museum in Belém before coffee."
        """,
        editTitle: "Add budget summary",
        patch: """
        root = Stack([title, days, budget, plan, form, feedback, action])
        budget = Grid([Metric($day + " estimate", itinerary.total), Metric("Planned stops", "" + @Count(itinerary.stops))])
        """,
        undoPatch: """
        root = Stack([title, days, plan, form, feedback, action])
        budget = null
        """,
        makeTools: {
            let store = ItineraryStore()
            return OpenUITools(
                queries: ["itinerary": { args in await store.plan(try TripDay(args["day"])) }],
                mutations: ["add_stop": { args in try await store.add(args) }]
            )
        }
    )
}

private enum TripDay: String {
    case saturday = "Saturday"
    case sunday = "Sunday"

    init(_ value: OpenUIValue?) throws {
        guard let name = value?.text, let day = Self(rawValue: name) else {
            throw DemoInputError.invalid("Choose a day for this stop.")
        }
        self = day
    }
}

private actor ItineraryStore {
    private struct Stop {
        let name: String
        let cost: Int
    }

    private var itinerary: [TripDay: [Stop]] = [
        .saturday: [
            .init(name: "Alfama walking route", cost: 0),
            .init(name: "Lunch near Mercado de Santa Clara", cost: 16),
            .init(name: "Explore the flea market", cost: 0),
            .init(name: "Sunset at the Graça viewpoint", cost: 0),
        ],
        .sunday: [
            .init(name: "Belém waterfront walk", cost: 0),
            .init(name: "Pastry and coffee in Belém", cost: 7),
            .init(name: "Walk through Praça do Império", cost: 0),
            .init(name: "Browse the Sunday market", cost: 0),
        ],
    ]

    func plan(_ day: TripDay) -> OpenUIValue {
        let stops = itinerary[day, default: []]
        let rows = stops.map { OpenUIValue.object(["name": .string($0.name), "price": .string("€\($0.cost)")]) }
        return .object(["stops": .array(rows), "total": .string("€\(stops.reduce(0) { $0 + $1.cost })")])
    }

    func add(_ args: [String: OpenUIValue]) throws -> OpenUIValue {
        let day = try TripDay(args["day"])
        guard let name = args["name"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
            throw DemoInputError.invalid("Enter a place or activity.")
        }
        let text = args["cost"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cost = text.flatMap(Int.init), (0...10_000).contains(cost) else {
            throw DemoInputError.invalid("Enter a whole-euro cost from 0 to 10,000.")
        }
        itinerary[day, default: []].append(Stop(name: name, cost: cost))
        return .object(["name": .string(name), "day": .string(day.rawValue)])
    }
}
