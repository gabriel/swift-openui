import Foundation

struct OpenUIProgram: Equatable {
    indirect enum Expression: Equatable {
        case text(String)
        case number(Double)
        case bool(Bool)
        case null
        case list([Expression])
        case object([String: Expression])
        case reference(String)
        case binding(String, Expression)
        case call(String, [Expression])
        case member(Expression, String)
        case index(Expression, Expression)
        case unary(String, Expression)
        case binary(String, Expression, Expression)
        case conditional(Expression, Expression, Expression)

        var references: Set<String> {
            switch self {
            case .reference(let name): [name]
            case .call("@Each", let args) where args.count == 3:
                if case .text(let name) = args[1] {
                    args[0].references.union(args[2].references.subtracting([name]))
                } else {
                    args.reduce(into: []) { $0.formUnion($1.references) }
                }
            case .list(let values), .call(_, let values):
                values.reduce(into: []) { $0.formUnion($1.references) }
            case .object(let fields):
                fields.values.reduce(into: []) { $0.formUnion($1.references) }
            case .member(let value, _), .unary(_, let value): value.references
            case .binary(_, let lhs, let rhs), .index(let lhs, let rhs):
                lhs.references.union(rhs.references)
            case .conditional(let test, let yes, let no):
                test.references.union(yes.references).union(no.references)
            default: []
            }
        }

        var toolKind: ToolKind? {
            switch self {
            case .call("Query", _): .query
            case .call("Mutation", _): .mutation
            default: nil
            }
        }
    }

    enum ToolKind { case query, mutation }

    private struct Definition: Equatable {
        let value: Expression
        let source: String
    }

    private var definitions: [String: Definition] = [:]
    private(set) var names: [String] = []
    private(set) var isValid = true

    var source: String { names.compactMap { definitions[$0]?.source }.joined(separator: "\n") }
    subscript(_ name: String) -> Expression? { definitions[name]?.value }

    init(_ source: Substring, streaming: Bool) {
        guard source.utf8.count <= 64 * 1024 else {
            isValid = false
            return
        }

        var pending = ""
        var brackets: [Character] = []
        func finishStatement() {
            guard !pending.isEmpty else { return }
            var parser = Parser(pending)
            if let (name, value) = parser.statement() {
                if definitions[name] == nil { names.append(name) }
                definitions[name] = Definition(value: value, source: pending)
            } else {
                isValid = false
            }
            pending = ""
            brackets.removeAll()
        }

        let lines = source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for line in streaming ? lines.dropLast() : lines[...] {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("//") else { continue }
            var parser = Parser(trimmed)
            if parser.startsStatement() || (brackets.isEmpty && !trimmed.hasPrefix("?") && !trimmed.hasPrefix(":") &&
                                            !pending.hasSuffix("=") && !pending.hasSuffix("?") && !pending.hasSuffix(":")) {
                finishStatement()
            }
            if !pending.isEmpty { pending += "\n" }
            pending += trimmed
            Self.scanBrackets(trimmed, into: &brackets)
        }
        if !streaming || brackets.isEmpty { finishStatement() }
    }

    private static func scanBrackets(_ line: String, into brackets: inout [Character]) {
        var quote: Character?
        var escaped = false
        var slash = false
        for character in line {
            if let delimiter = quote {
                if escaped { escaped = false }
                else if character == "\\" { escaped = true }
                else if character == delimiter { quote = nil }
                continue
            }
            if slash && character == "/" { break }
            slash = character == "/"
            switch character {
            case "\"", "'": quote = character
            case "(": brackets.append(")")
            case "[": brackets.append("]")
            case "{": brackets.append("}")
            case ")", "]", "}":
                if brackets.last == character { brackets.removeLast() }
            default: break
            }
        }
    }

