import Foundation

private typealias Expression = OpenUIProgram.Expression

extension OpenUIProgram {
    func evaluate(
        _ expression: Expression,
        state: [String: Expression],
        results: [String: Expression] = [:],
        defaultsOnly: Bool = false
    ) -> Expression {
        var evaluator = Evaluator(program: self, state: state, results: results, defaultsOnly: defaultsOnly)
        return evaluator.evaluate(expression)
    }

    func stateDefaults() -> [String: Expression] {
        var defaults: [String: Expression] = [:]
        for name in names where name.hasPrefix("$") {
            if let value = self[name] {
                defaults[name] = evaluate(value, state: defaults, defaultsOnly: true)
            }
        }
        return defaults
    }
}

private struct Evaluator {
    let program: OpenUIProgram
    let state: [String: Expression]
    let results: [String: Expression]
    let defaultsOnly: Bool
    var budget = 4_096

    mutating func evaluate(
        _ expression: Expression,
        path: Set<String> = [],
        locals: [String: Expression] = [:],
        depth: Int = 0
    ) -> Expression {
        guard depth < 96, budget > 0 else { return .null }
        budget -= 1

        func resolved(_ sibling: Expression, by evaluator: inout Evaluator) -> Expression {
            evaluator.evaluate(sibling, path: path, locals: locals, depth: depth + 1)
        }

        switch expression {
        case .reference(let name):
            if let local = locals[name] { return local }
            if name.hasPrefix("$") { return state[name] ?? .null }
            guard !path.contains(name), let value = program[name] else { return .null }
            if let kind = value.toolKind {
                guard !defaultsOnly else { return .null }
                if let result = results[name] { return result }
                if kind == .mutation { return .object(["status": .text("idle"), "data": .null, "error": .null]) }
                if case .call(_, let args) = value, args.count >= 3 {
                    return evaluate(args[2], path: path.union([name]), locals: locals, depth: depth + 1)
                }
                return .null
            }
            return evaluate(value, path: path.union([name]), locals: locals, depth: depth + 1)
        case .list(let values):
            var items: [Expression] = []
            for value in values {
                guard budget > 0 else { break }
                if case .reference(let name) = value, !name.hasPrefix("$"), locals[name] == nil,
                   program[name] == nil || path.contains(name) {
                    continue
                }
                items.append(resolved(value, by: &self))
            }
            return .list(items)
        case .object(let fields):
            var object: [String: Expression] = [:]
            for key in fields.keys.sorted() {
                guard budget > 0, let value = fields[key] else { break }
                object[key] = resolved(value, by: &self)
            }
            return .object(object)
        case .member(let value, let field):
            return resolved(value, by: &self).member(field)
        case .index(let value, let index):
            return resolved(value, by: &self).indexed(by: resolved(index, by: &self))
        case .unary(let op, let value):
            let value = resolved(value, by: &self)
            return op == "!" ? .bool(!value.truthy) : .number(-value.numeric)
        case .binary(let op, let lhs, let rhs):
            let lhs = resolved(lhs, by: &self)
            switch op {
            case "&&", "&": return lhs.truthy ? resolved(rhs, by: &self) : lhs
            case "||", "|": return lhs.truthy ? lhs : resolved(rhs, by: &self)
            default: return Self.binary(op, lhs, resolved(rhs, by: &self))
            }
        case .conditional(let test, let yes, let no):
            let branch = resolved(test, by: &self).truthy ? yes : no
            return resolved(branch, by: &self)
        case .call("Query", _), .call("Mutation", _):
            return .null
        case .call(let control, let args) where control == "Field" || control == "SegmentedPicker":
            var values = args.map { resolved($0, by: &self) }
            if args.count > 1, case .reference(let name) = args[1], name.hasPrefix("$") {
                values[1] = .binding(name, values[1])
            }
            return .call(control, values)
        case .call("Action", _), .call("@Action", _), .call("@Set", _), .call("@Reset", _),
             .call("@Run", _), .call("@ToAssistant", _), .call("@OpenUrl", _):
            // Action arguments are evaluated as each action runs. A repeated
            // template still needs to capture its own loop variable.
            return defaultsOnly ? .null : expression.capturing(locals)
        case .call("@Each", let args):
            guard args.count == 3, case .text(let name) = resolved(args[1], by: &self),
                  case .list(let items) = resolved(args[0], by: &self) else { return .list([]) }
            var result: [Expression] = []
            for item in items {
                guard budget > 0 else { break }
                var scope = locals
                scope[name] = item
                result.append(evaluate(args[2], path: path, locals: scope, depth: depth + 1))
            }
            return .list(result)
        case .call(let name, let args):
            var values: [Expression] = []
            for arg in args {
                guard budget > 0 else { break }
                values.append(resolved(arg, by: &self))
            }
            return name.hasPrefix("@") ? Self.builtin(name, values) : .call(name, values)
        default:
            return expression
        }
    }

