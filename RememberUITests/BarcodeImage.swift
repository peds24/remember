import AppKit

/// For the scan UI tests. Draws an EAN-13 (or UPC-A, as an EAN-13 starting with 0) with its printed
/// digits, and optionally a 5-digit add-on with its digits above it.
enum BarcodeImage {
    private static let lCodes = ["0001101", "0011001", "0010011", "0111101", "0100011",
                                 "0110001", "0101111", "0111011", "0110111", "0001011"]
    private static var rCodes: [String] { lCodes.map { String($0.map { $0 == "0" ? "1" : "0" }) } }
    private static var gCodes: [String] { rCodes.map { String($0.reversed()) } }
    /// EAN-13 first-digit parity for the left six digits.
    private static let ean13Parity = ["LLLLLL", "LLGLGG", "LLGGLG", "LLGGGL", "LGLLGG",
                                      "LGGLLG", "LGGGLL", "LGLGLG", "LGLGGL", "LGGLGL"]
    private static let ean5Parity = ["GGLLL", "GLGLL", "GLLGL", "GLLLG", "LGGLL",
                                     "LLGGL", "LLLGG", "LGLGL", "LGLLG", "LLGLG"]

    /// Modules for the 13 digits (first digit sets the parity).
    static func ean13Modules(_ code: String) -> String {
        let d = code.compactMap(\.wholeNumberValue)
        precondition(d.count == 13)
        let parity = Array(ean13Parity[d[0]])
        var m = "101"
        for i in 0..<6 { m += parity[i] == "L" ? lCodes[d[i + 1]] : gCodes[d[i + 1]] }
        m += "01010"
        for i in 7..<13 { m += rCodes[d[i]] }
        return m + "101"
    }

    static func ean5Modules(_ addOn: String) -> String {
        let d = addOn.compactMap(\.wholeNumberValue)
        precondition(d.count == 5)
        let check = (3 * (d[0] + d[2] + d[4]) + 9 * (d[1] + d[3])) % 10
        let parity = Array(ean5Parity[check])
        var m = "01011"
        for i in 0..<5 {
            if i > 0 { m += "01" }
            m += parity[i] == "L" ? lCodes[d[i]] : gCodes[d[i]]
        }
        return m
    }

    /// A PNG of the barcode on white, `module` points per bar module.
    static func png(ean13 code: String, addOn: String?, module: CGFloat = 4) -> Data {
        let main = ean13Modules(code)
        let extra = addOn.map(ean5Modules)
        let quiet: CGFloat = 12
        let gap: CGFloat = 9
        let modules = CGFloat(main.count) + (extra.map { gap + CGFloat($0.count) } ?? 0)
        let width = (modules + quiet * 2) * module
        let barHeight: CGFloat = 70 * module / 4 * 2
        let height = barHeight + 120 * module / 4
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        NSColor.black.setFill()
        let base: CGFloat = 40 * module / 4
        for (i, bit) in main.enumerated() where bit == "1" {
            NSRect(x: (quiet + CGFloat(i)) * module, y: base, width: module, height: barHeight).fill()
        }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11 * module / 2, weight: .regular)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let digits = Array(code)
        // UPC-A style: "7 61941 38584 6" under the bars (dropping the EAN 0).
        let printed = code.first == "0"
            ? "\(digits[1]) \(String(digits[2...6])) \(String(digits[7...11])) \(digits[12])"
            : "\(digits[0]) \(String(digits[1...6])) \(String(digits[7...12]))"
        NSAttributedString(string: printed, attributes: attrs)
            .draw(at: NSPoint(x: (quiet - 6) * module, y: base - 26 * module / 4))
        if let addOn, let extra {
            let start = quiet + CGFloat(main.count) + gap
            let addOnHeight = barHeight * 0.8
            for (i, bit) in extra.enumerated() where bit == "1" {
                NSRect(x: (start + CGFloat(i)) * module, y: base, width: module, height: addOnHeight).fill()
            }
            NSAttributedString(string: addOn, attributes: attrs)
                .draw(at: NSPoint(x: (start + 6) * module, y: base + addOnHeight + 4 * module / 4))
        }
        image.unlockFocus()
        let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
        return rep.representation(using: .png, properties: [:])!
    }
}
