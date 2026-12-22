import Foundation
import Testing
@testable import OpenUI

@MainActor
struct OpenUISessionTests {
    @Test func sharedMetricReflectsEditsAcrossCompositionLevels() {
        let session = OpenUISession("""
            root = Stack([preview])
            $isolated = false
            $reviewed = false
            preview = $isolated ? completed : summary
            summary = Grid([completed, Metric("Remaining", $reviewed ? "0" : "1")])
            completed = Metric("Completed", $reviewed ? "8" : "7")
            """)

        func preview() -> OpenUIComponent? {
            guard case .stack(let children) = session.root.flatMap(OpenUIComponent.init) else { return nil }
            return children.first?.component
        }

        session.setValue(.bool(true), for: "$reviewed")
        session.setValue(.bool(true), for: "$isolated")
        #expect(session.applyPatch(#"completed = Metric("Completed", $reviewed ? "8" : "7", "Of 8 tasks")"#))
        guard case .metric("Completed", "8", "Of 8 tasks") = preview() else {
            Issue.record("Expected the edited metric in isolation")
            return
        }
        session.setValue(.bool(false), for: "$isolated")
        guard case .grid(let items) = preview(),
              case .metric("Completed", "8", "Of 8 tasks") = items.first?.component else {
            Issue.record("Expected the same metric inside the summary")
            return
        }
        #expect(session.applyPatch(#"completed = Metric("Completed", $reviewed ? "8" : "7")"#))
        guard case .grid(let restored) = preview(),
              case .metric("Completed", "8", nil) = restored.first?.component else {
            Issue.record("Undo should preserve the completed count")
            return
        }
    }

    @Test func stateBindingsAndActionsUseCurrentValuesInOrder() async throws {
        let session = OpenUISession("""
            $title = "Draft"
            $visible = false
            root = Stack([field, echo, toggle])
            field = Field("Title", $title)
            echo = $visible
                ? TextContent("Title: " + $title)
                : null
            toggle = Button("Show", Action([@Set($visible, true), @ToAssistant($title, {visible: $visible})]))
            """, initialState: ["$title": .string("Restored")])

        guard case .stack(let initial) = session.root.flatMap(OpenUIComponent.init),
              case .field(let field) = initial.first?.component,
              case .button(let button) = initial.last?.component else {
            Issue.record("Expected a bound field and a button")
            return
        }
        #expect(field.binding == "$title")
        #expect(field.initialValue == "Restored")
        #expect(initial.count == 2)

        session.setValue(.string("Edited"), for: "$title")
        var events: [OpenUIAction] = []
        await session.perform(button.action, onAction: { events.append($0) })
        #expect(events == [.followUp(message: "Edited", fields: [], context: .object(["visible": .bool(true)]))])

        guard case .stack(let rendered) = session.root.flatMap(OpenUIComponent.init),
              case .text(let message) = rendered[1].component else {
            Issue.record("Expected the conditional content")
            return
        }
        #expect(message == "Title: Edited")
        try await session.perform(action("@Reset($title, $visible)"))
        #expect(session.stateValues == ["$title": .string("Draft"), "$visible": .bool(false)])
    }

    @Test func queriesWaitForTheStreamAndDependenciesAndDiscardStaleResponses() async throws {
        let parent = ControlledTool()
        let child = ControlledTool()
        let program = """
            $filter = "first"
            current = {filter: $filter}
            parent = Query("parentTool", current, {id: "default"})
            child = Query("childTool", {id: parent.id}, {title: "Loading"})
            root = Heading(child.title)
            """
        let session = OpenUISession(program + "\n", isStreaming: true, tools: .init(queries: [
            "parentTool": { await parent.run($0) },
            "childTool": { await child.run($0) },
        ]))
        #expect(session.value(for: "child") == .object(["title": .string("Loading")]))
        #expect(session.queryStatuses.isEmpty)

        session.updateProgram(program, isStreaming: false)
        #expect(session.queryStatuses == ["parent": .loading, "child": .waiting])
        try await until { await parent.callCount == 1 }
        session.setValue(.string("second"), for: "$filter")
        try await until { await parent.callCount == 2 }
        #expect(await parent.arguments == [["filter": .string("first")], ["filter": .string("second")]])

        await parent.finish(1, with: .object(["id": .string("new")]))
        try await until { await child.callCount == 1 }
        #expect(await child.arguments == [["id": .string("new")]])
        await child.finish(0, with: .object(["title": .string("Current")]))
        try await until { session.queryStatuses["child"] == .success }
        await parent.finish(0, with: .object(["id": .string("old")]))
        #expect(session.value(for: "parent") == .object(["id": .string("new")]))
        #expect(session.value(for: "child") == .object(["title": .string("Current")]))
    }