    func applying(_ patch: Self) -> Self? {
        guard patch.isValid, !patch.names.isEmpty else { return nil }

        var merged = self
        merged.isValid = true
        for name in patch.names {
            if patch[name] == .null {
                merged.definitions.removeValue(forKey: name)
            } else {
                if merged.definitions[name] == nil { merged.names.append(name) }
                merged.definitions[name] = patch.definitions[name]
            }
        }
        merged.names.removeAll { merged.definitions[$0] == nil }
        if merged["root"] != nil {
            var pending = merged.names.filter { $0 == "root" || $0.hasPrefix("$") || merged[$0]?.toolKind != nil }
            var reachable: Set<String> = []
            while let name = pending.popLast() {
                guard reachable.insert(name).inserted, let value = merged[name] else { continue }
                pending.append(contentsOf: value.references)
            }
            merged.names.removeAll { !reachable.contains($0) }
            merged.definitions = merged.definitions.filter { reachable.contains($0.key) }
        }
        guard merged.source.utf8.count <= 64 * 1024 else { return nil }
        return merged
    }

    func root(state: [String: Expression] = [:], results: [String: Expression] = [:]) -> Expression? {
        guard let entry = self["root"] ?? fallbackRoot else { return nil }
        return evaluate(entry, state: state, results: results)
    }

    private var fallbackRoot: Expression? {
        for name in names {
            if case .call("Stack", _) = self[name] { return self[name] }
        }
        return nil
    }
}

private struct Parser {
    typealias Expression = OpenUIProgram.Expression

    private var input: String.UTF8View.SubSequence

    init(_ source: String) {
        input = source.utf8[...]
    }

    mutating func startsStatement() -> Bool {
        name() != nil && consume("=") && input.first != UInt8(ascii: "=")
    }

    mutating func statement() -> (String, Expression)? {
        guard let name = name(), consume("="), let value = expression() else { return nil }
        skipSpace()
        guard input.isEmpty else { return nil }
        return (name, value)
    }

    private static let operators: [(String, Int)] = [
        ("||", 1), ("|", 1), ("&&", 2), ("&", 2), ("==", 3), ("!=", 3),
        (">=", 4), ("<=", 4), (">", 4), ("<", 4), ("+", 5), ("-", 5),
        ("*", 6), ("/", 6), ("%", 6),
    ]

    private mutating func expression(minimum: Int = 0, depth: Int = 0) -> Expression? {
        guard depth < 32, var value = operand(depth: depth) else { return nil }
        skipSpace()
        var count = 0
        while let (op, priority) = Self.operators.first(where: { input.starts(with: $0.0.utf8) }),
              priority >= minimum {
            guard count < 64 else { return nil }
            count += 1
            input = input.dropFirst(op.utf8.count)
            guard let rhs = expression(minimum: priority + 1, depth: depth + 1) else { return nil }
            value = .binary(op, value, rhs)
            skipSpace()
        }
        if minimum == 0, consume("?") {
            guard let yes = expression(depth: depth + 1), consume(":"),
                  let no = expression(depth: depth + 1) else { return nil }
            value = .conditional(value, yes, no)
        }
        return value
    }

    private mutating func operand(depth: Int) -> Expression? {
        guard depth < 32 else { return nil }
        if consume("!") {
            return operand(depth: depth + 1).map { .unary("!", $0) }
        }
        if consume("-") {
            return operand(depth: depth + 1).map { .unary("-", $0) }
        }
        guard var value = primary(depth: depth) else { return nil }
        for _ in 0..<32 {
            if consume(".") {
                guard let key = key() else { return nil }
                value = .member(value, key)
            } else if consume("[") {
                guard let index = expression(depth: depth + 1), consume("]") else { return nil }
                value = .index(value, index)
            } else {
                return value
            }
        }
        return nil
    }

    private mutating func primary(depth: Int) -> Expression? {
        skipSpace()
        guard let first = input.first else { return nil }
        switch first {
        case UInt8(ascii: "\""), UInt8(ascii: "'"):
            return string().map(Expression.text)
        case UInt8(ascii: "["):
            input = input.dropFirst()
            return list(ending: "]", depth: depth).map(Expression.list)
        case UInt8(ascii: "{"):
            input = input.dropFirst()
            var fields: [String: Expression] = [:]
            while !consume("}") {
                guard let key = key(), consume(":"), let value = expression(depth: depth + 1) else { return nil }
                fields[key] = value
                _ = consume(",")
            }
            return .object(fields)
        case UInt8(ascii: "("):
            input = input.dropFirst()
            guard let value = expression(depth: depth + 1), consume(")") else { return nil }
            return value
        case 48...57:
            return numberLiteral().flatMap(Double.init).flatMap { $0.isFinite ? .number($0) : nil }
        default:
            let isFunction = consume("@")
            guard let name = name() else { return nil }
            if consume("(") {
                return list(ending: ")", depth: depth).map { .call(isFunction ? "@" + name : name, $0) }
            }
            guard !isFunction else { return nil }
            switch name {
            case "null": return .null
            case "true": return .bool(true)
            case "false": return .bool(false)
            default: return .reference(name)
            }
        }
    }

