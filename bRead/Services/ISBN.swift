import Foundation

nonisolated enum ISBN {
    /// The ISBN-13 a scanned barcode encodes, or nil when the barcode isn't a book's.
    ///
    /// Book barcodes are EAN-13 codes starting with 978 or 979 ("Bookland").
    /// 979-0 is used for sheet music (ISMN), not books.
    static func fromBarcode(_ payload: String) -> String? {
        let digits = payload.filter { $0.isASCII && $0.isNumber }
        guard digits.count == 13,
              digits.hasPrefix("978") || (digits.hasPrefix("979") && !digits.hasPrefix("9790")),
              isValidEAN13(digits)
        else { return nil }
        return digits
    }

    /// EAN-13 check: digits weighted 1, 3, 1, 3, … must sum to a multiple of 10.
    static func isValidEAN13(_ digits: String) -> Bool {
        let values = digits.compactMap(\.wholeNumberValue)
        guard values.count == 13 else { return false }
        let sum = values.enumerated().reduce(0) { total, pair in
            total + pair.element * (pair.offset.isMultiple(of: 2) ? 1 : 3)
        }
        return sum.isMultiple(of: 10)
    }
}
