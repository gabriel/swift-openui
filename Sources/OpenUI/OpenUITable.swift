import SwiftUI

#if os(macOS)
struct OpenUITable: View {
    let columns: [String]
    let rows: [[String]]
    let numeric: Set<String>
    @State private var selection: Set<Int> = []
    @Environment(\.openUITableMinHeight) private var minimumHeight
    @Environment(\.openUITableSearch) private var search

    private struct Row: Identifiable {
        let id: Int
        let values: [String]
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
        .frame(height: max(minimumHeight, CGFloat(min(rows.count, 10)) * 28 + 38))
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
    @Entry var openUITableMinHeight: CGFloat = 0
    @Entry var openUITableSearch: String? = nil
}
