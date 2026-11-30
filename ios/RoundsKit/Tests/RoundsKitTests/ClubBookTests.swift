import Testing
@testable import RoundsKit

struct ClubBookTests {
    let samples = [
        ClubSample(club: .iron(7), yards: 150),
        ClubSample(club: .iron(7), yards: 155),
        ClubSample(club: .iron(7), yards: 148),
        ClubSample(club: .driver, yards: 250),
        ClubSample(club: .driver, yards: 240),
        ClubSample(club: .pitchingWedge, yards: 110),
        ClubSample(club: .putter, yards: 5),
        ClubSample(club: .iron(9), yards: 900),
    ]

    @Test func mediansPerClubLongestFirst() {
        let book = ClubBook.distances(from: samples)
        #expect(book == [
            ClubDistance(club: .driver, typicalYards: 245, shots: 2),
            ClubDistance(club: .iron(7), typicalYards: 150, shots: 3),
            ClubDistance(club: .pitchingWedge, typicalYards: 110, shots: 1),
        ])
    }

    @Test func suggestsClosestClub() {
        let book = ClubBook.distances(from: samples)
        #expect(ClubBook.suggest(forYards: 145, in: book)?.club == .iron(7))
        #expect(ClubBook.suggest(forYards: 120, in: book)?.club == .pitchingWedge)
        #expect(ClubBook.suggest(forYards: 230, in: book)?.club == .driver)
    }

    @Test func tieGoesToTheLongerClub() {
        let book = ClubBook.distances(from: samples)
        // 130 is 20 from the 7i (150) and 20 from the PW (110).
        #expect(ClubBook.suggest(forYards: 130, in: book)?.club == .iron(7))
    }

    @Test func emptyBook() {
        #expect(ClubBook.suggest(forYards: 150, in: []) == nil)
        #expect(ClubBook.describe([]) == "Typical club distances: none logged yet")
    }

    @Test func describeListsClubs() {
        let text = ClubBook.describe(ClubBook.distances(from: samples))
        #expect(text == "Typical club distances from the golfer's logged shots: Driver 245 y (2 shots), 7i 150 y (3 shots), PW 110 y (1 shot)")
    }

    @Test func medianOfEvenCountRounds() {
        #expect(ClubBook.median([240, 251]) == 246)
        #expect(ClubBook.median([1]) == 1)
    }
}
