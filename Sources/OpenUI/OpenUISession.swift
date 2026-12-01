import Foundation
import Observation

/// Owns one program's state and tool calls. Keep the same session when applying edits.
@MainActor
@Observable
public final class OpenUISession {
    public enum QueryStatus: Equatable, Sendable {
        case waiting
        case loading
        case refreshing
        case success
        case failure(String)
    }

    typealias Expression = OpenUIProgram.Expression

    public private(set) var isStreaming: Bool
    public private(set) var queryStatuses: [String: QueryStatus] = [:]

    private var program: OpenUIProgram
    private var state: [String: Expression] = [:]
    private var results: [String: Expression] = [:]

    @ObservationIgnored private let tools: OpenUITools
    @ObservationIgnored private var defaults: [String: Expression] = [:]
    @ObservationIgnored private var writtenState: Set<String> = []
    @ObservationIgnored private var isActive: Bool
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var queries: [String: Query] = [:]
    @ObservationIgnored private var cyclicQueries: Set<String> = []
    @ObservationIgnored private var requests: [String: Request] = [:]
    @ObservationIgnored private var queryVersions: [String: UUID] = [:]
    @ObservationIgnored private var queryTasks: [String: QueryTask] = [:]
    @ObservationIgnored private var refreshTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var mutationTasks: [String: MutationTask] = [:]

    /// The normalized source, including edits. Send this to the model as context for the next patch.
    public var source: String { program.source }

    public var stateValues: [String: OpenUIValue] { state.mapValues(\.json) }

    public convenience init(
        _ source: String = "",
        isStreaming: Bool = false,
        tools: OpenUITools = .init(),
        initialState: [String: OpenUIValue] = [:]
    ) {
        self.init(OpenUIProgram(source[...], streaming: isStreaming), isStreaming: isStreaming,
                  tools: tools, initialState: initialState, isActive: true)
    }

    init(
        _ program: OpenUIProgram,
        isStreaming: Bool,
        tools: OpenUITools,
        initialState: [String: OpenUIValue] = [:],
        isActive: Bool
    ) {
        self.program = program
        self.isStreaming = isStreaming
        self.tools = tools
        self.isActive = isActive
        install(program, keepingDefaults: false)
        for (key, value) in initialState where key.hasPrefix("$") {
            state[key] = Expression(value)
            writtenState.insert(key)
        }
        reconcileQueries()
    }

    isolated deinit {
        cancelWork()
    }

    /// Update a streaming program with the complete accumulated source so far.
    public func updateProgram(_ source: String, isStreaming: Bool) {
        update(OpenUIProgram(source[...], streaming: isStreaming), isStreaming: isStreaming)
    }

    /// Start a new program and discard the previous program's live state and results.
    public func replaceProgram(_ source: String, isStreaming: Bool = false) {
        replace(OpenUIProgram(source[...], streaming: isStreaming), isStreaming: isStreaming)
    }

    /// Apply a finished patch containing assignments, optionally inside one OpenUI fence.
    /// Returns false if the program is streaming or the patch could not be parsed.
    @discardableResult
    public func applyPatch(_ source: String) -> Bool {
        guard !isStreaming else { return false }
        let blocks = OpenUIResponse.sections(in: source, isStreaming: false).compactMap { section -> OpenUIProgram? in
            if case .interface(_, let program, _) = section { return program }
            return nil
        }
        guard blocks.count <= 1,
              let merged = program.applying(blocks.first ?? OpenUIProgram(source[...], streaming: false)) else {
            return false
        }
        generation = UUID()
        install(merged, keepingDefaults: true)
        reconcileQueries()
        return true
    }

    /// Read a state variable, a tool result, or another named statement.
    public func value(for name: String) -> OpenUIValue {
        evaluate(.reference(name)).json
    }

    /// Write a state variable. State names include their leading dollar sign.
    public func setValue(_ value: OpenUIValue, for name: String) {
        setState(Expression(value), for: name)
    }

    func bindingText(for name: String) -> String { state[name]?.display ?? "" }

    var root: Expression? { program.root(state: state, results: results) }

