import Foundation

struct StageError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}

struct Anchor: Codable, Hashable {
    var rowID: UUID
    var slot: Int
}
struct Landmark: Codable {
    var id = UUID()
    var at: Anchor
    var label: String
}
struct Visit: Codable {
    var landmarkID: UUID
    var instruction = ""
}
struct Timing: Codable {
    var at: Anchor
    var weights: [Int]
}
struct Span: Codable {
    var start, end: Anchor
}
struct Ending: Codable {
    var range: Span
    var passes: [Int]
    var closed: Bool
}
struct Loop: Codable {
    var common: Span
    var plays = 2
    var endings: [Ending] = []
}
struct Direction: Codable {
    enum Kind: String, Codable { case stop, fine, daCapo, dalSegno, toCoda }
    var after: Anchor
    var encounter: Int
    var kind: Kind
    var target: Anchor?
}
struct Stage: Codable {
    var visibleSlotsByRow: [String:Int] = [:]
    var landmarks: [Landmark] = []
    var visits: [Visit] = []
    var repeats: [Loop] = []
    var chordTiming: [Timing] = []
    var pageStarts: [Anchor] = []
    var navigation: [Direction]?
    var confirmedTrace: [Anchor]?
    var sourceBars: [SourceBar]?
    var cues: [BarCue]?
}
struct SourceBar: Codable {
    var at: Anchor
    var number: Int
}
struct BarCue: Codable {
    var at: Anchor
    var text: String
}
struct Score: Codable {
    var title = "", artist = "", meter = "4/4"
    var lines = [Line()]
}
private struct StageFile: Codable {
    var schemaVersion: Int
    var chart: Score
    var stage: Stage
}

extension Chart {
    init(data: Data) throws {
        self.init()
        let json = try JSONSerialization.jsonObject(with: data)
        let decoder = JSONDecoder()
        if (json as? [String: Any])?["schemaVersion"] != nil {
            let file = try decoder.decode(StageFile.self, from: data)
            guard file.schemaVersion == 1 else { throw StageError("Unsupported chart version.") }
            score = file.chart
            stage = file.stage
        } else {
            score = try decoder.decode(Score.self, from: data)
        }
        // Codable silently ignores unknown keys. Refuse lossy opens, including nested extensions.
        let saved = try JSONSerialization.jsonObject(with: encoded())
        guard Self.preservesFields(json, saved) else {
            throw StageError("This chart has fields this version cannot preserve.")
        }
    }

    private static func preservesFields(_ input: Any, _ output: Any) -> Bool {
        if let a = input as? [String:Any], let b = output as? [String:Any] {
            return a.allSatisfy { key, value in
                guard let saved = b[key] else { return false }
                return preservesFields(value, saved)
            }
        }
        if let a = input as? [Any], let b = output as? [Any] {
            return a.count == b.count && zip(a,b).allSatisfy { preservesFields($0, $1) }
        }
        return true
    }

    func validateRows() throws {
        guard !lines.isEmpty, lines.allSatisfy({ $0.bars.count == 4 }),
              Set(lines.map(\.id)).count == lines.count else { throw CocoaError(.fileReadCorruptFile) }
    }

    func encoded(pretty: Bool = false) throws -> Data {
        let encoder = JSONEncoder()
        if pretty { encoder.outputFormatting = [.prettyPrinted, .sortedKeys] }
        if let stage {
            _ = try StageMap(self)
            return try encoder.encode(StageFile(schemaVersion: 1, chart: score, stage: stage))
        }
        try validateRows()
        return try encoder.encode(score)
    }

    func stageCopy() throws -> Chart {
        guard stage == nil, !lines.contains(where: { $0.start || $0.end }) else {
            throw StageError("Use a legacy copy with repeat flags reviewed and cleared first.")
        }
        var copy = self
        var notation = Stage()
        for (i,line) in lines.enumerated() where !line.section.isEmpty {
            let mark = Landmark(at: Anchor(rowID: line.id, slot: 0), label: line.section)
            notation.landmarks.append(mark)
            notation.visits.append(Visit(landmarkID: mark.id))
            copy.lines[i].section = ""
        }
        copy.stage = notation
        _ = try StageMap(copy)
        return copy
    }

    func visible(_ line: Line) -> Int { stage?.visibleSlotsByRow[line.id.uuidString] ?? 4 }
}

// All geometry uses zero-based written indices. Only the printed numbers and trace are one-based.
struct StageMap {
    struct Bar {
        let at: Anchor
        let text: String
        var cue: String
        var copy = 0
        var weights: [Int] = []
    }
    struct Bracket {
        let range: ClosedRange<Int>
        let passes: [Int]
        let closed: Bool
    }
    var bars: [Bar] = []
    var labels: [Int:String] = [:]
    var form: [(label: String, instruction: String)] = []
    var starts = Set<Int>()
    var returns: [Int:Int] = [:]
    var brackets: [Bracket] = []
    var trace: [Int] = []
    var pageStarts = Set<Int>()
    var unsafeTurns = Set<Int>()

