import Foundation

/// A small RFC 4180 CSV reader: quoted commas, escaped quotes, line breaks inside quotes,
/// CRLF, LF or CR line endings, and a byte-order mark.
nonisolated enum CSVParser {
    enum ParseError: Error {
        /// The file ends inside a quoted field, so it was probably cut short.
        case unterminatedQuote
        case unreadableText
    }

    static func parse(_ data: Data) throws -> [[String]] {
        try parse(decode(data))
    }

    static func parse(_ text: String) throws -> [[String]] {
        // Bytes rather than Characters, because Swift treats "\r\n" as a single Character.
        let quote = UInt8(ascii: "\""), comma = UInt8(ascii: ",")
        let cr = UInt8(ascii: "\r"), lf = UInt8(ascii: "\n")

        var bytes = Array(text.utf8)
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }

        var rows: [[String]] = []
        var row: [String] = []
        var field: [UInt8] = []
        var isQuoted = false
        var index = 0

        func endField() {
            row.append(String(decoding: field, as: UTF8.self))
            field.removeAll(keepingCapacity: true)
        }
        func endRow() {
            endField()
            // A blank line is not a record.
            if row != [""] { rows.append(row) }
            row.removeAll()
        }

        while index < bytes.count {
            let byte = bytes[index]
            let next = index + 1 < bytes.count ? bytes[index + 1] : nil
            if isQuoted {
                if byte != quote {
                    field.append(byte)
                } else if next == quote {
                    field.append(quote)
                    index += 1
                } else {
                    isQuoted = false
                }
            } else {
                switch byte {
                // A quote only opens a quoted field at its start, so `="978..."` is kept as written.
                case quote where field.isEmpty: isQuoted = true
                case comma: endField()
                case cr, lf:
                    endRow()
                    if byte == cr, next == lf { index += 1 }
                default: field.append(byte)
                }
            }
            index += 1
        }
        guard !isQuoted else { throw ParseError.unterminatedQuote }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }

    /// Exports are UTF-8. A file opened and saved again in a spreadsheet app may not be.
    private static func decode(_ data: Data) throws -> String {
        let hasUTF16Mark = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        let encodings: [String.Encoding] = hasUTF16Mark ? [.utf16] : [.utf8, .windowsCP1252]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) { return text }
        }
        throw ParseError.unreadableText
    }
}
