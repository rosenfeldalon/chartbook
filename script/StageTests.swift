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
    let marks = chart.stage!.landmarks
    let middle = Visit(landmarkID: marks[2].id)
    chart.stage!.visits = [Visit(landmarkID: marks[0].id), middle, Visit(landmarkID: marks[1].id),
                           Visit(landmarkID: middle.landmarkID, instruction: "Take second ending")]
    chart.stage!.repeats = [Loop(common: Span(start: bar(2), end: bar(4)), endings: [
        Ending(range: Span(start: bar(5), end: bar(6)), passes: [1], closed: true),
        Ending(range: Span(start: bar(7), end: bar(7)), passes: [2], closed: false)])]
    let map = try StageMap(chart)
    precondition(map.bars.count == 7 && map.bars[2].text.isEmpty)
    precondition(map.trace == [1,2,3,4,5,6,2,3,4,7])
    precondition(map.returns == [5: 2] && map.starts == [1])
    precondition(map.labels[0] != map.labels[4] && map.form[1].label == map.form[3].label)
    let decoded = try Chart(data: chart.encoded())
    let shifted = try StageMap(decoded.transposed(by: 2, spelling: .flats).chart)
    precondition(shifted.trace == map.trace && shifted.bars.last?.text == "Cmaj7/E G/B A/Db")
    reject { _ = try JSONDecoder().decode(Score.self, from: chart.encoded()) }
    let unchanged = try Chart(data: legacy)
    reject { _ = try Chart(data: Data(String(decoding: legacy, as: UTF8.self)
        .replacingOccurrences(of: ids[0].uuidString, with: "bad-id").utf8)) }
    var flagged = original
    flagged.lines[0].start = true
    reject { _ = try flagged.stageCopy() }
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
    var correspondence = chart
    correspondence.stage!.sourceBars = [SourceBar(at: bar(1), number: 1), SourceBar(at: bar(7), number: 23)]
    let saved = try Chart(data: correspondence.encoded())
    precondition(saved.stage?.sourceBars?.last?.number == 23)
    let extended = try StageMap(high)
    precondition(extended.returns[5] == 12 && extended.trace.count == 60)
    let duplicate = try chart.editing(1, .duplicate)
    precondition(duplicate.lines[2].id != ids[1] && duplicate.visible(duplicate.lines[2]) == 3)
    precondition(duplicate.stage!.landmarks.count == 3 && duplicate.stage!.chordTiming.count == 2)
    reject { _ = try chart.editing(1, .delete) }
    reject { _ = try chart.editing(0, .move(1)) }
    let moved = try original.stageCopy().editing(0, .move(1))
    precondition(moved.lines[1].id == ids[0])
    let inserted = try moved.editing(1, .insert(Line()))
    let deleted = try inserted.editing(2, .delete)
    precondition(deleted.lines.map(\.id) == moved.lines.map(\.id))
    var copies = try original.stageCopy()
    copies.lines[1].bars = ["%4", "", "", ""]
    let grouped = try StageLayout(copies)
    precondition(grouped.systems[1].cells.count == 1 && grouped.systems[1].cells[0].end == 7)
    copies.stage!.landmarks[1].at = bar(6)
    reject { _ = try StageMap(copies) }
    var routed = try original.stageCopy()
    routed.stage!.cues = [BarCue(at: bar(4), text: "To Coda"), BarCue(at: bar(6), text: "D.S."),
                          BarCue(at: bar(7), text: "Coda"), BarCue(at: bar(8), text: "Fine")]
    routed.stage!.navigation = [
        Direction(after: bar(6), encounter: 1, kind: .dalSegno, target: bar(2)),
        Direction(after: bar(4), encounter: 2, kind: .toCoda, target: bar(7)),
        Direction(after: bar(8), encounter: 1, kind: .fine)]
    reject { _ = try StageMap(routed) }
    routed.stage!.confirmedTrace = [1,2,3,4,5,6,2,3,4,7,8].map(bar)
    let route = try StageMap(routed)
    precondition(route.trace == [1,2,3,4,5,6,2,3,4,7,8])
    routed.stage!.pageStarts = [bar(7)]
    reject { _ = try StageMap(routed) }
    routed.stage!.pageStarts = []
    routed.stage!.navigation![0].kind = .daCapo
    reject { _ = try StageMap(routed) }
    routed.stage!.navigation![0].target = bar(1)
    routed.stage!.confirmedTrace!.insert(bar(1), at: 6)
    let returnVisit = routed.stage!.visits[0]
    routed.stage!.visits.append(returnVisit)
    routed.stage!.navigation![2].kind = .stop
    _ = try StageMap(routed)
    chart.stage!.confirmedTrace = map.trace.map(bar)
    try geometryTests(chart, high)
}