    init(_ chart: Chart) throws {
        try chart.validateRows()
        guard let stage = chart.stage,
              Set(stage.visibleSlotsByRow.keys).isSubset(of: Set(chart.lines.map { $0.id.uuidString })) else {
            throw StageError("Unknown row in stage notation.")
        }
        var positions: [Anchor:Int] = [:]
        var interiors = Set<Int>()
        for (row,line) in chart.lines.enumerated() {
            let count = chart.visible(line)
            guard (1...4).contains(count), line.bars.dropFirst(count).allSatisfy(\.isEmpty),
                  !line.start, !line.end, line.section.isEmpty else {
                throw StageError("Row \(row+1) needs 1–4 visible bars, empty padding and no legacy marks.")
            }
            for slot in 0..<count {
                let at = Anchor(rowID: line.id, slot: slot)
                let index = bars.count
                positions[at] = index
                var bar = Bar(at: at, text: line.bars[slot], cue: slot == 0 ? line.cue : "")
                if let length = chart.repeatLength(row: row, column: slot) {
                    guard index >= length, slot + length <= count else {
                        throw StageError("Incomplete measure copy at bar \(index+1).")
                    }
                    bar.copy = length
                    interiors.formUnion((index+1)..<(index+length))
                }
                bars.append(bar)
            }
        }
        func locate(_ at: Anchor) throws -> Int {
            guard let i = positions[at] else { throw StageError("Missing or hidden measure anchor.") }
            return i
        }
        func start(_ at: Anchor) throws -> Int {
            let i = try locate(at)
            guard !interiors.contains(i) else { throw StageError("Bar \(i+1) is inside a measure copy.") }
            return i
        }
        func span(_ s: Span) throws -> ClosedRange<Int> {
            let i = try start(s.start), j = try locate(s.end)
            guard i <= j, !interiors.contains(j+1) else {
                throw StageError("Invalid range or split measure copy at bar \(j+1).")
            }
            return i...j
        }
        var sources = Set<Int>()
        for source in stage.sourceBars ?? [] {
            guard source.number > 0, sources.insert(try locate(source.at)).inserted else {
                throw StageError("Invalid source correspondence.")
            }
        }
        for cue in stage.cues ?? [] {
            let i = try start(cue.at)
            guard bars[i].cue.isEmpty, !cue.text.isEmpty else { throw StageError("Check cues at bar \(i+1).") }
            bars[i].cue = cue.text
        }
        for timing in stage.chordTiming {
            let i = try start(timing.at)
            guard bars[i].copy == 0, bars[i].weights.isEmpty, !timing.weights.isEmpty,
                  timing.weights.count == bars[i].text.split(whereSeparator: \.isWhitespace).count,
                  timing.weights.allSatisfy({ (1...1000000).contains($0) }) else {
                throw StageError("Check timing weights at bar \(i+1).")
            }
            bars[i].weights = timing.weights
        }
        let names = Dictionary(grouping: stage.landmarks, by: \.label)
        var sites: [UUID:String] = [:]
        for mark in stage.landmarks {
            let i = try start(mark.at)
            guard !mark.label.allSatisfy(\.isWhitespace), sites[mark.id] == nil, labels[i] == nil else {
                throw StageError("Missing or duplicate landmark at bar \(i+1).")
            }
            let label = names[mark.label]!.count > 1 ? "\(mark.label) · \(i+1)" : mark.label
            labels[i] = label
            sites[mark.id] = label
        }
        guard Set(sites.values).count == sites.count else { throw StageError("Ambiguous landmark labels.") }
        form = try stage.visits.map {
            guard let label = sites[$0.landmarkID] else { throw StageError("Missing form landmark.") }
            return (label, $0.instruction)
        }
        var cursor = 0
        let loops = try stage.repeats.map { (try span($0.common), $0) }.sorted { $0.0.lowerBound < $1.0.lowerBound }
        for (common,loop) in loops {
            let first = common.lowerBound
            guard first >= cursor, (2...128).contains(loop.plays) else {
                throw StageError("Overlapping repeat or unsupported count at bar \(first+1).")
            }
            starts.insert(first)
            trace.append(contentsOf: (cursor..<first).map { $0+1 })
            var back = common.upperBound
            var exit: ClosedRange<Int>?
            if !loop.endings.isEmpty {
                let endings = loop.endings
                guard endings.count == 2, endings[0].passes == Array(1..<loop.plays),
                      endings[1].passes == [loop.plays], endings[0].closed else {
                    throw StageError("Expected one closed returning ending and one final exit at bar \(first+1).")
                }
                var next = back+1
                for ending in endings {
                    let range = try span(ending.range)
                    guard range.lowerBound == next else { throw StageError("Expected ending at bar \(next+1).") }
                    brackets.append(Bracket(range: range, passes: ending.passes, closed: ending.closed))
                    next = range.upperBound+1
                }
                back = brackets[brackets.count-2].range.upperBound
                exit = brackets.last!.range
            }
            returns[back] = loop.plays
            cursor = (exit?.upperBound ?? back)+1
            unsafeTurns.formUnion((first+1)..<cursor)
            guard (back-first+1) <= (100000-trace.count)/loop.plays else {
                throw StageError("Repeat traversal exceeds the safety limit.")
            }
            for pass in 1...loop.plays {
                if pass == loop.plays, let exit {
                    trace += common.map { $0+1 } + exit.map { $0+1 }
                } else {
                    trace += (first...back).map { $0+1 }
                }
            }
        }
        trace += (cursor..<bars.count).map { $0+1 }
        guard trace.count <= 100000 else { throw StageError("Traversal exceeds the safety limit.") }
        if let directions = stage.navigation, !directions.isEmpty {
            guard stage.confirmedTrace != nil else { throw StageError("Confirm traversal before enabling jumps.") }
            try follow(directions, positions: positions, interiors: interiors)
        }
        if let confirmed = stage.confirmedTrace {
            let visits = trace.compactMap { labels[$0-1] }
            guard try confirmed.map({ try locate($0)+1 }) == trace,
                  form.isEmpty || visits == form.map(\.label) else {
                throw StageError("Written directions or form disagree with the confirmed traversal.")
            }
        }
        for anchor in stage.pageStarts {
            let i = try start(anchor)
            guard i > 0, !unsafeTurns.contains(i), pageStarts.insert(i).inserted else {
                throw StageError("Unsafe or redundant page break at bar \(i+1).")
            }
        }
    }

