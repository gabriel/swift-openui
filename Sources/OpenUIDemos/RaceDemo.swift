import Foundation
import OpenUI

enum RaceDemo {
    static let scenario = DemoScenario(
        program: """
        root = Stack([title, races, metrics, laps, results, strategy, form, feedback, action])
        $race = "Silverstone"
        $note = ""
        title = Heading($race + " race analysis")
        races = SegmentedPicker("Circuit", $race, [["Silverstone", "Silverstone"], ["Spa", "Spa"]])
        race = Query("race_analysis", {race: $race}, {winner: "—", margin: "—", fastest: "—", series: [], positions: [], strategy: "Loading strategy…"})
        metrics = Grid([Metric("Race winner", race.winner), Metric("Winning margin", race.margin), Metric("Fastest lap", race.fastest)])
        laps = LineChart("Final-stint pace", "Lap", "Lap time (s)", race.series, race.laps)
        results = Card("Final classification", [Table(["Position", "Driver", "Team", "Gap"], race.positions, ["Position", "Gap"])])
        strategy = Disclosure("Tire strategy", [TextContent(race.strategy), savedNote])
        savedNote = race.note ? TextContent("Analyst note: " + race.note) : null
        save = Mutation("save_note", {race: $race, note: $note})
        form = Form("Race notes", [Field("Strategy note", $note)], Button("Save note", Action([@Run(save), @Run(race), @Reset($note)])))
        feedback = save.status == "error" ? TextContent(save.error) : savedNoteSummary
        savedNoteSummary = race.note ? TextContent("Saved for " + $race + ": " + race.note) : null
        action = Button("Compare the final stints", @ToAssistant("Compare the final stints and tire strategy at " + $race + ".", race.strategy))
        """,
        editTitle: "Add pace gap chart",
        patch: """
        root = Stack([title, races, metrics, laps, gapChart, results, strategy, form, feedback, action])
        gapChart = LineChart("Final-stint pace gap", "Lap", "Runner-up minus winner (s)", race.gapSeries, race.laps)
        """,
        undoPatch: """
        root = Stack([title, races, metrics, laps, results, strategy, form, feedback, action])
        gapChart = null
        """,
        makeTools: {
            let store = RaceStore()
            return OpenUITools(
                queries: ["race_analysis": { args in await store.report(try Circuit(args["race"])) }],
                mutations: ["save_note": { args in try await store.save(args) }]
            )
        }
    )
}

private enum Circuit: String {
    case silverstone = "Silverstone"
    case spa = "Spa"

    init(_ value: OpenUIValue?) throws {
        guard let name = value?.text, let circuit = Self(rawValue: name) else {
            throw DemoInputError.invalid("Choose a race.")
        }
        self = circuit
    }

    var classification: [[String]] {
        switch self {
        case .silverstone:
            [["1", "A. Moreau", "Apex Racing", "—"], ["2", "K. Tanaka", "Northstar GP", "+2.371 s"],
             ["3", "M. Conti", "Scuderia Veloce", "+9.806 s"], ["4", "R. Silva", "Apex Racing", "+13.809 s"]]
        case .spa:
            [["1", "K. Tanaka", "Northstar GP", "—"], ["2", "R. Silva", "Apex Racing", "+1.827 s"],
             ["3", "A. Moreau", "Apex Racing", "+8.451 s"], ["4", "M. Conti", "Scuderia Veloce", "+14.630 s"]]
        }
    }

    var fastest: String { self == .silverstone ? "1:28.642" : "1:47.930" }
    var startLap: Int { self == .silverstone ? 45 : 37 }

    var strategy: String {
        switch self {
        case .silverstone: "Moreau switched to mediums on lap 34. Tanaka stayed out two laps longer and set the fastest lap on fresher tires."
        case .spa: "Tanaka made the last stop under a virtual safety car. Silva closed the gap on mediums but ran out of laps."
        }
    }

    var pace: (winner: [Double], runnerUp: [Double]) {
        switch self {
        case .silverstone:
            ([90.52, 89.28, 88.91, 88.78, 88.95, 89.19, 88.96, 89.20],
             [89.91, 89.81, 89.38, 88.642, 88.81, 89.08, 89.43, 89.56])
        case .spa:
            ([109.44, 108.83, 108.06, 107.93, 108.14, 108.50, 108.71, 108.90],
             [109.74, 109.15, 108.88, 108.33, 108.24, 108.17, 108.21, 108.54])
        }
    }
}

private actor RaceStore {
    private var notes: [Circuit: String] = [:]

    func report(_ circuit: Circuit) -> OpenUIValue {
        let rows = circuit.classification
        let pace = circuit.pace
        let gaps = zip(pace.runnerUp, pace.winner).map { runnerUp, winner in (1000 * (runnerUp - winner)).rounded() / 1000 }

        func series(_ driver: String, _ values: [Double]) -> OpenUIValue {
            .array([.string(driver), .array(values.enumerated().map { index, value in
                .array([.number(Double(circuit.startLap + index)), .number(value)])
            })])
        }

        return .object([
            "laps": .array(pace.winner.indices.map { .string(String(circuit.startLap + $0)) }),
            "winner": .string(rows[0][1]), "margin": .string(rows[1][3]), "fastest": .string(circuit.fastest),
            "positions": .rows(rows), "strategy": .string(circuit.strategy), "note": .string(notes[circuit] ?? ""),
            "series": .array([series(rows[0][1], pace.winner), series(rows[1][1], pace.runnerUp)]),
            "gapSeries": .array([series("Pace gap", gaps)]),
        ])
    }

    func save(_ args: [String: OpenUIValue]) throws -> OpenUIValue {
        let circuit = try Circuit(args["race"])
        guard let note = args["note"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else {
            throw DemoInputError.invalid("Enter a strategy note before saving.")
        }
        notes[circuit] = note
        return .object(["race": .string(circuit.rawValue)])
    }
}
