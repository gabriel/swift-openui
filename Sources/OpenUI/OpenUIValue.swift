import Foundation

/// A JSON value exchanged with host-registered OpenUI tools and stored in program state.
public enum OpenUIValue: Equatable, Sendable, Codable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([OpenUIValue])
    case object([String: OpenUIValue])

    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let bool = try? value.decode(Bool.self) { self = .bool(bool) }
        else if let number = try? value.decode(Double.self) { self = .number(number) }
        else if let string = try? value.decode(String.self) { self = .string(string) }
        else if let array = try? value.decode([Self].self) { self = .array(array) }
        else { self = .object(try value.decode([String: Self].self)) }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

/// Tools are registered separately for reads and writes. The host validates arguments
/// and authorizes operations inside each handler.
public struct OpenUITools: Sendable {
    public typealias Handler = @Sendable ([String: OpenUIValue]) async throws -> OpenUIValue

    let queries: [String: Handler]
    let mutations: [String: Handler]

    public init(queries: [String: Handler] = [:], mutations: [String: Handler] = [:]) {
        self.queries = queries
        self.mutations = mutations
    }
}
