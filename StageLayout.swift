import AppKit

struct StageLayout {
    static let paper = CGRect(x: 0, y: 0, width: 210*72.0/25.4, height: 297*72.0/25.4)
    static let left: CGFloat = 72
    static let right = paper.width - 30
    static let width = right - left
    static let top: CGFloat = 80
    static let available = paper.height - top - 32
    let map: StageMap
    let title, artist: NSAttributedString
    let meter: [NSAttributedString]
    let formHeight: CGFloat
    var systems: [System] = []
    var pages: [Range<Int>] = []
    var warnings: [String] = []

    struct Cell {
        let index, end: Int
        let chords: [NSAttributedString]
        let starts: [CGFloat]
        let mark, cue, count: NSAttributedString?
        var x: CGFloat = 0
        var width: CGFloat
    }
    struct Fragment {
        let x, right: CGFloat
        let number: String?
        let close: Bool
    }
    struct System {
        var cells: [Cell]
        let fragments: [Fragment]
        let hasMarks, hasBrackets: Bool
        var height: CGFloat { 57 + (hasMarks ? 24 : 0) + (hasBrackets ? 22 : 0) }
    }

    private static func measured(_ text: String, _ size: CGFloat, _ height: CGFloat,
                                 bold: Bool = false, chord: Bool = false) throws -> NSAttributedString {
        let shaped = MusicInk.text(text, size: size, bold: bold, chord: chord)
        guard !text.contains(where: \.isNewline), shaped.size().height <= height else {
            throw StageError("Text exceeds its line height. Use a shorter single line.")
        }
        return shaped
    }

    init(_ chart: Chart) throws {
        map = try StageMap(chart)
        title = try Self.measured(chart.title, 23, 34)
        artist = try Self.measured(chart.artist, 12, 18)
        meter = try chart.meter.components(separatedBy: "/").map { try Self.measured($0, 12, 15, bold: true) }
        guard title.size().width <= 425, artist.size().width <= Self.width,
              meter.count == 2, meter.allSatisfy({ !$0.string.isEmpty && $0.size().width <= 18 }) else {
            throw StageError("Shorten the page heading or check the meter.")
        }
        formHeight = map.form.isEmpty ? 0 : 32 + 23 * CGFloat(map.form.count)
        for visit in map.form {
            let label = try Self.measured(visit.label, 13, 18, bold: true)
            let direction = try Self.measured(visit.instruction, 12, 18)
            guard label.size().width + direction.size().width + 60 <= Self.width else {
                throw StageError("Shorten the form instruction for \(visit.label).")
            }
        }
        var cells: [Cell] = []
        var used: CGFloat = 0
        var i = 0
        while i < map.bars.count {
            let cell = try measure(i)
            if !cells.isEmpty && (used + cell.width > Self.width || map.bars[i].at.slot == 0 || map.pageStarts.contains(i)) {
                systems.append(system(cells, used))
                cells = []
                used = 0
            }
            cells.append(cell)
            used += cell.width
            i = cell.end+1
        }
        systems.append(system(cells, used))
        if chart.stage?.confirmedTrace == nil {
            warnings.append("Check the written order and any cue text before playing. Traversal is unconfirmed.")
        }
        try paginate()
    }

    private func measure(_ i: Int) throws -> Cell {
        let bar = map.bars[i]
        let end = i + max(1,bar.copy) - 1
        let mark = try map.labels[i].map { try Self.measured($0, 13, 18, bold: true) }
        let cue = bar.cue.isEmpty ? nil : try Self.measured(bar.cue, 12, 18)
        let plays = map.returns[end] ?? 0
        let count = plays > 2 ? try Self.measured("×\(plays)", 12, 17, bold: true) : nil
        let chords = bar.copy > 0 ? [] : try bar.text.split(whereSeparator: \.isWhitespace).map {
            try Self.measured(String($0), 14, 21, chord: true)
        }
        let weights = bar.weights.isEmpty ? Array(repeating: 1, count: chords.count) : bar.weights
        let total = CGFloat(weights.reduce(0,+))
        var offset: CGFloat = 0
        var starts: [CGFloat] = []
        var width = max(80, CGFloat(bar.copy)*78)
        for (chord,weight) in zip(chords, weights) {
            starts.append(offset/total)
            width = max(width, (ceil(chord.size().width)+10)*total/CGFloat(weight))
            offset += CGFloat(weight)
        }
        width = max(width, (mark?.size().width ?? 0) + (cue?.size().width ?? 0) + 28)
        width = max(width, (count?.size().width ?? 0) + 64)
        guard width <= Self.width else {
            throw StageError("Bar \(i+1) cannot fit at full size. Shorten the cue or revise the subdivision.")
        }
        return Cell(index: i, end: end, chords: chords, starts: starts, mark: mark, cue: cue, count: count, width: width)
    }