    static func binary(_ op: String, _ lhs: Expression, _ rhs: Expression) -> Expression {
        if op == "+", lhs.isText || rhs.isText { return .text(lhs.display + rhs.display) }
        let left = lhs.numeric
        let right = rhs.numeric
        switch op {
        case "+": return .finite(left + right)
        case "-": return .finite(left - right)
        case "*": return .finite(left * right)
        case "/": return .finite(right == 0 ? 0 : left / right)
        case "%": return .finite(right == 0 ? 0 : left.truncatingRemainder(dividingBy: right))
        case "==": return .bool(lhs.looselyEquals(rhs))
        case "!=": return .bool(!lhs.looselyEquals(rhs))
        case ">": return .bool(left > right)
        case "<": return .bool(left < right)
        case ">=": return .bool(left >= right)
        case "<=": return .bool(left <= right)
        default: return .null
        }
    }

    static func builtin(_ name: String, _ args: [Expression]) -> Expression {
        let first = args.first ?? .null
        let values = first.elements ?? []
        switch name {
        case "@Count": return .number(Double(values.count))
        case "@First": return values.first ?? .null
        case "@Last": return values.last ?? .null
        case "@Sum": return .finite(values.reduce(0) { $0 + $1.numeric })
        case "@Avg": return .finite(values.isEmpty ? 0 : values.reduce(0) { $0 + $1.numeric } / Double(values.count))
        case "@Min": return .number(values.map(\.numeric).min() ?? 0)
        case "@Max": return .number(values.map(\.numeric).max() ?? 0)
        case "@Filter":
            let field = args.dropFirst().first?.display ?? ""
            let op = args.dropFirst(2).first?.display ?? "=="
            let value = args.dropFirst(3).first ?? .null
            return .list(values.filter {
                let member = $0.atPath(field)
                if op == "contains" { return value.display.isEmpty || member.display.contains(value.display) }
                guard ["==", "!=", ">", "<", ">=", "<="].contains(op) else { return false }
                return binary(op, member, value).truthy
            })
        case "@Sort":
            guard first.elements != nil else { return first }
            let field = args.dropFirst().first?.display ?? ""
            let descending = args.dropFirst(2).first == .text("desc")
            let sorted = values.map { (value: $0, key: $0.atPath(field)) }.sorted {
                if let left = $0.key.parseNumber, let right = $1.key.parseNumber {
                    return descending ? left > right : left < right
                }
                let order = $0.key.display.localizedCompare($1.key.display)
                return order == (descending ? .orderedDescending : .orderedAscending)
            }
            return .list(sorted.map(\.value))
        case "@Round", "@Abs", "@Floor", "@Ceil":
            let places = args.dropFirst().first?.numeric ?? 0
            let scale = pow(10, max(-100, min(100, places.rounded(.towardZero))))
            return first.mapNumbers {
                switch name {
                case "@Abs": abs($0)
                case "@Floor": floor($0)
                case "@Ceil": ceil($0)
                default: floor($0 * scale + 0.5) / scale
                }
            }
        default:
            return .null
        }
    }
}

extension OpenUIProgram.Expression {
    init(_ value: OpenUIValue) {
        var budget = 16_384
        self.init(value, depth: 0, budget: &budget)
    }

    private init(_ value: OpenUIValue, depth: Int, budget: inout Int) {
        guard depth < 32, budget > 0 else { self = .null; return }
        budget -= 1
        switch value {
        case .null: self = .null
        case .bool(let value): self = .bool(value)
        case .number(let value): self = .finite(value)
        case .string(let value): self = .text(value)
        case .array(let values):
            var items: [Self] = []
            for item in values {
                guard budget > 0 else { break }
                items.append(Self(item, depth: depth + 1, budget: &budget))
            }
            self = .list(items)
        case .object(let fields):
            var object: [String: Self] = [:]
            for key in fields.keys.sorted() {
                guard budget > 0, let value = fields[key] else { break }
                object[key] = Self(value, depth: depth + 1, budget: &budget)
            }
            self = .object(object)
        }
    }

