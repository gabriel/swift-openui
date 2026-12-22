import SwiftUI

package extension View {
    @ViewBuilder
    func openUIControlStyle(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, iOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent).controlSize(.large)
            } else {
                buttonStyle(.glass).controlSize(.large)
            }
        } else if prominent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    func openUIInputStyle() -> some View {
        if #available(macOS 26.0, iOS 26.0, *) {
            textFieldStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .glassEffect(.regular, in: .rect(cornerRadius: 10))
        } else {
            textFieldStyle(.roundedBorder)
        }
    }
}
