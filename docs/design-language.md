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
