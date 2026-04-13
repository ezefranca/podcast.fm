import Foundation
import SQLite3

final class SQLiteReadOnlyDatabase {
    private var handle: OpaquePointer?
    private let path: String

    init(path: String) throws {
        self.path = path

        let openResult = sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY, nil)
        guard openResult == SQLITE_OK, handle != nil else {
            let message = handle.flatMap { sqlite3_errmsg($0) }.map { String(cString: $0) } ?? "unknown error"
            sqlite3_close(handle)
            throw LastPodcastError.sqliteOpenFailed("\(PathRedactor.redact(path)): \(message)")
        }
    }

    deinit {
        sqlite3_close(handle)
    }

    func prepare(_ sql: String) throws -> SQLitePreparedStatement {
        guard let handle else {
            throw LastPodcastError.sqlitePrepareFailed("database handle is unavailable")
        }

        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        guard result == SQLITE_OK, let statement else {
            let message = String(cString: sqlite3_errmsg(handle))
            throw LastPodcastError.sqlitePrepareFailed("\(message). SQL: \(sql)")
        }

        return SQLitePreparedStatement(statement: statement, databasePath: path)
    }

    func columnNames(in table: String) throws -> Set<String> {
        let statement = try prepare("PRAGMA table_info(\(table));")
        var columns = Set<String>()
        try statement.forEachRow { row in
            if let name = row.string(at: 1).nilIfEmpty {
                columns.insert(name)
            }
        }
        return columns
    }
}

final class SQLitePreparedStatement {
    private let statement: OpaquePointer
    private let databasePath: String

    init(statement: OpaquePointer, databasePath: String) {
        self.statement = statement
        self.databasePath = databasePath
    }

    deinit {
        sqlite3_finalize(statement)
    }

    func forEachRow(_ body: (SQLiteRow) throws -> Void) throws {
        while true {
            let result = sqlite3_step(statement)
            switch result {
            case SQLITE_ROW:
                try body(SQLiteRow(statement: statement))
            case SQLITE_DONE:
                sqlite3_reset(statement)
                return
            default:
                let message = sqlite3_db_handle(statement).flatMap { sqlite3_errmsg($0) }.map { String(cString: $0) } ?? "unknown error"
                sqlite3_reset(statement)
                throw LastPodcastError.sqliteReadFailed("\(PathRedactor.redact(databasePath)): \(message)")
            }
        }
    }
}

struct SQLiteRow {
    fileprivate let statement: OpaquePointer

    func int64(at index: Int32) -> Int64? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else {
            return nil
        }
        return sqlite3_column_int64(statement, index)
    }

    func int(at index: Int32) -> Int? {
        guard let value = int64(at: index) else {
            return nil
        }
        return Int(value)
    }

    func double(at index: Int32) -> Double? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else {
            return nil
        }
        return sqlite3_column_double(statement, index)
    }

    func string(at index: Int32) -> String? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL,
              let pointer = sqlite3_column_text(statement, index) else {
            return nil
        }
        return String(cString: pointer)
    }
}
