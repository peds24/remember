import Testing
@testable import RememberKit

@Suite struct UPCTests {
    @Test func validTwelveDigits() {
        #expect(UPC.normalize("036000291452") == "036000291452")
    }

    @Test func validSeventeenDigits() {
        #expect(UPC.normalize("76194138741301411") == "76194138741301411")
    }

    @Test func seventeenTypedWithASpaceAndHyphens() {
        #expect(UPC.normalize("761941387413 01411") == "76194138741301411")
        #expect(UPC.normalize("7-61941-38741-3 01411") == "76194138741301411")
    }

    @Test func badCheckDigit() {
        #expect(UPC.normalize("036000291453") == nil)
        #expect(UPC.normalize("76194138741401411") == nil)
    }

    @Test func leadingZeroEANForms() {
        #expect(UPC.normalize("0036000291452") == "036000291452")
        #expect(UPC.normalize("076194138741301411") == "76194138741301411")
    }

    @Test func otherInputs() {
        #expect(UPC.normalize("03600029145X") == nil)
        #expect(UPC.normalize("123456789012345") == nil)
        #expect(UPC.normalize("") == nil)
    }
}
