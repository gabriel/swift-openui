# Swift OpenUI

A dependency-free Swift library for rendering [OpenUI Lang](https://www.openui.com/docs/openui-lang)
with SwiftUI and Swift Charts. The built-in library supports cards, responsive
rows, metrics, tables, bar and line charts, donut charts, disclosures, buttons,
and forms. Buttons, segmented pickers and text inputs use system Liquid Glass
on macOS 26 and iOS 26 or later. Older versions use native control styles.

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
            case .followUp(let message, let fields, _):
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

## Reactive programs and tools

Use `OpenUISession` to keep a program alive across interactions and edits, and
render it with `OpenUIProgramView`. Register async query and mutation handlers
by name. Each handler receives a dictionary of `OpenUIValue` values and returns
an `OpenUIValue`. Include the available tool names and argument shapes alongside
`OpenUILibrary.modelInstructions` when prompting the model.

```swift
import OpenUI
import SwiftUI

struct InventoryView: View {
    @State private var session: OpenUISession?

    var body: some View {
        if let session {
            OpenUIProgramView(session)
        } else {
            ProgressView().task { session = makeSession() }
        }
    }

    private func makeSession() -> OpenUISession {
        OpenUISession(
            """
            root = Stack([filter, Heading("Available: " + inventory.count)])
            $warehouse = "west"
            filter = Field("Warehouse", $warehouse)
            inventory = Query("inventory", {warehouse: $warehouse}, {count: 0})
            """,
            tools: OpenUITools(queries: [
                "inventory": { args in
                    .object(["count": .number(args["warehouse"] == .string("west") ? 12 : 4)])
                }
            ])
        )
    }
}
```

- Passing a `$variable` directly to `Field` binds its text in both directions.
  `@Set` and `@Reset` update state from buttons. Observe `session.stateValues`
  or supply `initialState` when restoring a program.
- Queries run when the program finishes streaming. They show defaults before
  the first result and keep the previous result during a refetch. A query can
  depend on state or another query, and a fourth argument sets a refresh
  interval in seconds. The host can observe `session.queryStatuses`.
- Mutations run through `@Run(name)` from a control. An
  `Action([@Run(save), @Run(list), @Reset($title)])` waits for the mutation,
  refreshes the query, and resets the field. Failure stops the action list.
  Read the mutation's `.status`, `.data`, or `.error` in the program.
  Handlers own argument validation and authorization.
- Pass accumulated source to `updateProgram(_:isStreaming:)` while streaming a
  standalone program. Each `OpenUIResponseView` fence also has a session and
  accepts the same `tools:` registry. Use `replaceProgram` to start a new
  standalone interface with fresh state.
- For incremental editing, send `session.source` and
  `OpenUILibrary.editingInstructions` as context when requesting an edit. Once
  the patch has finished, pass it to `session.applyPatch(_:)` as raw source or
  a single `openui-lang` or `openui` fence. It replaces or adds assignments by name,
  deletes statements assigned `null`, and keeps live state and unchanged
  tool results. The method returns whether the merge succeeded.

See [OpenUILibrary.swift](Sources/OpenUI/OpenUILibrary.swift) for the native
component signatures and actions this package exposes.

## Native demo gallery

Run `./Scripts/run-demos.sh` on macOS. The sidebar opens to **Design System**.
Start with [Design Language](docs/design-language.md) to see one view in isolation,
in a reusable pattern and on a complete screen. Open the source inspector to
see the OpenUI program behind each example.

In **Layout**, resize the window to see how the grid arranges metrics and cards.

![Layout shows two metrics above side-by-side Design and Engineering cards, with the layout explanation expanded.](docs/images/layout.png)

In **Controls**, switch the format to CSV. The draft file name updates
immediately. Select **Apply** to update the saved name.

![Controls shows a segmented picker, a file name field and an Apply button. The draft is Weekly report.csv and the applied file is Weekly report.pdf.](docs/images/controls.png)

You can also resize columns in **Tables** or compare series in **Charts**.

**Applications** contains five examples that combine these components. The
four dashboard and planning demos use reactive queries and mutations.
Notifications connects an OpenUI program to native SwiftUI controls.
The per-demo toolbar edit
applies a preset OpenUI patch. Undo it to restore the layout while keeping the
current filter and saved data.

| Demo | Try it | Layout edit |
| --- | --- | --- |
| **Sales Dashboard** | Switch half-years to reload revenue, charts and best sellers. Save a revenue target for the selected period. | Add a revenue-versus-target comparison. |
| **F1 Dashboard** | Switch between Silverstone and Spa. Save a strategy note for the selected race. | Add a chart of the final-stint pace gap. |
| **Ticket Tracker** | Filter open tickets, search by title, and add a ticket. | Add a count of the current results. |
| **Trip Planner** | Switch itinerary days and add a stop with an estimated cost. | Add the daily budget and stop count. |
| **Notifications** | Choose **Edit notifications**, change the digest frequency or mentions, and save to update the preview. | Add a project activity chart. |

On macOS, press **Command-F** in Ticket Tracker to search by title. In a
form, **Return** advances to the next field or submits from the last field.
The tables support row selection and resizable columns.

The demo target uses [SwiftUIRoutes](https://github.com/gabriel/swiftui-routes)
to open the notification sheet locally, [FormsUI](https://github.com/gabriel/swift-forms-ui)
for the grouped controls, and [ToastUI](https://github.com/gabriel/swift-toast)
for the macOS save confirmation. Cancel discards the draft. Replay resets
notification preferences to their defaults.

The sales, race and trip follow-ups open an editable draft. Submit shows a
preset offline reply for the selected scenario. Dismiss closes the draft or reply.

Hover over a toolbar icon to see its action. **Show OpenUI source** opens the
current program and last patch in a resizable inspector on the right. The
inspector stays open as you switch demos.
**Replay** rebuilds the initial program line by line with the same
demo data, including changes saved during the current visit. The tools use
in-memory fixtures and run offline. Selecting another demo resets that visit's
state.

The gallery takes inspiration from the [OpenUI Sales Dashboard](https://www.openui.com/demo/sales-dashboard)
[F1 Dashboard](https://www.openui.com/demo/f1-dashboard), and
[Trip Planner](https://www.openui.com/demo/trip-planner/planner). Parser and renderer
code originated in [Fritz](https://github.com/rel-me/fritz/pull/235). The package
is licensed under AGPL-3.0.
