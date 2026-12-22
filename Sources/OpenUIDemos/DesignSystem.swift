import OpenUI

enum DesignSystem {
    static let layout = DemoScenario(
        program: """
        root = Stack([intro, metrics, cards, details])
        intro = Heading("Stacks and grids")
        metrics = Grid([Metric("Completed", "18", "This week"), Metric("In progress", "6", "Across two teams")])
        cards = Grid([design, engineering])
        design = Card("Design", [LabeledContent("Completed", "8"), LabeledContent("In progress", "2")])
        engineering = Card("Engineering", [LabeledContent("Completed", "10"), LabeledContent("In progress", "4")])
        details = Disclosure("How this layout works", [TextContent("A stack arranges sections vertically. Each grid fits its items side by side when space allows. Try resizing the window or switching the cards to a stack with the toolbar.")])
        """,
        editTitle: "Stack the cards vertically",
        patch: "cards = Stack([design, engineering])",
        undoPatch: "cards = Grid([design, engineering])",
        makeTools: { OpenUITools() }
    )

    static let controls = DemoScenario(
        program: """
        root = Stack([title, Grid([picker, reset]), form, preview])
        $format = "PDF"
        $name = "Weekly report"
        $saved = "Weekly report.pdf"
        title = Heading("Segmented picker")
        picker = SegmentedPicker("Format", $format, [["PDF", "PDF"], ["CSV", "CSV"], ["Text", "Text"]])
        extensionName = $format == "PDF" ? ".pdf" : $format == "CSV" ? ".csv" : ".txt"
        form = Form("Text field and submit button", [Field("File name", $name)], Button("Apply", @Set($saved, $name + extensionName)))
        preview = Card("File preview", [LabeledContent("Draft", $name + extensionName), LabeledContent("Applied", $saved)])
        reset = Button("Reset", @Reset($format, $name, $saved))
        """,
        editTitle: "Add a format summary",
        patch: """
        root = Stack([title, Grid([picker, reset]), form, preview, summary])
        summary = LabeledContent("Selected format", $format)
        """,
        undoPatch: """
        root = Stack([title, Grid([picker, reset]), form, preview])
        summary = null
        """,
        makeTools: { OpenUITools() }
    )

    static let tables = DemoScenario(
        program: """
        root = Stack([title, description, inventory])
        title = Heading("Text and numeric columns")
        description = TextContent("Select a row or drag a column divider. Quantities and prices align to the right.")
        inventory = Table(["Product", "Stock", "Unit price"], [["Studio Kit", "24", "$80"], ["Field Pack", "108", "$42"], ["Desk Set", "7", "$78"], ["Travel Case", "36", "$24"]], ["Stock", "Unit price"])
        """,
        editTitle: "Add a stock summary",
        patch: """
        root = Stack([title, description, inventory, summary])
        summary = LabeledContent("Total units", "175")
        """,
        undoPatch: """
        root = Stack([title, description, inventory])
        summary = null
        """,
        makeTools: { OpenUITools() }
    )

    static let charts = DemoScenario(
        program: """
        root = Stack([title, trend, breakdown])
        title = Heading("Line, bar and donut charts")
        current = ["This week", [[1, 12], [2, 18], [3, 15], [4, 24], [5, 21]]]
        previous = ["Last week", [[1, 8], [2, 14], [3, 11], [4, 16], [5, 18]]]
        days = ["Mon", "Tue", "Wed", "Thu", "Fri"]
        trend = LineChart("Orders over time", "Day", "Orders", [current], days)
        channels = [["Direct", 45], ["Marketplace", 27], ["Retail", 18]]
        breakdown = Grid([BarChart("Orders by channel", channels), DonutChart("Share of orders", channels)])
        """,
        editTitle: "Compare with last week",
        patch: "trend = LineChart(\"Orders over time\", \"Day\", \"Orders\", [current, previous], days)",
        undoPatch: "trend = LineChart(\"Orders over time\", \"Day\", \"Orders\", [current], days)",
        makeTools: { OpenUITools() }
    )
}
