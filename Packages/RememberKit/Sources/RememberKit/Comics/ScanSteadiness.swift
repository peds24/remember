import Foundation

/// A scan result the scanner acts on.
public enum ScanOutcome: Sendable, Equatable {
    case isbn(String)
    case comic(upc: String, addOn: String?)
    /// Not a book or comic barcode. A hint only; the scanner keeps looking.
    case other(String)
}

/// Turns one reading per camera frame into a result once it's steady, so a
/// half-visible barcode doesn't trigger anything.
///
/// - An ISBN (or another barcode) counts after the same code shows in
///   `framesToSettle` frames in a row.
/// - A comic's UPC settles the same way. That starts a wait of `addOnWait`
///   seconds for the add-on, which counts once the same 5 digits have shown
///   `addOnReadsToSettle` times. When the wait runs out, the comic comes back
///   with no add-on.
public struct ScanSteadiness: Sendable {
    public static let framesToSettle = 3
    public static let addOnReadsToSettle = 2
    public static let addOnWait: TimeInterval = 3

    private enum Key: Equatable {
        case isbn(String), upc(String), other(String)
    }

    private var candidate: Key?
    private var streak = 0
    private var settledUPC: String?
    private var settledAt: TimeInterval = 0
    private var addOnReads: [String: Int] = [:]

    public init() {}

    public mutating func reset() {
        self = ScanSteadiness()
    }

    public mutating func feed(_ reading: ScanReading, at time: TimeInterval) -> ScanOutcome? {
        if let upc = settledUPC {
            if case .comic(let other, _) = reading, other != upc {
                reset()
                return feedUnsettled(reading, at: time)
            }
            if case .comic(_, let addOn?) = reading, count(addOn) {
                defer { reset() }
                return .comic(upc: upc, addOn: addOn)
            }
            if time - settledAt >= Self.addOnWait {
                defer { reset() }
                return .comic(upc: upc, addOn: nil)
            }
            return nil
        }
        return feedUnsettled(reading, at: time)
    }

    private mutating func feedUnsettled(_ reading: ScanReading, at time: TimeInterval) -> ScanOutcome? {
        let key: Key
        switch reading {
        case .isbn(let code): key = .isbn(code)
        case .comic(let upc, _): key = .upc(upc)
        case .other(let code): key = .other(code)
        case .nothing:
            candidate = nil
            streak = 0
            return nil
        }
        if key == candidate {
            streak += 1
        } else {
            candidate = key
            streak = 1
        }
        guard streak >= Self.framesToSettle else { return nil }

        switch key {
        case .isbn(let code):
            reset()
            return .isbn(code)
        case .other(let code):
            reset()
            return .other(code)
        case .upc(let upc):
            settledUPC = upc
            settledAt = time
            if case .comic(_, let addOn?) = reading { _ = count(addOn) }
            return nil
        }
    }

    /// Tallies an add-on read. True once it has been seen often enough.
    private mutating func count(_ addOn: String) -> Bool {
        addOnReads[addOn, default: 0] += 1
        return addOnReads[addOn, default: 0] >= Self.addOnReadsToSettle
    }
}