    func update(_ program: OpenUIProgram, isStreaming: Bool) {
        guard self.program != program || self.isStreaming != isStreaming else { return }
        let wasStreaming = self.isStreaming
        if isStreaming && !wasStreaming { suspendWork() }
        if !isStreaming && !wasStreaming { generation = UUID() }
        self.isStreaming = isStreaming
        install(program, keepingDefaults: !isStreaming && !wasStreaming)
        reconcileQueries()
    }

    func replace(_ program: OpenUIProgram, isStreaming: Bool) {
        suspendWork()
        state.removeAll()
        writtenState.removeAll()
        results.removeAll()
        queryVersions.removeAll()
        queryStatuses.removeAll()
        self.isStreaming = isStreaming
        install(program, keepingDefaults: false)
        reconcileQueries()
    }

    func setActive(_ isActive: Bool) {
        guard self.isActive != isActive else { return }
        self.isActive = isActive
        if isActive {
            reconcileQueries()
        } else {
            suspendWork()
        }
    }

    private func install(_ next: OpenUIProgram, keepingDefaults: Bool) {
        let effects = Set(program.names.filter { program[$0]?.toolKind != nil })
        for name in effects where program[name] != next[name] {
            queryTasks.removeValue(forKey: name)?.task.cancel()
            refreshTasks.removeValue(forKey: name)?.cancel()
            mutationTasks.removeValue(forKey: name)?.task.cancel()
            requests.removeValue(forKey: name)
            queryVersions.removeValue(forKey: name)
            results.removeValue(forKey: name)
            queryStatuses.removeValue(forKey: name)
        }
        program = next
        defaults = next.stateDefaults()
        for (name, value) in defaults where state[name] == nil || (!keepingDefaults && !writtenState.contains(name)) {
            state[name] = value
        }
        for name in program.names {
            for reference in program[name]?.references ?? [] where reference.hasPrefix("$") && state[reference] == nil {
                state[reference] = .null
            }
        }
        queries.removeAll(keepingCapacity: true)
        for name in program.names {
            guard case .call("Query", let args) = program[name] else { continue }
            let references = args.prefix(2).reduce(into: Set<String>()) { $0.formUnion($1.references) }
            let dependencies = queryDependencies(of: references)
            let seconds = args.count > 3 ? evaluate(args[3]).numeric : 0
            queries[name] = Query(dependencies: dependencies.queries, state: dependencies.state, refreshSeconds: seconds)
        }
        cyclicQueries = Set(queries.keys.filter { hasQueryCycle(from: $0) })
    }

    private func evaluate(_ value: Expression) -> Expression {
        program.evaluate(value, state: state, results: results)
    }

    private func setState(_ value: Expression, for name: String, reconcile: Bool = true) {
        guard name.hasPrefix("$") else { return }
        writtenState.insert(name)
        guard state[name] != value else { return }
        state[name] = value
        if reconcile { reconcileQueries() }
    }

    private func cancelWork() {
        for operation in queryTasks.values { operation.task.cancel() }
        for task in refreshTasks.values { task.cancel() }
        for operation in mutationTasks.values { operation.task.cancel() }
    }

    private func suspendWork() {
        cancelWork()
        generation = UUID()
        queryTasks.removeAll()
        refreshTasks.removeAll()
        requests.removeAll()
        for name in mutationTasks.keys { results.removeValue(forKey: name) }
        mutationTasks.removeAll()
    }

    // MARK: - Queries

    private struct Query {
        let dependencies: Set<String>
        let state: Set<String>
        let refreshSeconds: Double
    }

    private struct Invocation: Equatable {
        let tool: String
        let args: [String: OpenUIValue]
    }

    private struct Request: Equatable {
        let invocation: Invocation
        let state: [String: Expression]
        let versions: [String: UUID]
    }

    private struct QueryTask {
        let id: UUID
        let task: Task<Void, Never>
    }

    private typealias ToolResult = Result<OpenUIValue, any Error>

    private struct MutationTask {
        let id: UUID
        let task: Task<ToolResult, Never>
    }

