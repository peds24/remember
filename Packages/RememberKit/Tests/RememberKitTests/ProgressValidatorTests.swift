import Testing
@testable import RememberKit

@Suite struct ProgressValidatorTests {
    @Test func zeroIsAllowed() {
        #expect(ProgressValidator.validate(0, total: 320, unit: .page) == .success(0))
    }

    @Test func theTotalItselfIsAllowed() {
        #expect(ProgressValidator.validate(320, total: 320, unit: .page) == .success(320))
    }

    @Test func overTheTotalIsRejected() {
        let result = ProgressValidator.validate(321, total: 320, unit: .page)
        #expect(result == .failure(.overTotal(320, .page)))
        #expect(ProgressError.overTotal(320, .page).message == "This book has 320 pages.")
    }

    @Test func negativeIsRejected() {
        #expect(ProgressValidator.validate(-1, total: 320, unit: .page) == .failure(.negative))
        #expect(ProgressError.negative.message == "Can't be below 0.")
    }

    @Test func noTotalAllowsAnyNumber() {
        #expect(ProgressValidator.validate(9999, total: nil, unit: .page) == .success(9999))
    }

    @Test func singularUnit() {
        #expect(ProgressError.overTotal(1, .page).message == "This book has 1 page.")
    }

    @Test func chapters() {
        #expect(ProgressError.overTotal(12, .chapter).message == "This book has 12 chapters.")
    }
}

@Suite struct LibraryErrorTests {
    @Test func messages() {
        #expect(LibraryError.blankTitle.errorDescription == "Title can't be empty.")
        #expect(LibraryError.invalidCount.errorDescription == "Page and chapter counts have to be 1 or more.")
        #expect(LibraryError.noOpenReading.errorDescription == "You're not reading this book right now.")
        #expect(LibraryError.alreadyOpen.errorDescription == "You're already reading this.")
        #expect(LibraryError.nothingToUndo.errorDescription == "There's nothing to undo.")
        #expect(LibraryError.unitLocked.errorDescription == "Can't switch between pages and chapters after you've logged progress.")
        #expect(LibraryError.invalidRating.errorDescription == "Ratings go from 1 to 5.")
        #expect(LibraryError.progressOnReview.errorDescription == "Review entries don't have a stopping point.")
        #expect(LibraryError.progress(.negative).errorDescription == "Can't be below 0.")
        #expect(LibraryError.saveFailed("disk full").errorDescription == "Couldn't save: disk full")
    }
}
