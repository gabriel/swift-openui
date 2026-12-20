import XCTest
@testable import OpenUI

final class OpenUIResponseTests: XCTestCase {
    func testFencedInterfaceResolvesForwardReferencesAsStatementsArrive() throws {
        let prefix = #"""
            Compare the totals.

            ```openui-lang
            root = Stack([heading, next])
            heading = Heading("Hours \u2605")
            """# + "\n"
        let first = try interface(in: prefix + #"next = Button("Explain", @ToAssistant("More"#, streaming: true)
        guard case .stack(let firstChildren) = first else { return XCTFail("Expected a layout while streaming") }
        XCTAssertEqual(firstChildren.count, 1)
        guard case .heading(let text) = firstChildren.first?.component else { return XCTFail("Expected a heading") }
        XCTAssertEqual(text, "Hours ★")

        let done = prefix + #"""
            next = Button("Explain", @ToAssistant("More detail, please."))
            ```

            The totals are estimates.
            """#
        let final = try interface(in: done)
        guard case .stack(let children) = final, children.count == 2,
              case .button(let button) = children[1].component,
              case .followUp(let followUp) = button.action else { return XCTFail("Expected a follow-up button") }
        XCTAssertEqual(followUp, "More detail, please.")
        let prose = OpenUIResponse.sections(in: done, isStreaming: false).compactMap { section -> String? in
            guard case .markdown(let text) = section else { return nil }
            return String(text)
        }
        XCTAssertEqual(prose, ["Compare the totals.\n\n", "\nThe totals are estimates."])
    }

    func testOrdinaryCodeContainingAnOpenUIFenceStaysMarkdown() {
        let example = """
            ````markdown
            ```openui-lang
            root = Stack([Heading("Example")])
            ```
            ````
            """
        let sections = OpenUIResponse.sections(in: example, isStreaming: false)
        guard sections.count == 1, case .markdown(let markdown) = sections.first else {
            return XCTFail("Expected an ordinary code example")
        }
        XCTAssertEqual(markdown, example[...])
    }

    func testBadChildrenDoNotReplaceValidSiblingsOrCreateActions() throws {
        let response = """
            ```openui-lang
            root = Stack([loop, invalidLink, mutation, status])
            loop = Stack([loop])
            invalidLink = Button("Open", @OpenUrl("file:///private/tmp/demo"))
            mutation = Mutation("save", {})
            status = TextContent("Earlier result")
            status = TextContent("Latest result")
            ```
            """
        let root = try interface(in: response)
        guard case .stack(let children) = root, children.count == 1,
              case .text(let status) = children.first?.component else { return XCTFail("Expected only the status") }
        XCTAssertEqual(status, "Latest result")
    }

    func testFormRecoversTheSubmitButtonGeneratedInsideItsFields() throws {
        let response = """
            ```openui-lang
            root = Stack([table, form])
            table = Table(["Plan", "Price/Month"], [["Basic", "$10"], ["Plus", "$20"], ["Pro", "$40"]])
            form = Form("Help me choose", [planField, submitButton], @ToAssistant("Which plan do you recommend for my needs?"))
            planField = Field("Plan preference:")

            submitButton = Button("Submit", @ToAssistant("Please recommend the best plan for my needs based on this table."))
            ```
            """
        let root = try interface(in: response)
        guard case .stack(let children) = root, children.count == 2,
              case .table = children[0].component,
              case .form(let title, let fields, let button) = children[1].component,
              case .followUp(let followUp) = button.action else {
            return XCTFail("Expected both the comparison and the interactive form")
        }
        XCTAssertEqual(title, "Help me choose")
        XCTAssertEqual(fields.map(\.label), ["Plan preference:"])
        XCTAssertEqual(button.label, "Submit")
        XCTAssertEqual(followUp, "Please recommend the best plan for my needs based on this table.")
    }

    func testDashboardChartsKeepValidSeriesAndPositiveSectors() throws {
        let response = """
            ```openui-lang
            root = Stack([Grid([trend, share])])
            trend = LineChart("Revenue", "Month", "Dollars", [["Actual", [[3, 18], [1, 11], [2, 14]]], ["Incomplete", [[1, 10]]]])
            share = DonutChart("Channel", [["Direct", 18], ["Marketplace", 14], ["Returns", -2], ["Retail", 0]])
            ```
            """
        let root = try interface(in: response)
        guard case .stack(let layout) = root, let grid = layout.first?.component,
              case .grid(let charts) = grid, charts.count == 2,
              case .lineChart(_, let xLabel, let yLabel, let series, let ticks) = charts[0].component,
              case .donutChart(_, let sectors) = charts[1].component else {
            return XCTFail("Expected the dashboard charts")
        }
        XCTAssertTrue(ticks.isEmpty)
        XCTAssertEqual(xLabel, "Month")
        XCTAssertEqual(yLabel, "Dollars")
        XCTAssertEqual(series.map(\.label), ["Actual"])
        XCTAssertEqual(series.first?.points.map(\.x), [1, 2, 3])
        XCTAssertEqual(sectors.map(\.label), ["Direct", "Marketplace"])
    }

    func testSelectedButtonsAndCustomTicks() throws {
        let root = try interface(in: """
            ```openui-lang
            root = Stack([Button("First", @Set($period, "H1"), $period == "H1"), trend])
            $period = "H1"
            trend = LineChart("Revenue", "Month", "USD", [["Actual", [[8, 12], [7, 11]]], ["Prior", [[7, 10], [8, 9]]]], ["Jul", "Aug"])
            ```
            """)
        guard case .stack(let children) = root, children.count == 2,
              case .button(let button) = children[0].component,
              case .lineChart(_, _, _, _, let ticks) = children[1].component else {
            return XCTFail("Expected a button and chart")
        }
        XCTAssertTrue(button.isSelected)
        XCTAssertEqual(ticks, [7: "Jul", 8: "Aug"])
    }

    func testPickerRequiresValidStateAndUniqueOptions() throws {
        let root = try interface(in: """
            ```openui-lang
            root = Stack([valid, duplicate, missing, constant, summary])
            $day = "sat"
            valid = SegmentedPicker("Day", $day, [["Saturday", "sat"], ["Sunday", "sun"]])
            duplicate = SegmentedPicker("Day", $day, [["Saturday", "sat"], ["Sunday", "sat"]])
            missing = SegmentedPicker("Day", $day, [["Monday", "mon"], ["Sunday", "sun"]])
            constant = SegmentedPicker("Day", "sat", [["Saturday", "sat"], ["Sunday", "sun"]])
            summary = LabeledContent("Selected day", $day)
            ```
            """)
        guard case .stack(let children) = root, children.count == 2,
              case .picker("Day", let binding, let options) = children[0].component,
              case .labeledContent("Selected day", "sat") = children[1].component else {
            return XCTFail("Expected only the bound picker and summary")
        }
        XCTAssertEqual(binding, "$day")
        XCTAssertEqual(options.map(\.id), ["sat", "sun"])
    }

    func testTableAndAmountFieldPreserveInputData() throws {
        let root = try interface(in: """
            ```openui-lang
            root = Stack([Table(["Stop", "Cost"], [["Museum", "€5"], ["Invalid"]], ["Cost", "Unknown"]), Field("Cost", $cost, "amount")])
            $cost = "5"
            ```
            """)
        guard case .stack(let children) = root, children.count == 2,
              case .table(_, let rows, let numeric) = children[0].component,
              case .field(let field) = children[1].component else {
            return XCTFail("Expected table and amount field")
        }
        XCTAssertEqual(rows, [["Museum", "€5"]])
        XCTAssertEqual(numeric, ["Cost"])
        XCTAssertEqual(field.binding, "$cost")
        XCTAssertTrue(field.isAmount)
    }

    private func interface(in response: String, streaming: Bool = false) throws -> OpenUIComponent {
        let rendererInput = OpenUIResponse.sections(in: response, isStreaming: streaming).compactMap { section -> OpenUIComponent? in
            guard case .interface(_, let program, _) = section else { return nil }
            return program.root(state: program.stateDefaults()).flatMap(OpenUIComponent.init)
        }
        return try XCTUnwrap(rendererInput.first)
    }
}
