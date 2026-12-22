import Foundation
import OpenUI

enum Demo: String, CaseIterable, Identifiable {
    case language = "Design Language"
    case layout = "Layout"
    case controls = "Controls"
    case tables = "Tables"
    case charts = "Charts"
    case sales = "Sales Dashboard"
    case race = "F1 Dashboard"
    case tickets = "Ticket Tracker"
    case trip = "Trip Planner"
    case notifications = "Notifications"

    enum Category: String, CaseIterable {
        case designSystem = "Design System"
        case applications = "Applications"
    }

    var category: Category {
        switch self {
        case .language, .layout, .controls, .tables, .charts: .designSystem
        case .sales, .race, .tickets, .trip, .notifications: .applications
        }
    }

    var id: Self { self }

    var symbol: String {
        switch self {
        case .language: "square.3.layers.3d"
        case .layout: "square.grid.2x2"
        case .controls: "slider.horizontal.3"
        case .tables: "tablecells"
        case .charts: "chart.xyaxis.line"
        case .sales: "chart.bar.xaxis"
        case .race: "flag.checkered"
        case .tickets: "checklist"
        case .trip: "map"
        case .notifications: "bell"
        }
    }

    var scenario: DemoScenario {
        switch self {
        case .language: DesignSystem.language
        case .layout: DesignSystem.layout
        case .controls: DesignSystem.controls
        case .tables: DesignSystem.tables
        case .charts: DesignSystem.charts
        case .sales: SalesDemo.scenario
        case .race: RaceDemo.scenario
        case .tickets: TicketDemo.scenario
        case .trip: TripDemo.scenario
        case .notifications: NotificationsDemo.scenario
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
