import Testing
@testable import RememberKit

@Suite struct ISBNHyphenatorTests {
    @Test func hyphenatesADCTrade() {
        #expect(ISBNHyphenator.hyphenate("9781401294854") == "978-1-4012-9485-4")
    }

    @Test func hyphenatesANovel() {
        #expect(ISBNHyphenator.hyphenate("9780441007462") == "978-0-441-00746-2")
    }

    @Test func hyphenatesA979() {
        #expect(ISBNHyphenator.hyphenate("9791032305690") == "979-10-323-0569-0")
    }

    /// 978-6800000… falls between the 978 rules (6600000-6699999, 6999000-).
    @Test func unknownRangeIsNil() {
        #expect(ISBNHyphenator.hyphenate("9786800000000") == nil)
    }

    @Test func notThirteenDigitsIsNil() {
        #expect(ISBNHyphenator.hyphenate("978044100746") == nil)
    }

    /// DC prints 978-1-79950-117-6, a digit longer than the table's
    /// 978-1-7995-0117-6, so that's offered second.
    @Test func formsTryTheTableThenALongerPublisher() {
        #expect(ISBNHyphenator.forms("9781799501176") == ["978-1-7995-0117-6", "978-1-79950-117-6"])
    }

    /// Any ISBN with a title part of 2+ digits gets the longer form too.
    @Test func aNovelAlsoGetsALongerForm() {
        let forms = ISBNHyphenator.forms("9780441007462")
        #expect(forms.first == "978-0-441-00746-2")
        #expect(forms == ["978-0-441-00746-2", "978-0-4410-0746-2"])
    }
}
