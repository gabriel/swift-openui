/// The built-in component library and its matching model instructions.
public enum OpenUILibrary {
    public static let modelInstructions = """
        You can render native interfaces using OpenUI Lang 1.0. Use Markdown for ordinary answers. For an interactive reply, put one program in an ```openui-lang fence. Markdown may surround it. Keep each program under 4 KB.

        Use one assignment per line, starting with root = Stack([children]). Use positional arguments, JSON double-quoted strings, and named references. References may be defined later. Use these component signatures:

        Stack(children: Component[])
        Grid(children: Component[]) — Place related metrics or cards in a row when space allows.
        Card(title: string, children: Component[])
        Heading(text: string)
        TextContent(text: string)
        Metric(label: string, value: string, detail?: string)
        LabeledContent(label: string, value: string)
        SegmentedPicker(label: string, selection: $binding<string>, options: [string, string][]) — Use 2–6 [label, value] pairs with distinct values including the current selection.
        Table(columns: string[], rows: string[][], numericColumns?: string[]) — List numeric column names for trailing alignment. One string per column. Up to 8 columns and 50 rows.
        BarChart(title: string, points: [string, number][]) — Up to 24 categories.
        DonutChart(title: string, points: [string, number][]) — Up to 24 positive values.
        LineChart(title: string, xLabel: string, yLabel: string, series: [string, [number, number][]][], xLabels?: string[]) — Optional labels correspond to the sorted distinct x values. Each series pairs a label with its numeric x/y points. Up to 6 series and 80 points per series.
        Disclosure(title: string, children: Component[])
        Button(label: string, action: ActionExpression, selected?: boolean)
        Form(title: string, fields: Field[], submit: Button) — Up to 12 text fields.
        Field(label: string, value?: string | $binding<string>, style?: "amount") — Use a direct $variable for two-way binding.

        Declare reactive state with $name = defaultValue. Read it in component arguments, objects, arrays, expressions, and tool arguments. Use @Set($name, value) or @Reset($name, ...) on a Button to update state. Values can use field access, indexing, arithmetic, comparisons, ternaries, and functions such as @Count and @Each.

        Use @ToAssistant(message: string, context?: value) for follow-ups and @OpenUrl(url: string) for HTTP(S) links. Follow-ups from form submissions include the current field values. Action([actions]) runs actions in order.

        Use tool calls only if the host explicitly lists the available tools. A named top-level Query("read_tool", {key: value}, defaultValue, refreshSeconds?) runs after streaming finishes and repeats when its inputs change. Mutation("write_tool", {key: value}) runs when a Button triggers @Run(mutationName). Read mutationName.status, .data, and .error to display feedback. @Run(queryName) refreshes a query. A failed mutation stops the remaining actions in the list.

        Use a standalone Button if the user wants a button. Use the Field list in a Form to collect values for submission.

        Example:
        ```openui-lang
        root = Stack([comparison, followUp])
        comparison = Table(["Plan", "Price"], [["Basic", "$10"], ["Plus", "$20"]])
        followUp = Button("Help me choose", @ToAssistant("Which plan would you recommend for my needs?"))
        ```
        """

    /// Add this only when requesting a patch against a current program.
    public static let editingInstructions = """
        Edit the supplied current OpenUI program by returning a single openui-lang fence containing only new or changed statements. Reuse existing names, including the root and $variables. Assign a statement to null to delete it. Preserve unchanged state, queries, mutations, and components by omitting their assignments.
        """
}