    @Test func queriesRefreshAndCyclesStayBlocked() async throws {
        let tool = ControlledTool()
        let session = OpenUISession("""
            root = Heading("Dashboard")
            cyclic1 = Query("read", {value: cyclic2}, "a")
            cyclic2 = Query("read", {value: cyclic1}, "b")
            waiting = Query("read", {value: cyclic1}, "c")
            refresh = Query("read", {}, "default", 0.1)
            """, tools: .init(queries: ["read": { await tool.run($0) }]))

        guard case .failure = session.queryStatuses["cyclic1"],
              case .failure = session.queryStatuses["cyclic2"] else {
            Issue.record("Expected cycle diagnostics")
            return
        }
        #expect(session.queryStatuses["waiting"] == .waiting)
        try await until { await tool.callCount == 1 }
        await tool.finish(0, with: .string("first"))
        try await until { await tool.callCount == 2 }
        #expect(session.queryStatuses["refresh"] == .refreshing)
        #expect(session.value(for: "refresh") == .string("first"))
        session.replaceProgram(#"root = Heading("Replacement")"#)
        await tool.finish(1, with: .string("second"))
        #expect(session.queryStatuses.isEmpty)
    }

    @Test func sheetRestoresRejectedDraftAndRunsResetOnSuccess() async {
        let session = OpenUISession("""
            root = Form("Ticket", [Field("Title", $title)], Button("Add", Action([@Run(create), @Reset($title)])))
            $title = ""
            create = Mutation("writer", {title: $title})
            """, tools: .init(mutations: ["writer": { args in
                if args["title"] == .string("invalid") { throw SaveError.invalid }
                return .object(args)
            }]))
        session.setValue(.string("Original"), for: "$title")
        guard case .form(let title, let fields, let button) = session.root.flatMap(OpenUIComponent.init) else {
            Issue.record("Missing ticket form")
            return
        }
        let request = OpenUIFormRequest(title: title, fields: fields, button: button, session: session, onAction: { _ in })
        #expect(await request.submit(["invalid"], mutation: "create") == "Invalid title")
        #expect(request.values == ["Original"])
        #expect(await request.submit(["Fixed"], mutation: "create") == nil)
        #expect(request.values == [""])
    }

    @Test func mutationsRequireAnActionAndStopTheChainOnError() async throws {
        let writer = ControlledTool()
        let reader = ControlledTool()
        let session = OpenUISession("""
            root = Heading("Save")
            $title = ""
            save = Mutation("writer", {title: $title})
            list = Query("reader", {}, [])
            """, tools: .init(queries: [
                "reader": { await reader.run($0) },
            ], mutations: [
                "writer": { args in
                    guard args["title"] != .string("invalid") else { throw SaveError.invalid }
                    return await writer.run(args)
                },
            ]))
        #expect(session.value(for: "save") == status("idle"))
        try await until { await reader.callCount == 1 }
        await reader.finish(0, with: .array([]))
        try await until { session.queryStatuses["list"] == .success }

        let submit = try action("Action([@Run(save), @Run(list), @Reset($title)])")
        session.setValue(.string("invalid"), for: "$title")
        await session.perform(submit)
        #expect(session.value(for: "save") == status("error", error: .string("Invalid title")))
        #expect(session.value(for: "$title") == .string("invalid"))
        #expect(await reader.callCount == 1)

        session.setValue(.string("New"), for: "$title")
        let run = Task { await session.perform(submit) }
        try await until { await writer.callCount == 1 }
        #expect(session.value(for: "save") == status("loading"))
        await session.perform(submit)
        #expect(await writer.arguments == [["title": .string("New")]])
        await writer.finish(0, with: .number(42))
        await run.value
        #expect(session.value(for: "save") == status("success", data: .number(42)))
        #expect(session.value(for: "$title") == .string(""))
        try await until { await reader.callCount == 2 }
        await reader.finish(1, with: .array([.number(42)]))
        try await until { session.value(for: "list") == .array([.number(42)]) }
    }

    @Test func patchesAreAtomicAndKeepStateAndUnchangedQueries() async throws {
        let reader = ControlledTool()
        let session = OpenUISession("""
            root = Stack([heading, old])
            $draft = "Initial"
            $retired = "Keep this value"
            queryArgs = {id: 1}
            read = Query("reader", queryArgs, {count: 0})
            heading = Heading($draft)
            old = TextContent("Previous")
            """, tools: .init(queries: ["reader": { await reader.run($0) }]))
        try await until { await reader.callCount == 1 }
        await reader.finish(0, with: .object(["count": .number(3)]))
        try await until { session.queryStatuses["read"] == .success }

        session.setValue(.string("Live edit"), for: "$draft")
        #expect(session.applyPatch("""
            Here is the revised layout.

            ```openui
            root = Stack([heading, count])
            count = Metric(
                "Tickets",
                "" + read.count
            )
            $draft = "New default"
            $retired = null
            ```
            """))
        #expect(session.value(for: "$draft") == .string("Live edit"))
        #expect(session.value(for: "$retired") == .string("Keep this value"))
        #expect(session.value(for: "read") == .object(["count": .number(3)]))
        #expect(session.value(for: "queryArgs") == .object(["id": .number(1)]))
        #expect(session.queryStatuses["read"] == .success)
        #expect(!session.source.contains("old ="))
        #expect(!session.source.contains("$retired ="))
        #expect(await reader.callCount == 1)

        let source = session.source
        #expect(!session.applyPatch("count = null\nroot = Stack(["))
        #expect(session.source == source)
        try await session.perform(action("@Reset($draft)"))
        #expect(session.value(for: "$draft") == .string("New default"))
    }

    @Test func aPatchCannotRedirectAnInFlightActionChainToANewMutation() async throws {
        let writer = ControlledTool()
        let session = OpenUISession("""
            root = Heading("Save")
            first = Mutation("writer", {id: 1})
            second = Mutation("writer", {id: 2})
            """, tools: .init(mutations: ["writer": { await writer.run($0) }]))
        let submit = try action("Action([@Run(first), @Run(second)])")
        let run = Task { await session.perform(submit) }
        try await until { await writer.callCount == 1 }
        #expect(session.applyPatch(#"second = Mutation("writer", {id: 3})"#))
        await writer.finish(0, with: .null)
        await run.value
        #expect(await writer.callCount == 1)
        #expect(session.value(for: "first") == status("success"))
        #expect(session.value(for: "second") == status("idle"))
    }

    private func action(_ source: String) throws -> OpenUIComponent.Action {
        let statement = "action = " + source
        let program = OpenUIProgram(statement[...], streaming: false)
        return .program(try #require(program["action"]))
    }

    private func status(_ status: String, data: OpenUIValue = .null, error: OpenUIValue = .null) -> OpenUIValue {
        .object(["status": .string(status), "data": data, "error": error])
    }

    private func until(_ predicate: () async -> Bool) async throws {
        let start = ContinuousClock.now
        while !(await predicate()) {
            try #require(start.duration(to: .now) < .seconds(5))
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private enum SaveError: LocalizedError {
        case invalid
        var errorDescription: String? { "Invalid title" }
    }
}

private actor ControlledTool {
    private(set) var arguments: [[String: OpenUIValue]] = []
    private var pending: [Int: CheckedContinuation<OpenUIValue, Never>] = [:]
    var callCount: Int { arguments.count }

    func run(_ args: [String: OpenUIValue]) async -> OpenUIValue {
        let index = arguments.count
        arguments.append(args)
        return await withCheckedContinuation { pending[index] = $0 }
    }

    func finish(_ index: Int, with value: OpenUIValue) {
        pending.removeValue(forKey: index)?.resume(returning: value)
    }
}
