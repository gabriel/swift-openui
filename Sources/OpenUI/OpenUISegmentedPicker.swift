import SwiftUI

struct OpenUISegmentedPicker: View {
    let label: String
    let options: [OpenUIComponent.Option]
    @Binding var selection: String

    var body: some View {
        if #available(macOS 26.0, iOS 26.0, *) {
            picker
                .controlSize(.large)
                .glassEffect(.regular)
        } else {
            picker
        }
    }

    private var picker: some View {
        Picker(label, selection: $selection) {
            ForEach(options) { option in
                Text(option.label).tag(option.id)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}
