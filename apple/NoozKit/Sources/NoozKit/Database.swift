import Foundation
import SQLite3

/// One SQLite file, spoken to in JSON: what `executeSql` in the core needs and no more.
/// Used only from the engine's own queue.
final class Database {
    private var handle: OpaquePointer?
    private static let copied = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(path: String) throws {
        guard sqlite3_open(path, &handle) == SQLITE_OK else { throw EngineError("The database could not be opened: \(message)") }
        sqlite3_busy_timeout(handle, 2000)
    }

    deinit { sqlite3_close(handle) }

    private var message: String { handle.map { String(cString: sqlite3_errmsg($0)) } ?? "no database" }

    /// `{"rows": [...], "changed": n}`, or `{"error": "..."}`.
    func run(_ sql: String, _ arguments: String) -> String {
        do {
            let rows = try execute(sql, arguments)
            return try Self.json(["rows": rows, "changed": Int(sqlite3_changes(handle))] as [String: Any])
        } catch {
            return (try? Self.json(["error": "\(error)"])) ?? #"{"error":"unknown"}"#
        }
    }

    private static func json(_ value: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value), as: UTF8.self)
    }

    private func execute(_ sql: String, _ arguments: String) throws -> [[String: Any]] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else { throw EngineError(message) }
        defer { sqlite3_finalize(statement) }

        let values = try JSONSerialization.jsonObject(with: Data(arguments.utf8)) as? [Any] ?? []
        for (offset, value) in values.enumerated() {
            let at = Int32(offset + 1)
            switch value {
            case let text as String: sqlite3_bind_text(statement, at, text, -1, Self.copied)
            case let number as NSNumber:
                let double = number.doubleValue
                if double == double.rounded(), abs(double) < 9e15 { sqlite3_bind_int64(statement, at, Int64(double)) } else { sqlite3_bind_double(statement, at, double) }
            default: sqlite3_bind_null(statement, at)
            }
        }

        var rows: [[String: Any]] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                var row: [String: Any] = [:]
                for column in 0..<sqlite3_column_count(statement) {
                    row[String(cString: sqlite3_column_name(statement, column))] = value(statement, column)
                }
                rows.append(row)
            case SQLITE_DONE: return rows
            default: throw EngineError(message)
            }
        }
    }

    private func value(_ statement: OpaquePointer?, _ column: Int32) -> Any {
        switch sqlite3_column_type(statement, column) {
        case SQLITE_INTEGER: return NSNumber(value: sqlite3_column_int64(statement, column))
        case SQLITE_FLOAT: return NSNumber(value: sqlite3_column_double(statement, column))
        case SQLITE_TEXT: return sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        default: return NSNull()
        }
    }
}

public struct EngineError: Error, CustomStringConvertible {
    public let description: String
    init(_ description: String) { self.description = description }
}
