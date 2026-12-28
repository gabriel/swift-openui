import SwiftUI

struct OpenUIMetric: View {
    let label: String
    let value: String
    let detail: String?
    let isDecorative: Bool

    var body: some View {
        GroupBox {
            if isDecorative {
                content
            } else {
                content.textSelection(.enabled)
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Text(value)
                .font(.title.weight(.semibold))
                .monospacedDigit()
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
