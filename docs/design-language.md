# Views within views

Every component is a view. A view can contain other views and still be useful on its own. Choose a name for the job it does. A summary can be a whole preview in the gallery and a small part of a dashboard.

| Role | Responsibility | Example |
| --- | --- | --- |
| Component | Display one concept or offer one interaction through a small set of inputs. | A metric takes a label, a value and optional detail. |
| Pattern | Arrange views to solve a recurring problem. | A progress summary pairs completed and remaining counts. |
| Screen | Connect the views for a task to shared state and actions. | A launch review lets someone finish or reopen a task. |

These roles describe how a view is used. They require no extra protocols or fixed nesting depth. A screen can use a button directly. A pattern can contain another pattern.

## Follow one value

Open **Design System → Design Language**. Complete the review, then select **Pattern** and **Component**. The same completed count appears in each context. Edit the metric in isolation and return to **Screen** to see its new detail. Undo removes the detail and keeps the count.

```text
Launch review
├── Project heading
├── Progress summary
│   ├── Completed metric
│   └── Remaining metric
└── Review card
    ├── Status row
    └── Review button
```

The [example program](../Sources/OpenUIDemos/DesignLanguage.swift) defines the metric once. The summary references it by name. The screen references the summary. The button updates one value, `$reviewed`, which drives both counts and the review status.

## Building a view

- Give a view the smallest inputs that let it work on its own. [OpenUIMetric](../Sources/OpenUI/OpenUIMetric.swift) can display a sales total or a task count without knowing either workflow.
- Keep shared state with the closest common owner. Pass a value for display, a binding for editing, or a closure for an action. Keep temporary presentation state such as focus inside the view that uses it.
- Keep the session at the rendering boundary when a child only needs a binding. [OpenUIComponentView](../Sources/OpenUI/OpenUIComponentView.swift) connects a named variable to [OpenUISegmentedPicker](../Sources/OpenUI/OpenUISegmentedPicker.swift). The picker only needs its label, options and selection.
- Let the parent arrange its children. Let each child own its internal spacing and typography. Prefer system text styles, semantic colors and standard controls. Check the composition with the source inspector open.
- Give a repeated composition a name when it expresses a useful idea. Start with a local view or named OpenUI expression. Promote it to a shared component when another screen needs the same behavior.

## Materials and controls

Use the system sidebar, toolbar, search field and inspector. Let macOS handle the window chrome, selection, contrast and transparency. Keep charts, tables and read-only groups on standard content surfaces. See [Apple’s materials guidance](https://developer.apple.com/design/human-interface-guidelines/materials).

On macOS 26 and iOS 26 or later, the gallery extends the glass treatment to inline controls as a project preference. Apple generally reserves Liquid Glass for the control and navigation layer. Use the system glass button styles for actions. Reserve the prominent style for the primary action. Keep a native [segmented picker](https://developer.apple.com/design/human-interface-guidelines/segmented-controls) for a short set of related choices. Apply the [SwiftUI glass effect](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) to the picker and the padded text field. Earlier systems use native bordered buttons, segmented pickers and rounded text fields.

## Forms and values

Follow the grouped rows in [Swift Forms UI](https://github.com/gabriel/swift-forms-ui). Use [GallerySheet](../Sources/OpenUIDemos/GalleryForm.swift) for application edits. Keep drafts local until submission. Escape discards the draft and a failed save keeps the sheet open for correction. Use inline fields when the control itself is the example and its preview needs to stay visible. The renderer uses SwiftUI rows so an inline form fits inside its parent’s scroll view and the library stays dependency-free.

- Give each group a short title. Use a persistent leading [field label](https://developer.apple.com/design/human-interface-guidelines/text-fields) and align controls on the trailing edge. Keep amounts compact and give names more room.
- Allow at least 42 points per row and let rows grow with their contents. Use inset dividers between adjacent rows. Apply the same spacing to groups of read-only values.
- Put the primary action below the group. Return advances through fields and submits from the last one. Keep submission and validation in the parent so a reusable field only needs its label, value and editing behavior.

## Content width

Use [GalleryContainer](../Sources/OpenUIDemos/GalleryPresentation.swift) to center examples and follow-ups at up to 600 points, tables at 760 points and dashboards at 1040 points. Let the container shrink with the window or inspector. Size short tables to their rows and let longer lists scroll.

## Typography and spacing

Use the system semibold title 2 for the page heading. Use a headline for section titles, body text for rows and secondary text for supporting details. Keep metric labels and values together. Use [OpenUISection](../Sources/OpenUI/OpenUISection.swift) for titled groups, charts and inline forms. Allow 18 points between page sections, 8 points between section headings and groups, and 12 points between related items within a section.
