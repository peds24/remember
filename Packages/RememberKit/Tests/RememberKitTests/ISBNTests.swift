import Testing
@testable import RememberKit

@Suite struct ISBNTests {
    @Test func isbn10WithHyphensBecomesIsbn13() {
        #expect(ISBN.normalize("0-306-40615-2") == "9780306406157")
    }

    @Test func isbn10WithLowercaseXCheckDigit() {
        #expect(ISBN.normalize("080442957x") == "9780804429573")
    }

    @Test func isbn13WithHyphensIsStripped() {
        #expect(ISBN.normalize("978-0-306-40615-7") == "9780306406157")
    }

    @Test func isbn13WithBadCheckDigitIsRejected() {
        #expect(ISBN.normalize("9780306406158") == nil)
    }

    @Test func isbn13WithBadPrefixIsRejected() {
        #expect(ISBN.normalize("1234567890123") == nil)
    }

    @Test func titleIsNotAnIsbn() {
        #expect(ISBN.normalize("project hail mary") == nil)
    }

    @Test func isbn10WithBadCheckDigitIsRejected() {
        #expect(ISBN.normalize("0306406153") == nil)
    }
}
