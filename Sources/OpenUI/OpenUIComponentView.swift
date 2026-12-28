import Charts
import SwiftUI

struct OpenUIComponentView: View {
    var isNested = false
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
                } else if children.count == 2, case .labeledContent = children[0].component, case .button = children[1].component {
                    HStack(spacing: 12) { childViews(children) }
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
            OpenUISection(title: title) {
                if children.allSatisfy({ if case .labeledContent = $0.component { true } else { false } }) {
                    VStack(spacing: 0) {
                        ForEach(children) { child in
                            if child.id != children.first?.id { Divider() }
                            childView(child).frame(minHeight: 42)
                        }
                    }
                } else {
                    stack(children)
                }
            }
        case .heading(let title):
            selectable(Text(title).font(isNested ? .headline : .title2.weight(.semibold)).accessibilityAddTraits(.isHeader))
        case .metric(let label, let value, let detail):
            OpenUIMetric(label: label, value: value, detail: detail, isDecorative: isDecorative)
        case .text(let text):
            selectable(Text(text))
        case .labeledContent(let label, let value):
            LabeledContent(label) {
                selectable(Text(value).foregroundStyle(.secondary))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.vertical, 4)
        case .picker(let label, let binding, let options):
            OpenUISegmentedPicker(label: label, options: options, selection: Binding(
                get: { session.bindingText(for: binding) },
                set: { session.setValue(.string($0), for: binding) }
            ))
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
            OpenUISection(title: title) {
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
            }
        case .lineChart(let title, let xLabel, let yLabel, let series, let ticks):
            OpenUISection(title: title) {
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
                .chartXScale(domain: .automatic(includesZero: false), range: .plotDimension(startPadding: 10, endPadding: 14))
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
            }
        case .donutChart(let title, let points):
            OpenUISection(title: title) {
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
        VStack(alignment: .leading, spacing: isNested ? 12 : 18) {
            childViews(children)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func childViews(_ children: [OpenUIComponent.Child]) -> some View {
        ForEach(children, content: childView)
    }

    private func childView(_ child: OpenUIComponent.Child) -> some View {
        let nested: Bool
        switch component {
        case .stack: nested = isNested
        default: nested = true
        }
        return OpenUIComponentView(isNested: nested, component: child.component, allowsActions: allowsActions,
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

private extension EnvironmentValues {
    @Entry var openUIChartMinHeight: CGFloat = 0
}