    private func invocation(_ args: [Expression]) -> Invocation? {
        guard args.count >= 2, case .text(let tool) = evaluate(args[0]),
              case .object(let fields) = evaluate(args[1]).json else { return nil }
        return Invocation(tool: tool, args: fields)
    }

    private func queryDependencies(of references: Set<String>) -> (queries: Set<String>, state: Set<String>) {
        var queries: Set<String> = []
        var state: Set<String> = []
        var visited: Set<String> = []
        var pending = Array(references)
        while let name = pending.popLast() {
            guard visited.insert(name).inserted else { continue }
            if name.hasPrefix("$") {
                state.insert(name)
            } else if let value = program[name] {
                switch value.toolKind {
                case .query: queries.insert(name)
                case .mutation: break
                case nil: pending.append(contentsOf: value.references)
                }
            }
        }
        return (queries, state)
    }

    private func hasQueryCycle(from start: String) -> Bool {
        var visited: Set<String> = []
        var pending = Array(queries[start]?.dependencies ?? [])
        while let name = pending.popLast() {
            if name == start { return true }
            guard visited.insert(name).inserted, let query = queries[name] else { continue }
            pending.append(contentsOf: query.dependencies)
        }
        return false
    }

    private func reconcileQueries() {
        guard !isStreaming, isActive else { return }
        for name in program.names where queries[name] != nil { fetch(name) }
    }

    private func fetch(_ name: String, force: Bool = false) {
        guard isActive, !isStreaming, let query = queries[name],
              case .call("Query", let args) = program[name] else { return }
        guard !cyclicQueries.contains(name) else {
            blockQuery(name, status: .failure("The query has a circular dependency."))
            return
        }
        guard query.dependencies.allSatisfy({ dependency in
            guard results[dependency] != nil else { return false }
            if case .failure = queryStatuses[dependency] { return false }
            return true
        }) else {
            blockQuery(name, status: .waiting)
            return
        }
        guard let invocation = invocation(args) else {
            blockQuery(name, status: .failure("Expected a tool name and an argument object."))
            return
        }
        let request = Request(
            invocation: invocation,
            state: query.state.reduce(into: [:]) { $0[$1] = state[$1] ?? .null },
            versions: query.dependencies.reduce(into: [:]) { $0[$1] = queryVersions[$1] }
        )
        if requests[name] == request, !force || queryTasks[name] != nil { return }
        queryTasks.removeValue(forKey: name)?.task.cancel()
        refreshTasks.removeValue(forKey: name)?.cancel()
        requests[name] = request
        guard let handler = tools.queries[invocation.tool] else {
            setQueryStatus(.failure("Unknown query tool: \(invocation.tool)"), for: name)
            return
        }

        setQueryStatus(results[name] == nil ? .loading : .refreshing, for: name)
        let id = UUID()
        let task = Task { [weak self] in
            let result = await Self.call(handler, args: invocation.args)
            guard !Task.isCancelled else { return }
            self?.completeQuery(name, id: id, result: result)
        }
        queryTasks[name] = QueryTask(id: id, task: task)
    }

    private func blockQuery(_ name: String, status: QueryStatus) {
        queryTasks.removeValue(forKey: name)?.task.cancel()
        refreshTasks.removeValue(forKey: name)?.cancel()
        requests.removeValue(forKey: name)
        setQueryStatus(status, for: name)
    }

    private func setQueryStatus(_ status: QueryStatus, for name: String) {
        if queryStatuses[name] != status { queryStatuses[name] = status }
    }

    private func completeQuery(_ name: String, id: UUID, result: ToolResult) {
        guard queryTasks[name]?.id == id else { return }
        queryTasks.removeValue(forKey: name)
        switch result {
        case .success(let value):
            let value = Expression(value)
            if results[name] != value {
                results[name] = value
                queryVersions[name] = UUID()
            }
            setQueryStatus(.success, for: name)
        case .failure(let error):
            setQueryStatus(.failure(error.localizedDescription), for: name)
        }
        reconcileQueries()
        scheduleRefresh(name)
    }

