import Foundation

/// One set of tees on a scorecard: its name (or colour) and the yardage of
/// each hole, `nil` where it could not be read.
public struct TeeSet: Hashable, Codable, Sendable {
    public let name: String
    public let yards: [Int?]

    public init(name: String, yards: [Int?]) {
        self.name = name
        self.yards = yards
    }

    public var totalYards: Int { yards.compactMap { $0 }.reduce(0, +) }
}

/// What the app accepted from a scorecard photo.
public struct Scorecard: Equatable, Sendable {
    public let pars: [Int?]
    public let tees: [TeeSet]
}

/// Reads hole pars and tee yardages from a model's description of a
/// scorecard photo.
///
/// The model is asked for `PARS: …` and one `TEE <name>: …` line per set of
/// tees. This parser decides what the app accepts: pars of 3 to 6, yardages
/// of 50 to 700, 9 or 18 holes, `?` for anything unreadable, totals (Out, In)
/// dropped, and a tee line only if it has one value per hole. The golfer then
/// checks everything before the round starts.
public enum ScorecardReader {
    public static let prompt = """
    This photo shows a golf scorecard. Read it row by row, in hole order.
    Reply with lines in exactly this form and nothing else:
    PARS: 4 4 3 5 4 4 3 4 5
    TEE Blue: 385 410 160 520 372 401 175 360 505
    TEE White: 360 390 145 495 350 380 160 340 480
    Give 9 or 18 values per line and one TEE line for each set of tees, named by the tee's name or colour. \
    Write ? for any value you cannot read clearly. Do not include totals (Out, In, Total).
    """

    public static func read(from answer: String) -> Scorecard? {
        guard let pars = pars(from: answer) else { return nil }
        var tees: [TeeSet] = []
        for rawLine in answer.split(whereSeparator: \.isNewline).map(String.init) {
            let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: " *`-#"))
            guard line.lowercased().hasPrefix("tee"),
                  let colon = line.firstIndex(of: ":")
            else { continue }
            let label = String(line[..<colon])
            let prefixLength = label.lowercased().hasPrefix("tees") ? 4 : 3
            let name = String(label.dropFirst(prefixLength)).trimmingCharacters(in: CharacterSet(charactersIn: " *`-"))
            let yards = values(in: String(line[line.index(after: colon)...]), accept: 50...700, unreadableBelow: 50)
            guard yards.count == pars.count,
                  yards.compactMap({ $0 }).count >= yards.count / 2
            else { continue }
            tees.append(TeeSet(name: name.isEmpty ? "Tees \(tees.count + 1)" : name, yards: yards))
        }
        return Scorecard(pars: pars, tees: tees)
    }

    /// One entry per hole; `nil` marks a par that could not be read. Returns
    /// nil when the answer is not a usable 9- or 18-hole list.
    public static func pars(from answer: String) -> [Int?]? {
        let lines = answer.split(whereSeparator: \.isNewline).map(String.init)
        guard let line = lines.first(where: { $0.lowercased().contains("par") }) ?? lines.first else {
            return nil
        }
        let body = line.split(separator: ":", maxSplits: 1).last.map(String.init) ?? line
        let pars = values(in: body, accept: 3...6, unreadableBelow: 3)
        guard pars.count == 9 || pars.count == 18 else { return nil }
        // A list with almost nothing readable is not worth using.
        guard pars.compactMap({ $0 }).count >= pars.count / 2 else { return nil }
        return pars
    }

    /// Numbers in `accept` are kept; `?` and numbers below `unreadableBelow`
    /// become nil (a misread); numbers above the range are totals and dropped.
    static func values(in body: String, accept: ClosedRange<Int>, unreadableBelow: Int) -> [Int?] {
        var result: [Int?] = []
        for token in body.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "|" }) {
            let word = token.trimmingCharacters(in: CharacterSet(charactersIn: "*`[]()."))
            if word == "?" {
                result.append(nil)
            } else if let value = Int(word) {
                if accept.contains(value) {
                    result.append(value)
                } else if value < unreadableBelow {
                    result.append(nil)
                }
            }
        }
        return result
    }
}
