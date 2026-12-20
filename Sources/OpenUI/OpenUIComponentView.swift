import Charts
import SwiftUI

struct OpenUIComponentView: View {
    let component: OpenUIComponent
    let allowsActions: Bool
    let isDecorative: Bool
    let session: OpenUISession
    let onAction: (OpenUIAction) -> Void
    @Environment(\.openUIChartMinHeight) private var chartMinHeight

    var body: some View {
        switch component {
        case .stack(let children):
            stack(children)
        case .grid(let children):
            let buttons = children.allSatisfy { if case .button = $0.component { true } else { false } }
            let metrics = children.allSatisfy { if case .metric = $0.component { true } else { false } }
            ViewThatFits(in: .horizontal) {
                if children.count == 2, case .picker = children[0].component, case .button = children[1].component {
                    HStack(spacing: 16) {
                        childView(children[0])
                        Spacer()
                        childView(children[1])
                    }
                } else if buttons {
                    HStack(spacing: 8) { childViews(children) }
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(children) { child in
                            childView(child)
                                .frame(minWidth: metrics ? 160 : 190, maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                    .environment(\.openUIChartMinHeight, 220)
                }
                if metrics {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                        childViews(children)
                    }
                } else {
                    stack(children)
                }
            }
        case .card(let title, let children):
            GroupBox {
                stack(children)
            } label: {
                Text(title)
            }
        case .heading(let title):
            selectable(Text(title).font(.headline).accessibilityAddTraits(.isHeader))
        case .metric(let label, let value, let detail):
            GroupBox {
                VStack(alignment: .leading, spacing: 4) {
                    selectable(Text(value).font(.system(.title, design: .rounded, weight: .semibold)).monospacedDigit())
                    if let detail {
                        selectable(Text(detail).font(.caption).foregroundStyle(.secondary))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Text(label)
            }
        case .text(let text):
            selectable(Text(text))
        case .labeledContent(let label, let value):
            LabeledContent(label) {
                selectable(Text(value).foregroundStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(4)
        case .picker(let label, let binding, let options):
            Picker(label, selection: Binding(
                get: { session.bindingText(for: binding) },
                set: { session.setValue(.string($0), for: binding) }
            )) {
                ForEach(options) { option in
                    Text(option.label).tag(option.id)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 320, alignment: .leading)
            .disabled(!allowsActions || isDecorative)
        case .table(let columns, let rows, let numeric):
            #if os(macOS)
            OpenUITable(columns: columns, rows: rows, numeric: numeric)
            #else
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    GridRow {
                        tableCells(columns, header: true)
                    }
                    Divider().gridCellUnsizedAxes(.horizontal)
                    ForEach(rows.indices, id: \.self) { index in
                        GridRow { tableCells(rows[index], header: false) }
                    }
                }
                .padding(.bottom, 4)
            }
            #endif
        case .barChart(let title, let points):
            GroupBox {
                Chart(points.indices, id: \.self) { index in
                    let point = points[index]
                    BarMark(
                        xStart: .value(title, min(0, point.value)),
                        xEnd: .value(title, max(0, point.value)),
                        y: .value("Category", Double(points.count - index - 1)),
                        height: .fixed(14)
                    )
                    .accessibilityLabel(Text(point.label))
                    .accessibilityValue(Text(point.value.formatted()))
                }
                .chartXAxis {
                    AxisMarks(preset: .aligned, position: .bottom) {
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel()
                    }
                }
                .chartXScale(range: .plotDimension(startPadding: 12, endPadding: 22))
                .chartYScale(domain: -0.5...(Double(points.count) - 0.5))
                .chartYAxis {
                    AxisMarks(position: .leading, values: points.indices.map(Double.init)) { tick in
                        if let position = tick.as(Double.self) {
                            let index = points.count - Int(position) - 1
                            AxisValueLabel {
                                Text(points[index].label)
                                    .lineLimit(1)
                                    .frame(maxWidth: 100, alignment: .trailing)
                            }
                        }
                    }
                }
                .frame(height: max(100, chartMinHeight, CGFloat(points.count) * 23 + 28))
            } label: {
                Text(title)
            }
        case .lineChart(let title, let xLabel, let yLabel, let series, let ticks):
            GroupBox {
                Chart {
                    ForEach(series.indices, id: \.self) { index in
                        let entry = series[index]
                        ForEach(entry.points.indices, id: \.self) { pointIndex in
                            let point = entry.points[pointIndex]
                            LineMark(
                                x: .value(xLabel, point.x),
                                y: .value(yLabel, point.y),
                                series: .value("Series", entry.label)
                            )
                            .foregroundStyle(by: .value("Series", entry.label))
                            .symbol(by: .value("Series", entry.label))
                        }
                    }
                }
                .chartXScale(domain: .automatic(includesZero: false))
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis {
                    if ticks.isEmpty {
                        AxisMarks()
                    } else {
                        AxisMarks(preset: .aligned, values: ticks.keys.sorted()) { tick in
                            AxisGridLine()
                            AxisTick()
                            if let x = tick.as(Double.self), let label = ticks[x] {
                                AxisValueLabel { Text(label) }
                            }
                        }
                    }
                }
                .chartXAxisLabel(xLabel)
                .chartYAxisLabel(yLabel)
                .padding(.horizontal, ticks.isEmpty ? 0 : 12)
                .frame(height: 230)
            } label: {
                Text(title)
            }
        case .donutChart(let title, let points):
            GroupBox {
                Chart(points.indices, id: \.self) { index in
                    let point = points[index]
                    SectorMark(
                        angle: .value(title, point.value),
                        innerRadius: .ratio(0.62),
                        angularInset: 2
                    )
                    .cornerRadius(4)
                    .foregroundStyle(by: .value("Category", point.label))
                    .accessibilityLabel(Text(point.label))
                    .accessibilityValue(Text(point.value.formatted()))
                }
                .frame(height: 220)
            } label: {
                Text(title)
            }
        case .disclosure(let title, let children):
            DisclosureGroup {
                stack(children).padding(.top, 6)
            } label: {
                Text(title)
            }
        case .button(let button):
            actionControl(button)
        case .form(let title, let fields, let submit):
            OpenUIForm(title: title, fields: fields, submit: submit,
                       allowsActions: allowsActions && !isDecorative, session: session, onAction: onAction)
        case .field(let field):
            OpenUIStandaloneField(field: field, session: session)
                .disabled(!allowsActions || isDecorative)
        }
    }

    private func stack(_ children: [OpenUIComponent.Child]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            childViews(children)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func childViews(_ children: [OpenUIComponent.Child]) -> some View {
        ForEach(children, content: childView)
    }

    private func childView(_ child: OpenUIComponent.Child) -> some View {
        OpenUIComponentView(component: child.component, allowsActions: allowsActions,
                            isDecorative: isDecorative, session: session, onAction: onAction)
    }

    @ViewBuilder
    private func selectable<V: View>(_ view: V) -> some View {
        if isDecorative {
            view
        } else {
            view.textSelection(.enabled)
        }
    }

    private func tableCells(_ cells: [String], header: Bool) -> some View {
        ForEach(cells.indices, id: \.self) { index in
            selectable(Text(cells[index]).fontWeight(header ? .semibold : .regular))
                .frame(maxWidth: 260, alignment: .leading)
                .accessibilityAddTraits(header ? .isHeader : [])
        }
    }

    @ViewBuilder
    private func actionControl(_ button: OpenUIComponent.Button) -> some View {
        Group {
            switch button.action {
            case .followUp, .program:
                Button {
                    Task { await session.perform(button.action, onAction: onAction) }
                } label: {
                    Text(button.label)
                }
            case .openURL(let url):
                Button {
                    Task { await session.perform(button.action, onAction: onAction) }
                } label: {
                    Label(button.label, systemImage: "arrow.up.right")
                }
                .help(url.absoluteString)
            }
        }
        .openUIControlStyle(prominent: button.isSelected)
        .accessibilityAddTraits(button.isSelected ? .isSelected : [])
        .disabled(!allowsActions || isDecorative)
    }
}

private struct OpenUIForm: View {
    let title: String
    let fields: [OpenUIComponent.Field]
    let submit: OpenUIComponent.Button
    let allowsActions: Bool
    let session: OpenUISession
    let onAction: (OpenUIAction) -> Void
    @State private var edits: [Int: String] = [:]

    @FocusState private var focusedField: Int?

    var body: some View {
        GroupBox(title) {
            VStack(alignment: .trailing, spacing: 12) {
                Form {
                    ForEach(fields.indices, id: \.self) { index in
                        let field = fields[index]
                        LabeledContent(field.label) {
                            TextField(field.label, text: Binding(
                                get: { value(at: index) },
                                set: { setValue($0, at: index) }
                            ), prompt: Text(""))
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: field.isAmount ? 132 : .infinity)
                            .focused($focusedField, equals: index)
                            .onSubmit {
                                if index + 1 < fields.count {
                                    focusedField = index + 1
                                } else {
                                    submitForm()
                                }
                            }
                        }
                    }
                }
                .formStyle(.columns)
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(submit.label, action: submitForm)
                    .openUIControlStyle(prominent: true)
            }
            .padding(8)
        }
        .disabled(!allowsActions)
    }

    private func submitForm() {
        guard allowsActions else { return }
        Task {
            await session.perform(submit.action, fields: {
                fields.indices.map { index in
                    OpenUIFieldValue(label: fields[index].label, value: value(at: index))
                }
            }, onAction: onAction)
        }
    }

    private func value(at index: Int) -> String {
        let field = fields[index]
        if let name = field.binding { return session.bindingText(for: name) }
        return edits[index] ?? field.initialValue
    }

    private func setValue(_ value: String, at index: Int) {
        if let name = fields[index].binding {
            session.setValue(.string(value), for: name)
        } else {
            edits[index] = value
        }
    }
}

private struct OpenUIStandaloneField: View {
    let field: OpenUIComponent.Field
    let session: OpenUISession
    @State private var edit: String?

    var body: some View {
        TextField(field.label, text: Binding(
            get: {
                if let name = field.binding { return session.bindingText(for: name) }
                return edit ?? field.initialValue
            },
            set: {
                if let name = field.binding { session.setValue(.string($0), for: name) }
                else { edit = $0 }
            }
        ))
        .textFieldStyle(.roundedBorder)
        .frame(maxWidth: field.isAmount ? 132 : .infinity)
    }
}

package extension View {
    @ViewBuilder
    func openUIControlStyle(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, iOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
            } else {
                buttonStyle(.glass)
            }
        } else if prominent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }
}

private extension EnvironmentValues {
    @Entry var openUIChartMinHeight: CGFloat = 0
}