    private func system(_ input: [Cell], _ used: CGFloat) -> System {
        var cells = input
        let bars = cells.last!.end - cells[0].index + 1
        var x = Self.left
        for i in cells.indices {
            cells[i].x = x
            cells[i].width += (Self.width-used)*CGFloat(cells[i].end-cells[i].index+1)/CGFloat(bars)
            x += cells[i].width
        }
        let fragments: [Fragment] = map.brackets.compactMap { bracket in
            let span = bracket.range
            guard span.overlaps(cells[0].index...cells.last!.end) else { return nil }
            let first = cells.first { $0.index == span.lowerBound }
            let last = cells.first { $0.end == span.upperBound }
            let passes = bracket.passes
            let number = passes.count == 1 ? "\(passes[0])." : "\(passes[0])–\(passes.last!)."
            return Fragment(x: first?.x ?? Self.left, right: last.map { $0.x+$0.width } ?? Self.right,
                            number: first == nil ? nil : number, close: last != nil && bracket.closed)
        }
        return System(cells: cells, fragments: fragments,
                      hasMarks: cells.contains { $0.mark != nil || $0.cue != nil },
                      hasBrackets: !fragments.isEmpty || cells.contains { $0.count != nil })
    }

    // Plan from the bottom so the last page always has music above the complete list.
    private mutating func paginate() throws {
        let n = systems.count
        var costs = Array(repeating: Int.max, count: n+1)
        var next = Array(repeating: n, count: n)
        costs[n] = 0
        for i in (0..<n).reversed() {
            var height: CGFloat = 0
            for j in i..<n {
                let bar = systems[j].cells[0].index
                if j > i && map.pageStarts.contains(bar) { break }
                height += systems[j].height
                if height + (j == n-1 ? formHeight : 0) > Self.available { break }
                guard costs[j+1] != Int.max else { continue }
                let cost = costs[j+1] + 1 + (map.unsafeTurns.contains(systems[i].cells[0].index) ? n+1 : 0)
                if cost <= costs[i] { costs[i] = cost; next[i] = j+1 }
            }
        }
        guard costs[0] != Int.max else { throw StageError("Form list cannot fit with the last system on A4.") }
        var i = 0
        while i < n {
            let bar = systems[i].cells[0].index
            if map.unsafeTurns.contains(bar) { warnings.append("Review page turn across a jump or repeat at bar \(bar+1).") }
            pages.append(i..<next[i])
            i = next[i]
        }
    }
}

