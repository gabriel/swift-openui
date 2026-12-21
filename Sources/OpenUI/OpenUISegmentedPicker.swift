import SwiftUI

struct OpenUISegmentedPicker: View {
    let label: String
    let options: [OpenUIComponent.Option]
    @Binding var selection: String

    var body: some View {
        Picker(label, selection: $selection) {
            ForEach(options) { option in
                Text(option.label).tag(option.id)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(maxWidth: 320, alignment: .leading)
    }
}