    // Jumps are explicit one-shot edges in the expanded repeat order. Never parse a cue as a jump.
    private mutating func follow(_ directions: [Direction], positions: [Anchor:Int], interiors: Set<Int>) throws {
        var edges: [Int:[Int:Int]] = [:]
        for direction in directions {
            guard let from = positions[direction.after], !interiors.contains(from+1),
                  !bars[from].cue.isEmpty, direction.encounter > 0,
                  edges[from]?[direction.encounter] == nil else {
                throw StageError("Each direction needs a visible cue and a unique positive encounter.")
            }
            let destination: Int
            switch direction.kind {
            case .stop, .fine:
                guard direction.target == nil else { throw StageError("A stop cannot have a destination.") }
                destination = trace.count
            case .daCapo, .dalSegno, .toCoda:
                guard let target = direction.target, let to = positions[target], !interiors.contains(to),
                      let offset = trace.firstIndex(of: to+1),
                      (direction.kind == .daCapo ? to == 0 : direction.kind == .dalSegno ? to < from : to > from)
                else { throw StageError("Invalid jump at bar \(from+1).") }
                unsafeTurns.formUnion((min(from,to)+1)..<(max(from,to)+1))
                destination = offset
            }
            edges[from, default: [:]][direction.encounter] = destination
        }
        var played: [Int] = []
        var encounters: [Int:Int] = [:]
        var cursor = 0, taken = 0
        while cursor < trace.count {
            guard played.count < 100000 else { throw StageError("Jump traversal exceeds the safety limit.") }
            let bar = trace[cursor]-1
            played.append(bar+1)
            encounters[bar, default: 0] += 1
            if let target = edges[bar]?[encounters[bar]!] {
                cursor = target
                taken += 1
            } else { cursor += 1 }
        }
        guard taken == directions.count else { throw StageError("Unreachable direction.") }
        trace = played
    }
}

extension Chart {
    enum RowEdit { case insert(Line), duplicate, move(Int), delete }

    func editing(_ index: Int, _ edit: RowEdit) throws -> Chart {
        var result = self
        let line = lines[index]
        switch edit {
        case .insert(let new):
            result.lines.insert(new, at: index+1)
        case .duplicate:
            var copy = line
            copy.id = UUID()
            result.lines.insert(copy, at: index+1)
            if let stage {
                result.stage!.visibleSlotsByRow[copy.id.uuidString] = visible(line)
                for timing in stage.chordTiming where timing.at.rowID == line.id {
                    result.stage!.chordTiming.append(Timing(at: Anchor(rowID: copy.id, slot: timing.at.slot),
                                                            weights: timing.weights))
                }
            }
        case .move(let other):
            result.lines.swapAt(index,other)
        case .delete:
            result.lines.remove(at: index)
            result.stage?.visibleSlotsByRow.removeValue(forKey: line.id.uuidString)
        }
        try result.validateRows()
        if stage != nil { _ = try StageMap(result) }
        return result
    }
}
