import OpenUI

extension DesignSystem {
    static let language = DemoScenario(
        program: """
        root = Stack([title, intro, levels, explanation, preview, structure])
        title = Heading("Views within views")
        intro = TextContent("A component is a view. It can stand alone or contain other views. Follow the same completed count through three examples.")
        $level = "screen"
        $reviewed = false
        levels = SegmentedPicker("Composition", $level, [["Component", "component"], ["Pattern", "pattern"], ["Screen", "screen"]])
        explanation = TextContent($level == "component" ? "A component has one job. This metric displays a label and a value." : $level == "pattern" ? "A pattern combines views for a recurring task. This summary pairs two metrics in a grid." : "A screen connects patterns to state and actions. Complete the review, then switch examples to see the updated count.")
        preview = $level == "component" ? completed : $level == "pattern" ? summary : screen
        completed = Metric("Completed", $reviewed ? "8" : "7")
        remaining = Metric("Remaining", $reviewed ? "0" : "1")
        summary = Grid([completed, remaining])
        screen = Stack([project, summary, review])
        project = Heading("Studio launch")
        review = Card("Final review", [Grid([status, action])])
        status = LabeledContent("Approve launch copy", $reviewed ? "Complete" : "Pending")
        action = Button($reviewed ? "Reopen review" : "Complete review", @Set($reviewed, $reviewed ? false : true))
        structure = Disclosure("How the views fit together", [TextContent("The screen contains a project heading, a summary and a review card. The summary contains two metrics. The card contains a status row and a button."), TextContent("Use the layout edit to add detail to the completed metric everywhere it appears. Open the source inspector to see the shared definition.")])
        """,
        editTitle: "Show the project total in the completed metric",
        patch: """
        completed = Metric("Completed", $reviewed ? "8" : "7", "Of 8 launch tasks")
        """,
        undoPatch: """
        completed = Metric("Completed", $reviewed ? "8" : "7")
        """,
        makeTools: { OpenUITools() }
    )
}
