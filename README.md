# Swift OpenUI

A dependency-free Swift package for rendering [OpenUI Lang](https://www.openui.com/docs/openui-lang)
with SwiftUI and Swift Charts. The built-in library supports cards, responsive
rows, metrics, tables, bar and line charts, donut charts, disclosures, buttons,
and forms. Buttons use native Liquid Glass on macOS 26 and iOS 26 and native
bordered styles on earlier supported versions.

## Add to an app

Use Swift 6.2 or later with the macOS 26 or iOS 26 SDK. The package deploys to
macOS 15 and iOS 18. Add the following dependency and link the `OpenUI` product.

```swift
.package(url: "https://github.com/rel-me/swift-openui.git", from: "0.1.0")
```

Append `OpenUILibrary.modelInstructions` to your model's system prompt. Pass
the accumulated response and streaming state to `OpenUIResponseView`.

```swift
import OpenUI
import SwiftUI

struct GeneratedReply: View {
    let response: String
    let isStreaming: Bool
    @Binding var draft: String
    @Environment(\.openURL) private var openURL

    var body: some View {
        OpenUIResponseView(response, isStreaming: isStreaming) { action in
            switch action {
            case .followUp(let message, let fields):
                draft = ([message] + fields.map { "\($0.label) — \($0.value)" }).joined(separator: "\n")
            case .openURL(let url):
                openURL(url)
            }
        }
    }
}
```

Use `format: .program` for a standalone program. The default mode recognizes
`openui-lang` fences alongside ordinary Markdown. Provide a `fallback` view to
reuse your app's Markdown renderer. The host decides what to do with each
typed action. Follow-up actions include form field values. Actions remain
disabled until generation finishes.

This initial release implements the component and action signatures in
[OpenUILibrary.swift](Sources/OpenUI/OpenUILibrary.swift). Queries, mutations,
reactive state, and incremental editing are outside its scope. The renderer
can recover a misplaced form submit button when it is the last item in the
field list and the submit slot contains a follow-up action. It uses the
button's own label and action.

## Native demo gallery

Run `swift run OpenUIDemos` on macOS. **Sales Dashboard** shows revenue KPIs,
a comparative trend, channel mix, and top products. **F1 Dashboard** shows race
metrics, final-stint lap times, classifications, and strategy. The gallery
uses synthetic data and runs offline. **Replay stream** shows how controls fill
in as OpenUI statements arrive. Click a generated button to try the follow-up
draft.

![Sales Dashboard in OpenUI Demos for macOS, showing revenue KPIs, revenue trends, channel mix, and best sellers](docs/images/sales-dashboard.png)

![F1 Dashboard in OpenUI Demos for macOS, showing race metrics, final-stint lap times, classifications, and tire strategy](docs/images/f1-dashboard.png)

The gallery takes inspiration from the [OpenUI Sales Dashboard](https://www.openui.com/demo/sales-dashboard)
and [F1 Dashboard](https://www.openui.com/demo/f1-dashboard). Parser and renderer
code originated in [Fritz](https://github.com/rel-me/fritz/pull/235). The package
is licensed under AGPL-3.0.
