import Testing
@testable import RoundsKit

struct ScorecardReaderTests {
    @Test func readsNineHoles() {
        #expect(ScorecardReader.pars(from: "PARS: 4 4 3 5 4 4 3 4 5") == [4, 4, 3, 5, 4, 4, 3, 4, 5])
    }

    @Test func readsEighteenWithUnknowns() {
        let answer = "PARS: 4 5 3 4 4 ? 4 3 5 4 4 3 5 4 4 3 ? 5"
        let pars = ScorecardReader.pars(from: answer)
        #expect(pars?.count == 18)
        #expect(pars?[5] == .some(nil))
        #expect(pars?[16] == .some(nil))
        #expect(pars?[0] == 4)
    }

    @Test func dropsTotalsAndFormatting() {
        #expect(ScorecardReader.pars(from: "**PARS:** 4, 4, 3, 5, 4, 4, 3, 4, 5 | 36")
            == [4, 4, 3, 5, 4, 4, 3, 4, 5])
    }

    @Test func findsTheParsLineAmongChatter() {
        let answer = "Here is what I can read.\nPARS: 5 4 3 4 4 4 3 5 4\nHope that helps!"
        #expect(ScorecardReader.pars(from: answer) == [5, 4, 3, 4, 4, 4, 3, 5, 4])
    }

    @Test func rejectsWrongCounts() {
        #expect(ScorecardReader.pars(from: "PARS: 4 4 3") == nil)
        #expect(ScorecardReader.pars(from: "PARS: 4 4 3 5 4 4 3 4 5 4") == nil)
    }

    @Test func rejectsMostlyUnreadable() {
        #expect(ScorecardReader.pars(from: "PARS: ? ? ? ? ? ? 4 4 4") == nil)
    }

    @Test func rejectsNonAnswers() {
        #expect(ScorecardReader.pars(from: "I can't see a scorecard in this photo.") == nil)
        #expect(ScorecardReader.pars(from: "") == nil)
    }

    @Test func misreadSmallNumbersBecomeUnknown() {
        #expect(ScorecardReader.pars(from: "PARS: 4 4 2 5 4 4 3 4 5")?[2] == .some(nil))
    }
}

struct ScorecardTeesTests {
    @Test func readsParsAndTwoTees() {
        let answer = """
        PARS: 4 4 3 5 4 4 3 4 5
        TEE Blue: 385 410 160 520 372 401 175 360 505 | 3288
        **TEE Silver:** 360 390 145 495 350 380 160 340 480
        """
        let card = ScorecardReader.read(from: answer)
        #expect(card?.pars == [4, 4, 3, 5, 4, 4, 3, 4, 5])
        #expect(card?.tees.map(\.name) == ["Blue", "Silver"])
        #expect(card?.tees.first?.yards.first == .some(385))
        #expect(card?.tees.first?.totalYards == 3288)
    }

    @Test func teeWithWrongCountIsDropped() {
        let answer = "PARS: 4 4 3 5 4 4 3 4 5\nTEE Red: 300 320 120\nTEES Gold: 400 420 170 530 380 410 180 370 515"
        let card = ScorecardReader.read(from: answer)
        #expect(card?.tees.map(\.name) == ["Gold"])
    }

    @Test func unreadableYardagesAreFlagged() {
        let answer = "PARS: 4 4 3 5 4 4 3 4 5\nTEE White: 360 ? 145 495 350 30 160 340 480"
        let yards = ScorecardReader.read(from: answer)?.tees.first?.yards
        #expect(yards?[1] == .some(nil))
        #expect(yards?[5] == .some(nil))
        #expect(yards?.count == 9)
    }

    @Test func parsOnlyCardHasNoTees() {
        #expect(ScorecardReader.read(from: "PARS: 4 4 3 5 4 4 3 4 5")?.tees == [])
        #expect(ScorecardReader.read(from: "no scorecard here") == nil)
    }
}
