import SwiftUI

#if os(macOS)
struct OpenUITable: View {
    let columns: [String]
    let rows: [[String]]
    let numeric: Set<String>
    @State private var selection: Set<Int> = []
    @Environment(\.openUITableSearch) private var search

    private struct Row: Identifiable {
        let id: Int
        let values: [String]
    }

    private var tableHeight: CGFloat {
        if rows.isEmpty && search != nil { return 180 }
        // Include the inset table header and scroller clearance even for short lists.
        let visibleRows = min(rows.count, 10)
        return CGFloat(visibleRows) * 25 + 50
    }

    var body: some View {
        Table(rows.indices.map { Row(id: $0, values: rows[$0]) }, selection: $selection) {
            TableColumnForEach(columns.indices, id: \.self) { index in
                let title = columns[index]
                let number = numeric.contains(title)
                TableColumn(title) { (row: Row) in
                    Text(row.values.indices.contains(index) ? row.values[index] : "")
                        .monospacedDigit()
                }
                .width(min: number ? 82 : 100, ideal: number ? 120 : 220, max: number ? 160 : .infinity)
                .alignment(number ? .numeric : .leading)
            }
        }
        .tableStyle(.inset(alternatesRowBackgrounds: false))
        .frame(height: tableHeight)
        .overlay {
            if rows.isEmpty, let search {
                if search.isEmpty {
                    ContentUnavailableView("No results", systemImage: "tray")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
        .onChange(of: rows) { selection.removeAll() }
    }
}
#endif

package extension EnvironmentValues {
    @Entry var openUITableSearch: String? = nil
}
