import PDFKit

func stageTests() throws {
    func reject(_ body: () throws -> Void, line: Int = #line) {
        do { try body(); fatalError("Expected rejection at \(line)") } catch {}
    }
    var original = Chart()
    original.title = "Study • תרגיל"
    original.lines = [Line(section: "A", bars: ["C", "G/B", "", "F"]),
                      Line(section: "A", cue: "Hits", bars: ["D", "Eb", "Bbmaj7/D F/A G/B", ""])]
    let legacy = try original.encoded()
    var chart = try original.stageCopy()
    let ids = chart.lines.map(\.id)
    func bar(_ n: Int) -> Anchor { Anchor(rowID: ids[(n-1)/4], slot: (n-1)%4) }
    chart.stage!.visibleSlotsByRow = [ids[1].uuidString: 3]
    chart.stage!.chordTiming = [Timing(at: bar(7), weights: [2,1,1])]
    chart.stage!.landmarks.append(Landmark(at: bar(3), label: "B"))
    let first = chart.stage!.visits[0]
    chart.stage!.visits += [first, Visit(landmarkID: chart.stage!.landmarks[2].id, instruction: "Hold")]
    chart.stage!.repeats = [Loop(common: Span(start: bar(2), end: bar(4)), endings: [
        Ending(range: Span(start: bar(5), end: bar(6)), passes: [1], closed: true),
        Ending(range: Span(start: bar(7), end: bar(7)), passes: [2], closed: false)])]
    let map = try StageMap(chart)
    precondition(map.bars.count == 7 && map.bars[2].text.isEmpty)
    precondition(map.trace == [1,2,3,4,5,6,2,3,4,7])
    precondition(map.returns == [5: 2] && map.starts == [1])
    precondition(map.labels[0] != map.labels[4] && map.form[0].label == map.form[2].label)
    let decoded = try Chart(data: chart.encoded())
    let shifted = try StageMap(decoded.transposed(by: 2, spelling: .flats).chart)
    precondition(shifted.trace == map.trace && shifted.bars.last?.text == "Cmaj7/E G/B A/Db")
    let unchanged = try Chart(data: legacy)
    precondition(unchanged.stage == nil && original.lines[0].section == "A")
    var json = try JSONSerialization.jsonObject(with: chart.encoded()) as! [String: Any]
    json["schemaVersion"] = 99
    reject { _ = try Chart(data: JSONSerialization.data(withJSONObject: json)) }
    json["schemaVersion"] = 1
    json["future"] = true
    reject { _ = try Chart(data: JSONSerialization.data(withJSONObject: json)) }
    func invalid(_ edit: (inout Chart) -> Void, line: Int = #line) {
        var c = chart
        edit(&c)
        reject({ _ = try c.encoded() }, line: line)
    }
    invalid { $0.lines[1].id = ids[0] }
    invalid { $0.lines[0].bars.removeLast() }
    invalid { $0.lines[1].bars[3] = "G" }
    invalid { $0.lines[0].start = true }
    invalid { $0.stage!.visibleSlotsByRow[ids[1].uuidString] = 0 }
    invalid { $0.stage!.landmarks[0].at = bar(8) }
    invalid { $0.stage!.visits[0].landmarkID = UUID() }
    invalid { $0.stage!.repeats[0].plays = 3 }
    invalid { $0.stage!.repeats[0].endings[0].passes = [2] }
    invalid { $0.stage!.repeats[0].endings[0].range.start = bar(6) }
    invalid { $0.stage!.repeats.append(Loop(common: Span(start: bar(3), end: bar(4)))) }
    invalid { $0.stage!.chordTiming[0].weights = [1,0,1] }
    invalid { $0.lines.swapAt(0,1) }
    invalid { $0.lines.removeLast() }
    invalid { $0.stage!.confirmedTrace = [bar(1)] }
    invalid { $0.lines[0].bars = ["C","D","%2",""]; $0.stage!.pageStarts = [bar(4)] }
    var high = chart
    high.stage!.repeats[0].plays = 12
    high.stage!.repeats[0].endings[0].passes = Array(1...11)
    high.stage!.repeats[0].endings[1].passes = [12]
    let extended = try StageMap(high)
    precondition(extended.returns[5] == 12 && extended.trace.count == 60)
}
