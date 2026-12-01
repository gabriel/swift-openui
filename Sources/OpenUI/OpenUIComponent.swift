import Foundation

indirect enum OpenUIComponent {
    case stack([Child])
    case grid([Child])
    case card(String, [Child])
    case heading(String)
    case metric(label: String, value: String, detail: String?)
    case text(String)
    case table([String], [[String]])
    case barChart(String, [Point])
    case lineChart(title: String, xLabel: String, yLabel: String, series: [Series])
    case donutChart(String, [Point])
    case disclosure(String, [Child])
    case button(Button)
    case form(String, [Field], Button)

    struct Child: Identifiable {
        let id: Int
        let component: OpenUIComponent
    }

    struct Point {
        let label: String
        let value: Double
    }

    struct Series {
        let label: String
        let points: [Sample]
    }

    struct Sample {
        let x: Double
        let y: Double
    }

    struct Field {
        let label: String
        let initialValue: String
    }

    struct Button {
        let label: String
        let action: Action
    }

    enum Action {
        case followUp(String)
        case openURL(URL)
    }

    init?(_ expression: OpenUIProgram.Expression) {
        guard case .call(let name, let args) = expression else { return nil }
        switch name {
        case "Stack", "Grid":
            guard let children = args.first?.children, !children.isEmpty else { return nil }
            self = name == "Stack" ? .stack(children) : .grid(children)
        case "Card", "Disclosure":
            guard let title = args.first?.label,
                  let children = args.dropFirst().first?.children, !children.isEmpty else { return nil }
            self = name == "Card" ? .card(title, children) : .disclosure(title, children)
        case "Heading", "TextContent":
            guard let text = args.first?.label else { return nil }
            self = name == "Heading" ? .heading(text) : .text(text)
        case "Metric":
            guard let label = args.first?.label, let value = args.dropFirst().first?.label else { return nil }
            self = .metric(label: label, value: value, detail: args.dropFirst(2).first?.label)
        case "Table":
            guard let columns = args.first?.labels, (1...8).contains(columns.count),
                  let rows = args.dropFirst().first?.items else { return nil }
            let cells = rows.prefix(50).compactMap { $0.strings }.filter { $0.count == columns.count }
            guard !cells.isEmpty else { return nil }
            self = .table(columns, cells)
        case "BarChart", "DonutChart":
            guard let title = args.first?.label, let values = args.dropFirst().first?.items else { return nil }
            let points: [Point] = values.prefix(24).compactMap { value in
                guard let pair = value.items, pair.count == 2, let label = pair[0].label,
                      let amount = pair[1].chartNumber else { return nil }
                return Point(label: label, value: amount)
            }
            if name == "DonutChart" {
                let sectors = points.filter { $0.value > 0 }
                guard !sectors.isEmpty else { return nil }
                self = .donutChart(title, sectors)
            } else {
                guard !points.isEmpty else { return nil }
                self = .barChart(title, points)
            }
        case "LineChart":
            guard let title = args.first?.label, let xLabel = args.dropFirst().first?.label,
                  let yLabel = args.dropFirst(2).first?.label,
                  let values = args.dropFirst(3).first?.items else { return nil }
            var labels = Set<String>()
            let series = values.prefix(6).compactMap(Self.series).filter { labels.insert($0.label).inserted }
            guard !series.isEmpty else { return nil }
            self = .lineChart(title: title, xLabel: xLabel, yLabel: yLabel, series: series)
        case "Button":
            guard let button = Self.button(expression) else { return nil }
            self = .button(button)
        case "Form":
            guard let form = Self.form(args) else { return nil }
            self = form
        default:
            return nil
        }
    }

    private static func series(_ expression: OpenUIProgram.Expression) -> Series? {
        guard let pair = expression.items, pair.count == 2, let label = pair[0].label,
              let samples = pair[1].items else { return nil }
        let points: [Sample] = samples.prefix(80).compactMap {
            guard let point = $0.items, point.count == 2,
                  let x = point[0].chartNumber, let y = point[1].chartNumber else { return nil }
            return Sample(x: x, y: y)
        }
        guard points.count >= 2 else { return nil }
        return Series(label: label, points: points.sorted { $0.x < $1.x })
    }

    private static func form(_ args: [OpenUIProgram.Expression]) -> Self? {
        guard let title = args.first?.label, let controls = args.dropFirst().first?.items,
              let submit = args.dropFirst(2).first else { return nil }

        var fields = controls[...]
        var button = Self.button(submit)
        // Some models place the submit button inside the field list and repeat
        // a follow-up action in the submit slot. Keep the visible button's action.
        if args.count == 3, case .call("@ToAssistant", let params) = submit,
           params.count == 1, params.first?.label != nil, let last = fields.last {
            button = Self.button(last)
            fields = fields.dropLast()
        }
        guard let button, case .followUp = button.action, (1...12).contains(fields.count) else { return nil }

        let inputs: [Field] = fields.compactMap {
            guard case .call("Field", let args) = $0, let label = args.first?.label else { return nil }
            return Field(label: label, initialValue: args.dropFirst().first?.string ?? "")
        }
        guard inputs.count == fields.count else { return nil }
        return .form(title, inputs, button)
    }

    private static func button(_ expression: OpenUIProgram.Expression) -> Button? {
        guard case .call("Button", let args) = expression, let label = args.first?.label,
              case .call(let name, let params) = args.dropFirst().first,
              params.count == 1, let value = params.first?.label else { return nil }
        switch name {
        case "@ToAssistant":
            return Button(label: label, action: .followUp(value))
        case "@OpenUrl":
            guard let url = URL(string: value), let scheme = url.scheme?.lowercased(),
                  ["https", "http"].contains(scheme), url.host?.isEmpty == false,
                  url.user == nil, url.password == nil else { return nil }
            return Button(label: label, action: .openURL(url))
        default:
            return nil
        }
    }
}

private extension OpenUIProgram.Expression {
    var chartNumber: Double? {
        guard case .number(let value) = self, abs(value) <= 1e15 else { return nil }
        return value
    }

    var items: [Self]? {
        if case .list(let values) = self { return values }
        return nil
    }

    var string: String? {
        if case .text(let value) = self { return value }
        return nil
    }

    var label: String? {
        guard let string, !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return string
    }

    var labels: [String]? {
        guard let items else { return nil }
        let values = items.compactMap(\.label)
        return values.count == items.count ? values : nil
    }

    var strings: [String]? {
        guard let items else { return nil }
        let values = items.compactMap(\.string)
        return values.count == items.count ? values : nil
    }

    var children: [OpenUIComponent.Child]? {
        items?.enumerated().compactMap { index, value in
            OpenUIComponent(value).map { .init(id: index, component: $0) }
        }
    }
}