    var json: OpenUIValue {
        switch self {
        case .bool(let value): .bool(value)
        case .text(let value): .string(value)
        case .number(let value): .number(value)
        case .list(let values): .array(values.map(\.json))
        case .object(let fields): .object(fields.mapValues(\.json))
        default: .null
        }
    }

    var display: String {
        switch self {
        case .text(let value): value
        case .number(let value):
            if value == 0 { "0" }
            else if let integer = Int64(exactly: value) { String(integer) }
            else { String(value) }
        case .bool(let value): String(value)
        case .list(let values): values.map(\.display).joined(separator: ",")
        case .object: "[object Object]"
        default: ""
        }
    }

    var isText: Bool {
        if case .text = self { return true }
        return false
    }

    var truthy: Bool {
        switch self {
        case .null: false
        case .number(let value): value != 0
        case .bool(let value): value
        case .text(let value): !value.isEmpty
        default: true
        }
    }

    var numeric: Double {
        if case .bool(let value) = self { return value ? 1 : 0 }
        return parseNumber ?? 0
    }

    fileprivate var parseNumber: Double? {
        switch self {
        case .number(let value): return value
        case .text(let text):
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty { return 0 }
            guard let number = Double(value), number.isFinite else { return nil }
            return number
        default: return nil
        }
    }

    var elements: [Self]? {
        if case .list(let values) = self { return values }
        return nil
    }

    fileprivate static func finite(_ value: Double) -> Self {
        .number(value.isFinite ? value : 0)
    }

    fileprivate func looselyEquals(_ other: Self) -> Bool {
        switch (self, other) {
        case (.number(let left), .text), (.text, .number(let left)):
            return (isText ? self : other).parseNumber == left
        case (.bool, .bool): return self == other
        case (.bool, _): return Self.number(numeric).looselyEquals(other)
        case (_, .bool): return other.looselyEquals(self)
        case (.object, _), (.list, _), (.call, _): return false
        default: return self == other
        }
    }

    fileprivate func member(_ key: String) -> Self {
        switch self {
        case .object(let fields): return fields[key] ?? .null
        case .list(let values):
            if key == "length" { return .number(Double(values.count)) }
            return .list(values.map { value in
                guard case .object(let fields) = value else { return .null }
                return fields[key] ?? .null
            })
        default: return .null
        }
    }

    fileprivate func indexed(by index: Self) -> Self {
        switch (self, index) {
        case (.list(let values), .number(let number)):
            guard let index = Int(exactly: number), values.indices.contains(index) else { return .null }
            return values[index]
        case (.object(let fields), .text(let key)): return fields[key] ?? .null
        default: return .null
        }
    }

    fileprivate func atPath(_ path: String) -> Self {
        path.split(separator: ".").reduce(self) { $0.member(String($1)) }
    }

    fileprivate func mapNumbers(_ operation: (Double) -> Double) -> Self {
        switch self {
        case .list(let values): .list(values.map { $0.mapNumbers(operation) })
        default: .finite(operation(numeric))
        }
    }

    fileprivate func capturing(_ locals: [String: Self]) -> Self {
        guard !locals.isEmpty else { return self }
        switch self {
        case .reference(let name): return locals[name] ?? self
        case .list(let values): return .list(values.map { $0.capturing(locals) })
        case .object(let fields): return .object(fields.mapValues { $0.capturing(locals) })
        case .call("@Each", let args) where args.count == 3:
            var scope = locals
            if case .text(let name) = args[1] { scope.removeValue(forKey: name) }
            return .call("@Each", [args[0].capturing(locals), args[1].capturing(locals), args[2].capturing(scope)])
        case .call(let name, let args): return .call(name, args.map { $0.capturing(locals) })
        case .member(let value, let key): return .member(value.capturing(locals), key)
        case .index(let value, let key): return .index(value.capturing(locals), key.capturing(locals))
        case .unary(let op, let value): return .unary(op, value.capturing(locals))
        case .binary(let op, let left, let right): return .binary(op, left.capturing(locals), right.capturing(locals))
        case .conditional(let test, let yes, let no):
            return .conditional(test.capturing(locals), yes.capturing(locals), no.capturing(locals))
        default: return self
        }
    }
}