    private mutating func list(ending: String, depth: Int) -> [Expression]? {
        var values: [Expression] = []
        while !consume(ending) {
            guard let value = expression(depth: depth + 1) else { return nil }
            values.append(value)
            _ = consume(",")
        }
        return values
    }

    private mutating func key() -> String? {
        skipSpace()
        if input.first == UInt8(ascii: "\"") || input.first == UInt8(ascii: "'") { return string() }
        if let name = name() { return name.hasPrefix("$") ? String(name.dropFirst()) : name }
        return numberLiteral()
    }

    private mutating func string() -> String? {
        guard let quote = input.first else { return nil }
        let original = input
        input = input.dropFirst()
        var bytes: [UInt8] = []
        while let byte = input.popFirst() {
            if byte == quote {
                if quote == UInt8(ascii: "'") { return String(decoding: bytes, as: UTF8.self) }
                return try? JSONDecoder().decode(String.self, from: Data(original[..<input.startIndex]))
            }
            if byte == UInt8(ascii: "\\") {
                guard let escaped = input.popFirst() else { return nil }
                switch escaped {
                case UInt8(ascii: "n"): bytes.append(10)
                case UInt8(ascii: "t"): bytes.append(9)
                case quote, UInt8(ascii: "\\"): bytes.append(escaped)
                default: bytes.append(contentsOf: [byte, escaped])
                }
            } else {
                bytes.append(byte)
            }
        }
        return nil
    }

    private mutating func numberLiteral() -> String? {
        guard let first = input.first, (48...57).contains(first) else { return nil }
        var literal = take { (48...57).contains($0) }
        if input.first == UInt8(ascii: "."), let next = input.dropFirst().first, (48...57).contains(next) {
            input = input.dropFirst()
            literal += "." + take { (48...57).contains($0) }
        }
        if input.first == UInt8(ascii: "e") || input.first == UInt8(ascii: "E") {
            input = input.dropFirst()
            literal += "e"
            if let sign = input.first, sign == UInt8(ascii: "+") || sign == UInt8(ascii: "-") {
                literal.append(Character(Unicode.Scalar(sign)))
                input = input.dropFirst()
            }
            literal += take { (48...57).contains($0) }
        }
        return literal
    }

    private mutating func name() -> String? {
        skipSpace()
        let start = input
        let state = input.first == UInt8(ascii: "$")
        if state { input = input.dropFirst() }
        guard let first = input.first, Self.isNameStart(first) else {
            input = start
            return nil
        }
        let name = take { Self.isNameStart($0) || (48...57).contains($0) }
        return state ? "$" + name : name
    }

    private static func isNameStart(_ byte: UInt8) -> Bool {
        (65...90).contains(byte) || (97...122).contains(byte) || byte == UInt8(ascii: "_")
    }

    private mutating func consume(_ token: String) -> Bool {
        skipSpace()
        guard input.starts(with: token.utf8) else { return false }
        input = input.dropFirst(token.utf8.count)
        return true
    }

    private mutating func skipSpace() {
        while true {
            input = input.drop(while: { $0 == 32 || $0 == 9 || $0 == 10 || $0 == 13 })
            guard input.starts(with: "//".utf8) else { return }
            input = input.drop(while: { $0 != 10 })
        }
    }

    private mutating func take(while predicate: (UInt8) -> Bool) -> String {
        let prefix = input.prefix(while: predicate)
        input = input[prefix.endIndex...]
        return String(decoding: prefix, as: UTF8.self)
    }
}
