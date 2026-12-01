import Charts
import SwiftUI

struct OpenUIComponentView: View {
    let component: OpenUIComponent
    let allowsActions: Bool
    let isDecorative: Bool
    let onAction: (OpenUIAction) -> Void
    @Environment(\.openUIChartMinHeight) private var chartMinHeight

    var body: some View {
        switch component {
        case .stack(let children):
            stack(children)
        case .grid(let children):
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(children) { child in
                        childView(child)
                            .frame(minWidth: 190, maxWidth: .infinity, alignment: .topLeading)
                    }
                }
                .environment(\.openUIChartMinHeight, 220)
                stack(children)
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
        case .table(let columns, let rows):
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
        case .lineChart(let title, let xLabel, let yLabel, let series):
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
                .chartXAxisLabel(xLabel)
                .chartYAxisLabel(yLabel)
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
                       allowsActions: allowsActions && !isDecorative, onAction: onAction)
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
                            isDecorative: isDecorative, onAction: onAction)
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
            case .followUp(let message):
                Button {
                    onAction(.followUp(message: message, fields: []))
                } label: {
                    Text(button.label)
                }
            case .openURL(let url):
                Button {
                    onAction(.openURL(url))
                } label: {
                    Label(button.label, systemImage: "arrow.up.right")
                }
                .help(url.absoluteString)
            }
        }
        .openUIControlStyle()
        .disabled(!allowsActions || isDecorative)
    }
}

private struct OpenUIForm: View {
    let title: String
    let fields: [OpenUIComponent.Field]
    let submit: OpenUIComponent.Button
    let allowsActions: Bool
    let onAction: (OpenUIAction) -> Void
    @State private var edits: [Int: String] = [:]

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    ForEach(fields.indices, id: \.self) { index in
                        let field = fields[index]
                        GridRow {
                            Text(field.label).accessibilityHidden(true)
                            TextField(text: Binding(
                                get: { value(at: index) },
                                set: { edits[index] = $0 }
                            )) {
                                Text(field.label)
                            }
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                        }
                    }
                }
                Button {
                    guard case .followUp(let message) = submit.action else { return }
                    let values = fields.indices.map { index in
                        OpenUIFieldValue(label: fields[index].label, value: value(at: index))
                    }
                    onAction(.followUp(message: message, fields: values))
                } label: {
                    Text(submit.label)
                }
                .openUIControlStyle(prominent: true)
            }
        } label: {
            Text(title)
        }
        .disabled(!allowsActions)
    }

    private func value(at index: Int) -> String {
        edits[index] ?? fields[index].initialValue
    }
}

private extension View {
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