private func geometryTests(_ chart: Chart, _ high: Chart) throws {
    let layout = try StageLayout(chart)
    precondition(layout.pages.count == 1)
    let last = layout.systems.last!.cells.last!
    precondition(last.starts == [0,0.5,0.75] && last.width > 125)
    let counted = try StageLayout(high)
    precondition(counted.systems.flatMap(\.fragments).compactMap(\.number) == ["1–11.", "12."])
    var long = Chart()
    long.title = "Study • תרגיל"
    long.meter = "12/8"
    long.lines = (0..<44).map { _ in Line(bars: ["F", "C/E", "", "Dm7"]) }
    long = try long.stageCopy()
    func at(_ n: Int) -> Anchor { Anchor(rowID: long.lines[(n-1)/4].id, slot: (n-1)%4) }
    long.stage!.repeats = [
        Loop(common: Span(start: at(1), end: at(2))),
        Loop(common: Span(start: at(3), end: at(4)), endings: [
            Ending(range: Span(start: at(5), end: at(16)), passes: [1], closed: true),
            Ending(range: Span(start: at(17), end: at(18)), passes: [2], closed: false)])]
    let mark = Landmark(at: at(4), label: "Turn")
    long.stage!.landmarks = [mark]
    long.stage!.visits = Array(repeating: Visit(landmarkID: mark.id, instruction: "Soft"), count: 10)
    let split = try StageLayout(long)
    let pieces = split.systems.flatMap(\.fragments)
    precondition(pieces.count == 4 && pieces[0].number == "1." && pieces[3].number == "2.")
    precondition(pieces[1].number == nil && pieces[2].number == nil)
    precondition(pieces.map(\.close) == [false,false,true,false])
    precondition(split.pages.count > 1 && !split.pages.last!.isEmpty)
    for page in split.pages {
        let height = page.reduce(CGFloat.zero) { $0 + split.systems[$1].height }
        precondition(height + (page == split.pages.last ? split.formHeight : 0) <= StageLayout.available)
    }
    long.stage!.repeats[1].endings[0].range.end = at(120)
    long.stage!.repeats[1].endings[1].range = Span(start: at(121), end: at(122))
    let crossed = try StageLayout(long)
    precondition(crossed.warnings.contains { $0.contains("page turn") })
    long.stage!.pageStarts = [at(10)]
    do { _ = try StageLayout(long); fatalError("Unsafe page break") } catch {}
    long.stage!.pageStarts = [at(141)]
    let forced = try StageLayout(long)
    precondition(forced.pages.contains { forced.systems[$0.lowerBound].cells[0].index == 140 })
    long.lines[0].bars[0] = String(repeating: "Gmaj9/B ", count: 20)
    do { _ = try StageLayout(long); fatalError("Overfull bar") } catch {}
    var overflow = chart
    overflow.lines[0].cue = String(repeating: "Too long ", count: 20)
    do { _ = try StageLayout(overflow); fatalError("Overfull cue") } catch {}
    overflow = chart
    overflow.stage!.confirmedTrace = nil
    overflow.stage!.visits = Array(repeating: chart.stage!.visits[0], count: 35)
    do { _ = try StageLayout(overflow); fatalError("Orphaned form") } catch {}
    var packed = chart
    packed.lines[0].bars[0] = String(repeating: "Bbmaj7/D ", count: 7)
    let reflow = try StageLayout(packed)
    precondition(reflow.systems.count > 2)
    for plan in [layout, counted, reflow, split, crossed] {
        for system in plan.systems {
            let last = system.cells.last!
            precondition(abs(last.x + last.width - StageLayout.right) < 0.01)
            for cell in system.cells {
                for (k,chord) in cell.chords.enumerated() {
                    let next = k+1 < cell.starts.count ? cell.starts[k+1] : 1
                    precondition(cell.width * (next-cell.starts[k]) >= chord.size().width+9)
                }
                let labels = (cell.mark?.size().width ?? 0) + (cell.cue?.size().width ?? 0)
                precondition(labels + 24 < cell.width)
            }
        }
    }
    try chart.encoded(pretty: true).write(to: URL(fileURLWithPath: "outputs/Stage.json"))
    let view = PDFView(frame: StageLayout.paper)
    Preview(data: try chart.pdf()).install(in: view)
    view.autoScales = false
    view.scaleFactor = 1
    let doc = view.document!
    precondition(doc.pageCount == 1 && doc.string!.contains("Form") && doc.string!.contains("G/B"))
    precondition(abs(doc.page(at: 0)!.bounds(for: .mediaBox).height - StageLayout.paper.height) < 0.01)
    let printed = doc.string!
    precondition(printed.contains("Take second ending") && printed.contains("1.") && printed.contains("2."))
    try doc.dataRepresentation()!.write(to: URL(fileURLWithPath: "outputs/Stage.pdf"))
    let info = NSPrintInfo.shared.copy() as! NSPrintInfo
    info.paperSize = StageLayout.paper.size
    info.scalingFactor = 1
    print("A4 preview scale", view.scaleFactor, "print scale", info.scalingFactor, "imageable", info.imageablePageBounds)
    try high.pdf().write(to: URL(fileURLWithPath: "outputs/Count.pdf"))
    try crossed.pdf().write(to: URL(fileURLWithPath: "outputs/Long.pdf"))
}