    private func scheduleRefresh(_ name: String) {
        guard let seconds = queries[name]?.refreshSeconds, seconds > 0, seconds.isFinite else { return }
        // Keep the duration representable and avoid an unbounded tight loop.
        let delay = Duration.seconds(min(31_536_000, max(0.1, seconds)))
        refreshTasks[name] = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard !Task.isCancelled, let self else { return }
            self.refreshTasks.removeValue(forKey: name)
            self.fetch(name, force: true)
            self.reconcileQueries()
        }
    }

    // MARK: - Actions and mutations

    func perform(
        _ action: OpenUIComponent.Action,
        fields: () -> [OpenUIFieldValue] = { [] },
        onAction: (OpenUIAction) -> Void = { _ in }
    ) async {
        guard isActive, !isStreaming else { return }
        switch action {
        case .followUp(let message):
            onAction(.followUp(message: message, fields: fields()))
        case .openURL(let url):
            onAction(.openURL(url))
        case .program(let expression):
            let actions: [Expression]
            if case .call(let name, let args) = expression, name == "Action" || name == "@Action",
               let list = args.first.flatMap({ evaluate($0).elements }) {
                actions = list
            } else {
                actions = [expression]
            }
            let generation = generation
            for expression in actions.prefix(64) {
                guard self.generation == generation, !Task.isCancelled else { return }
                if !(await runAction(evaluate(expression), fields: fields, onAction: onAction)) { return }
            }
        }
    }

    private func runAction(
        _ expression: Expression,
        fields: () -> [OpenUIFieldValue],
        onAction: (OpenUIAction) -> Void
    ) async -> Bool {
        guard case .call(let name, let args) = expression else { return true }
        switch name {
        case "@Set":
            if args.count == 2, case .reference(let name) = args[0] {
                setState(evaluate(args[1]), for: name)
            }
        case "@Reset":
            for case .reference(let name) in args {
                setState(defaults[name] ?? .null, for: name, reconcile: false)
            }
            reconcileQueries()
        case "@Run":
            guard args.count == 1, case .reference(let name) = args[0] else { return true }
            switch program[name]?.toolKind {
            case .query:
                fetch(name, force: true)
                reconcileQueries()
            case .mutation:
                return await mutate(name)
            case nil: break
            }
        case "@ToAssistant":
            if let arg = args.first, case .text(let message) = evaluate(arg), !message.isEmpty {
                if args.count > 1 {
                    onAction(.followUp(message: message, fields: fields(), context: evaluate(args[1]).json))
                } else {
                    onAction(.followUp(message: message, fields: fields()))
                }
            }
        case "@OpenUrl":
            if let arg = args.first, case .text(let value) = evaluate(arg), let url = OpenUIComponent.webURL(value) {
                onAction(.openURL(url))
            }
        default: break
        }
        return true
    }

    private func mutate(_ name: String) async -> Bool {
        guard mutationTasks[name] == nil, case .call("Mutation", let args) = program[name] else { return false }
        guard let invocation = invocation(args) else {
            storeMutation(name, status: "error", error: .text("Expected a tool name and an argument object."))
            return false
        }
        guard let handler = tools.mutations[invocation.tool] else {
            storeMutation(name, status: "error", error: .text("Unknown mutation tool: \(invocation.tool)"))
            return false
        }
        storeMutation(name, status: "loading")
        let task = Task { await Self.call(handler, args: invocation.args) }
        let id = UUID()
        mutationTasks[name] = MutationTask(id: id, task: task)
        let result = await task.value
        guard mutationTasks[name]?.id == id else { return false }
        mutationTasks.removeValue(forKey: name)
        switch result {
        case .success(let value):
            storeMutation(name, status: "success", data: Expression(value))
            return true
        case .failure(let error):
            storeMutation(name, status: "error", error: .text(error.localizedDescription))
            return false
        }
    }

    private func storeMutation(_ name: String, status: String, data: Expression = .null, error: Expression = .null) {
        results[name] = .object(["status": .text(status), "data": data, "error": error])
        reconcileQueries()
    }

    private nonisolated static func call(_ handler: OpenUITools.Handler, args: [String: OpenUIValue]) async -> ToolResult {
        do {
            try Task.checkCancellation()
            return .success(try await handler(args))
        } catch {
            return .failure(error)
        }
    }
}
