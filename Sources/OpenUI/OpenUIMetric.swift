import SwiftUI

struct OpenUIMetric: View {
    let label: String
    let value: String
    let detail: String?
    let isDecorative: Bool

    var body: some View {
        GroupBox(label) {
            if isDecorative {
                content
            } else {
                content.textSelection(.enabled)
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(.title, design: .rounded, weight: .semibold))
                .monospacedDigit()
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
