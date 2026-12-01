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
        Table(columns: string[], rows: string[][]) — One string per column. Up to 8 columns and 50 rows.
        BarChart(title: string, points: [string, number][]) — Up to 24 categories.
        DonutChart(title: string, points: [string, number][]) — Up to 24 positive values.
        LineChart(title: string, xLabel: string, yLabel: string, series: [string, [number, number][]][]) — Each series pairs a label with its numeric x/y points. Up to 6 series and 80 points per series.
        Disclosure(title: string, children: Component[])
        Button(label: string, action: @ToAssistant | @OpenUrl)
        Form(title: string, fields: Field[], submit: Button) — Up to 12 text fields. The third argument is a Button with its own @ToAssistant action.
        Field(label: string, initialValue?: string) — Only inside Form.

        Use @ToAssistant(message: string) for follow-up text. Form submission includes the entered values. Use @OpenUrl(url: string) for HTTP(S) links. These actions require a click. Generated UI cannot execute tools or approve a pending action. Do not use queries, mutations, reactive expressions, or extra action arguments.

        Use a standalone Button if the user wants a button. Use Form only when they need to enter values. The field list contains Field components.

        Example:
        ```openui-lang
        root = Stack([comparison, followUp])
        comparison = Table(["Plan", "Price"], [["Basic", "$10"], ["Plus", "$20"]])
        followUp = Button("Help me choose", @ToAssistant("Which plan would you recommend for my needs?"))
        ```
        """
}
