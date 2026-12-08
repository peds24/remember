import Foundation
import Observation

/// The scanner's confirm card for a comic: the 12 digits from the bars, the
/// 5 add-on digits read as text, and the issue Metron finds for them. Any
/// edit drops the match, so "Add" can't add an issue for the old digits.
@MainActor
@Observable
public final class ComicConfirmModel {
    public enum State: Equatable {
        /// The add-on is missing or not 5 digits yet.
        case needsAddOn
        case lookingUp
        case one(IssueCandidate)
        case several([IssueCandidate])
        case problem(String)
    }

    public var upc: String { didSet { if upc != oldValue { invalidate() } } }
    public var addOn: String { didSet { if addOn != oldValue { invalidate() } } }
    public private(set) var state: State = .needsAddOn

    private let lookup: LookupService
    /// Bumped on every edit, so a lookup that comes back late is dropped.
    private var generation = 0

    public init(upc: String, addOn: String?, lookup: LookupService) {
        self.upc = upc
        self.addOn = addOn ?? ""
        self.lookup = lookup
    }

    public static let addOnHint = "Type the 5 digits printed above the small barcode on the right."

    /// The code as typed after `add`: the UPC plus the add-on.
    public var query: String { upc + addOn }

    /// Looks up the full code, or the 12 digits alone when the add-on is
    /// empty (Metron then lists that run's issues). A partly typed add-on
    /// waits.
    public func lookUp() async {
        let wanted = addOn.isEmpty ? 12 : 17
        guard let code = UPC.normalize(query), code.count == wanted else {
            state = .needsAddOn
            return
        }
        state = .lookingUp
        // Each lookup gets its own number, so only the newest one's answer
        // counts, whatever order they come back in.
        generation += 1
        let asked = generation
        let found = await lookup.lookup(code)
        // The card's view task is cancelled when the card redraws. A
        // cancelled lookup's error isn't a Metron problem, so it's dropped.
        guard asked == generation, !Task.isCancelled else { return }
        if let problem = found.metronProblem {
            state = .problem(problem.userMessage(forUPC: true))
        } else {
            switch found.issues.count {
            case 0:
                // With no add-on, typing it is the way to a match.
                state = .problem(addOn.isEmpty ? "Nothing found. \(Self.addOnHint)" : "Nothing found.")
            case 1: state = .one(found.issues[0])
            default: state = .several(found.issues)
            }
        }
    }

    private func invalidate() {
        generation += 1
        state = .needsAddOn
    }
}
