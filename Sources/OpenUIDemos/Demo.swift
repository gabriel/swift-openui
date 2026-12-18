import OpenUI
import SwiftUI

enum Demo: String, CaseIterable, Identifiable {
    case sales = "Sales Dashboard"
    case race = "F1 Dashboard"
    case tickets = "Ticket Tracker"
    case trip = "Trip Planner"
    case atoms = "Design Atoms"

    var id: Self { self }

    var symbol: String {
        switch self {
        case .sales: "chart.bar.xaxis"
        case .race: "flag.checkered"
        case .tickets: "checklist"
        case .trip: "map"
        case .atoms: "square.grid.2x2"
        }
    }

    var tint: Color {
        switch self {
        case .sales: .indigo
        case .race: .red
        case .tickets: .teal
        case .trip: .orange
        case .atoms: .purple
        }
    }

    var scenario: DemoScenario {
        switch self {
        case .sales: SalesDemo.scenario
        case .race: RaceDemo.scenario
        case .tickets: TicketDemo.scenario
        case .trip: TripDemo.scenario
        case .atoms: DesignAtomsDemo.scenario
        }
    }
}

struct DemoScenario: Sendable {
    let program: String
    let editTitle: String
    let patch: String
    let undoPatch: String
    let makeTools: @Sendable () -> OpenUITools
}

enum DemoInputError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let message): message
        }
    }
}

extension OpenUIValue {
    var text: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    static func rows(_ rows: [[String]]) -> Self {
        .array(rows.map { .array($0.map(Self.string)) })
    }
}