extension StageLayout {
    func pdf() -> Data {
        let data = NSMutableData()
        var paper = Self.paper
        let g = CGContext(consumer: CGDataConsumer(data: data)!, mediaBox: &paper, nil)!
        let ink = MusicInk(g: g)
        for (page,range) in pages.enumerated() {
            g.beginPDFPage(nil)
            g.setFillColor(gray: 1, alpha: 1)
            g.fill(paper)
            g.translateBy(x: 0, y: paper.height)
            g.scaleBy(x: 1, y: -1)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: true)
            g.setFillColor(gray: 0, alpha: 1)
            title.draw(at: CGPoint(x: paper.midX-title.size().width/2, y: 26))
            artist.draw(at: CGPoint(x: Self.right-artist.size().width, y: 58))
            let folio = MusicInk.text("\(page+1) / \(pages.count)", size: 11)
            folio.draw(at: CGPoint(x: 30, y: 34))
            var top = Self.top
            for i in range {
                draw(systems[i], ink: ink, top: top, showMeter: i == range.lowerBound)
                top += systems[i].height
            }
            if page == pages.count-1 && !map.form.isEmpty {
                MusicInk.text("Form", size: 14, bold: true).draw(at: CGPoint(x: Self.left, y: top+4))
                for (i,visit) in map.form.enumerated() {
                    let y = top+30+CGFloat(i)*23
                    MusicInk.text("\(i+1).", size: 12).draw(at: CGPoint(x: Self.left, y: y))
                    let mark = MusicInk.text(visit.label, size: 13, bold: true)
                    box(mark, g, Self.left+32, y)
                    MusicInk.text(visit.instruction, size: 12).draw(at: CGPoint(x: Self.left+mark.size().width+46, y: y))
                }
            }
            NSGraphicsContext.restoreGraphicsState()
            g.endPDFPage()
        }
        g.closePDF()
        return data as Data
    }

    private func box(_ text: NSAttributedString, _ g: CGContext, _ x: CGFloat, _ y: CGFloat) {
        g.stroke(CGRect(x: x-4, y: y-1, width: text.size().width+8, height: 19), width: 0.9)
        text.draw(at: CGPoint(x: x, y: y))
    }

    private func draw(_ system: System, ink: MusicInk, top: CGFloat, showMeter: Bool) {
        let g = ink.g
        let y = top+system.height-31
        let bracketY = y-45
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            g.fill(CGRect(x: x, y: y, width: w, height: h))
        }
        for j in 0...4 { rect(30, y+CGFloat(j*5), Self.right-30, 0.5) }
        ink.clef(y)
        if showMeter {
            g.saveGState()
            g.setFillColor(gray: 1, alpha: 1)
            rect(48, y-1, 20, 23)
            g.restoreGState()
            for (j,n) in meter.enumerated() {
                n.draw(at: CGPoint(x: 58-n.size().width/2, y: y-2+CGFloat(j)*10))
            }
        }
        let number = MusicInk.text(String(system.cells[0].index+1), size: 10)
        number.draw(at: CGPoint(x: 30, y: y-20))
        for f in system.fragments {
            rect(f.x+1, bracketY, f.right-f.x-2, 1)
            if let n = f.number {
                rect(f.x+1, bracketY, 1, 12)
                MusicInk.text(n, size: 12, bold: true).draw(at: CGPoint(x: f.x+6, y: bracketY+2))
            }
            if f.close { rect(f.right-2, bracketY, 1, 12) }
        }

        func boundary(_ x: CGFloat, back: Bool, forward: Bool) {
            if !back && !forward { rect(x-0.4, y, 0.8, 20.5); return }
            let center = x + (back == forward ? 0 : (back ? -1.3 : 1.3))
            rect(center-1.3, y, 2.6, 20.5)
            for dir: CGFloat in [-1,1] where dir < 0 ? back : forward {
                rect(center+dir*4-0.5, y, 1, 20.5)
                for dy: CGFloat in [7.5,12.5] {
                    g.fillEllipse(in: CGRect(x: center+dir*8-1.4, y: y+dy-1.4, width: 2.8, height: 2.8))
                }
            }
        }
        let cells = system.cells
        for (j,cell) in cells.enumerated() {
            let x = cell.x
            let bar = map.bars[cell.index]
            boundary(x, back: j > 0 && map.returns[cell.index-1] != nil, forward: map.starts.contains(cell.index))
            if let mark = cell.mark { box(mark, g, x+6, top+2) }
            let cueX = x + (cell.mark.map { $0.size().width+20 } ?? 4)
            cell.cue?.draw(at: CGPoint(x: cueX, y: top+3))
            if let count = cell.count {
                count.draw(at: CGPoint(x: x+cell.width-count.size().width-6, y: bracketY+2))
            }
            if bar.copy > 0 {
                ink.measureRepeat(bar.copy, center: x+cell.width/2, y: y)
            } else {
                rect(x+cell.width/2-4, y+5, 8, 3)
                for (chord,start) in zip(cell.chords, cell.starts) {
                    chord.draw(at: CGPoint(x: x+4+cell.width*start, y: y-23))
                }
            }
        }
        boundary(Self.right, back: map.returns[cells.last!.end] != nil, forward: false)
    }
}
