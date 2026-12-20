import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct Line: Codable, Identifiable {
    var id = UUID()
    var section = "", cue = ""
    var bars = ["","","",""]
    var start = false, end = false
}
struct Chart: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var score = Score()
    var stage: Stage?
    var title: String { get { score.title } set { score.title = newValue } }
    var artist: String { get { score.artist } set { score.artist = newValue } }
    var meter: String { get { score.meter } set { score.meter = newValue } }
    var lines: [Line] { get { score.lines } set { score.lines = newValue } }
    init() {}
    init(configuration: ReadConfiguration) throws {
        try self.init(data:configuration.file.regularFileContents ?? Data())
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try encoded())
    }
    static let repeatTokens = ["%": 1, "%2": 2, "%4": 4]

    // A repeat occupies one uninterrupted group on the same staff.
    func repeatLength(row: Int, column: Int) -> Int? {
        let bars = lines[row].bars
        let token = bars[column].trimmingCharacters(in: .whitespacesAndNewlines)
        guard let count = Self.repeatTokens[token],
              row * 4 + column >= count, column + count <= bars.count,
              bars[(column+1)..<(column+count)].allSatisfy({ $0.allSatisfy(\.isWhitespace) })
        else { return nil }
        return count
    }

    func pdf() -> Data {
        let data = NSMutableData()
        var box = CGRect(x:0,y:0,width:595,height:842)
        let g = CGContext(consumer: CGDataConsumer(data:data)!, mediaBox:&box,nil)!
        let accidentalFont = NSFont(name: "AppleSymbols", size: 11) ?? .systemFont(ofSize: 11)
        func label(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ width:CGFloat,_ bold:Bool = false,_ align:CGFloat = 0, chord: Bool = false) -> CGFloat {
            let a = NSMutableAttributedString(string:s,attributes:[.font:NSFont(name:bold ? "TimesNewRomanPS-BoldMT":"TimesNewRomanPSMT",size:size)!, .foregroundColor:NSColor.black])
            if chord {
                // Style only note accidentals. Keep suffixes, cue text and stored values intact.
                for match in s.matches(of: #/(?:^|\/)[A-G]([b#♭♯])/#) {
                    let range = NSRange(match.1.startIndex..<match.1.endIndex, in: s)
                    let flat = match.1 == "b" || match.1 == "♭"
                    a.replaceCharacters(in: range, with: flat ? "♭" : "♯")
                    a.addAttributes([.font: accidentalFont, .baselineOffset: 3.1], range: range)
                }
            }
            let w = max(1,a.size().width)
            let scale = min(1,max(1,width)/w)
            g.saveGState()
            g.translateBy(x:x+(width-w*scale)*align,y:y)
            g.scaleBy(x:scale,y:1)
            a.draw(at:.zero)
            g.restoreGState()
            return w*scale
        }
        func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) {
            g.fill(CGRect(x:x,y:y,width:w,height:h))
        }
        func measureRepeat(_ count: Int, center: CGFloat, y: CGFloat) {
            let strokes = count
            for index in 0..<strokes {
                let x = center + CGFloat(index)*5 - CGFloat(strokes-1)*2.5
                g.beginPath()
                g.move(to: CGPoint(x:x-7,y:y+17.5))
                g.addLine(to: CGPoint(x:x-3.5,y:y+17.5))
                g.addLine(to: CGPoint(x:x+7,y:y+2.5))
                g.addLine(to: CGPoint(x:x+3.5,y:y+2.5))
                g.closePath()
                g.fillPath()
            }
            let spread = 6 + CGFloat(strokes-1)*2.5
            for sign: CGFloat in [-1,1] {
                g.fillEllipse(in: CGRect(x:center+sign*spread-1.65,y:y+10+sign*3-1.65,width:3.3,height:3.3))
            }
            if count > 1 { _ = label(String(count),center-10,y-17,12,20,true,0.5) }
        }
        func clef(_ y:CGFloat) {
            g.saveGState()
            g.translateBy(x:31,y:y)
            g.setLineCap(.round)
            g.move(to:CGPoint(x:4,y:23))
            func curve(_ a:CGFloat,_ b:CGFloat,_ c:CGFloat,_ d:CGFloat,_ e:CGFloat,_ f:CGFloat){
                g.addCurve(to:CGPoint(x:e,y:f),control1:CGPoint(x:a,y:b),control2:CGPoint(x:c,y:d))
            }
            curve(4,29,11,29,10,22)
            curve(9,15,4,1,8,-7)
            curve(15,0,0,5,1,13)
            curve(1,23,15,22,13,14)
            curve(12,8,3,11,6,16)
            g.setLineWidth(1.25)
            g.strokePath()
            g.fillEllipse(in:CGRect(x:2.5,y:22,width:3.5,height:3.5))
            g.restoreGState()
        }
        for p in 0...((lines.count-1)/9) {
            g.beginPDFPage(nil)
            g.setFillColor(CGColor(gray:1,alpha:1))
            g.fill(box)
            g.translateBy(x:0,y:842)
            g.scaleBy(x:1,y:-1)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext:g,flipped:true)
            g.setFillColor(CGColor(gray:0,alpha:1))
            let inset: CGFloat = p == 0 ? 0 : 38
            _ = label(title,28+inset,22,24,539-2*inset,false,0.5)
            _ = label(artist,28,62,12,539,false,1)
            if p>0 { _ = label(String(p+1),28,32,12,30) }
            for i in p*9..<min(lines.count,p*9+9) {
                let l = lines[i], y = CGFloat(132+i%9*79)
                for j in 0...4 { rect(28,y+CGFloat(j*5),539,0.45) }
                clef(y)
                let startsPage = i == p*9
                if startsPage {
                    for (j,n) in meter.split(separator:"/").prefix(2).enumerated() {
                        _ = label(String(n),48,y-2+CGFloat(j*10),12,10,true,0.5)
                    }
                }
                if i > 0 { _ = label(String(i*4+1),14,y-15,9,17,false,1) }
                let left:CGFloat = startsPage ? 64:54
                // Share one header line so the box stays close to its own chords.
                var cueX = left
                if !l.section.isEmpty {
                    let w = label(l.section,left,y-41,14,l.cue.isEmpty ? 480 : 240,true)
                    g.setLineWidth(0.9)
                    g.stroke(CGRect(x:left-3,y:y-41,width:w+6,height:17))
                    cueX += w+12
                }
                _ = label(l.cue,cueX,y-38,10,567-cueX)
                let step = (567-left)/4
                func repeatSign(_ x:CGFloat,_ dir:CGFloat) {
                    // Measure inward from the edge. Dot centers lie halfway between staff lines.
                    rect(x+dir*1.2-1.2,y,2.4,20.4)
                    rect(x+dir*5.1-0.45,y,0.9,20.4)
                    for dy in [7.5,12.5] {
                        g.fillEllipse(in:CGRect(x:x+dir*9-1.35,y:y+dy-1.35,width:2.7,height:2.7))
                    }
                }
                if l.start { repeatSign(left,1) }
                if l.end { repeatSign(567,-1) }
                var repeatEnd = 0
                for j in 0..<4 {
                    let x = left+CGFloat(j)*step
                    if let count = repeatLength(row:i, column:j) {
                        repeatEnd = j + count
                        measureRepeat(count, center:x+CGFloat(count)*step/2, y:y)
                    }
                    if j+1 >= repeatEnd && (j < 3 || !l.end) { rect(x+step-0.6,y,0.7,20.4) }
                    if j < repeatEnd { continue }
                    rect(x+step/2-4,y+5,8,3)
                    let parts = l.bars[j].split(whereSeparator:{$0.isWhitespace})
                    for (k,chord) in parts.enumerated() {
                        let space = step/CGFloat(parts.count)
                        _ = label(String(chord),x+3+CGFloat(k)*space,y-22,13,space-5,chord:true)
                    }
                }
            }
            NSGraphicsContext.restoreGraphicsState()
            g.endPDFPage()
        }
        g.closePDF()
        return data as Data
    }
}

#if !CLI
struct Preview: NSViewRepresentable {
    let data:Data
    func makeNSView(context:Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        return view
    }
    func updateNSView(_ view:PDFView,context:Context) {
        let page = view.currentPage?.pageRef?.pageNumber ?? 1
        view.document = PDFDocument(data:data)
        if page>1, let target = view.document?.page(at:min(page,view.document!.pageCount)-1) { view.go(to:target) }
    }
}
struct Editor: View {
    @Binding var chart:Chart
    private struct BarFocus: Hashable {
        let row: UUID
        let column: Int
    }
    @FocusState private var focusedBar: BarFocus?

    private func crossRow(_ key: KeyPress, proxy: ScrollViewProxy) -> KeyPress.Result {
        guard key.modifiers == [] || key.modifiers == .shift,
              let bar = focusedBar,
              let row = chart.lines.firstIndex(where: { $0.id == bar.row }) else { return .ignored }
        let backward = key.modifiers == .shift || key.key == KeyEquivalent("\u{19}")
        let next = row + (backward ? -1 : 1)
        guard bar.column == (backward ? 0 : 3), chart.lines.indices.contains(next) else { return .ignored }
        let id = chart.lines[next].id
        proxy.scrollTo(id)
        focusedBar = BarFocus(row: id, column: backward ? 3 : 0)
        return .handled
    }

    @Environment(\.newDocument) private var newDocument
    @State private var showingTranspose = false
    @State private var shift = 2
    @State private var spelling = Spelling.flats

    private var transposePanel: some View {
        let result = chart.transposed(by: shift, spelling: spelling)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Transpose a copy").font(.title2.bold())
            Picker("Semitones", selection: $shift) {
                ForEach(-11...11, id: \.self) { n in
                    Text(n > 0 ? "+\(n)" : "\(n)").tag(n)
                }
            }
            Picker("Prefer", selection: $spelling) {
                Text("Flats ♭").tag(Spelling.flats)
                Text("Sharps ♯").tag(Spelling.sharps)
            }.pickerStyle(.segmented)
            if let change = result.chart.firstChangedBar(comparedTo: chart) {
                Text("\(change.before)  →  \(change.after)").font(.headline).lineLimit(2)
            } else {
                Text("No chord changes").foregroundStyle(.secondary)
            }
            if !result.skipped.isEmpty {
                Text("Check unchanged symbols: \(result.skipped.joined(separator: ", "))")
                    .foregroundStyle(.orange).lineLimit(4)
            }
            Text("Opens an untitled chart. The original stays unchanged.")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { showingTranspose = false }.keyboardShortcut(.cancelAction)
                Button("Create Copy") {
                    showingTranspose = false
                    newDocument(result.chart)
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(22).frame(width: 390)
    }
    func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = (chart.title.isEmpty ? "Chart":chart.title)+".pdf"
        if panel.runModal() == .OK, let url = panel.url {
            do { try chart.pdf().write(to:url,options:.atomic) }
            catch { NSAlert(error:error).runModal() }
        }
    }
    func printChart() {
        let doc = PDFDocument(data:chart.pdf())!
        doc.printOperation(for:NSPrintInfo.shared,scalingMode:.pageScaleToFit,autoRotate:true)?.run()
    }
    var body:some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:12) {
                TextField("Song title",text:$chart.title).font(.title2.bold())
                HStack {
                    TextField("Artist",text:$chart.artist)
                    Picker("Meter",selection:$chart.meter) {
                        ForEach(["4/4","3/4","6/8","2/4","5/4","7/8","12/8"],id:\.self) { Text($0) }
                    }.fixedSize()
                }
                Text("One box per bar. Space separates chords. Use % to repeat a bar.").font(.callout).foregroundStyle(.secondary)
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing:12) {
                            ForEach($chart.lines) { $line in
                                let index = chart.lines.firstIndex(where:{$0.id == line.id}) ?? 0
                                VStack(spacing:9) {
                                    HStack {
                                        Text("Bars \(index*4+1)–\(index*4+4)").bold().foregroundStyle(.teal)
                                        Spacer()
                                        Toggle("|:",isOn:$line.start).help("Start repeat")
                                        Toggle(":|",isOn:$line.end).help("End repeat")
                                        Menu {
                                            Button("Insert below"){ chart.lines.insert(Line(),at:index+1) }
                                            Button("Duplicate"){ var copy = line; copy.id = UUID(); chart.lines.insert(copy,at:index+1) }
                                            Button("Move up"){chart.lines.swapAt(index,index-1)}.disabled(index==0)
                                            Button("Move down"){chart.lines.swapAt(index,index+1)}.disabled(index+1==chart.lines.count)
                                            Divider()
                                            Button("Delete line",role:.destructive){chart.lines.remove(at:index)}.disabled(chart.lines.count==1)
                                        } label:{Image(systemName:"ellipsis.circle")}.fixedSize()
                                    }
                                    HStack {
                                        TextField("Section",text:$line.section).frame(width:110)
                                        TextField("Cue or lyrics",text:$line.cue)
                                    }
                                    HStack {
                                        ForEach(0..<4,id:\.self) { j in
                                            TextField("—",text:$line.bars[j]).font(.body.bold())
                                                .focused($focusedBar, equals: BarFocus(row: line.id, column: j))
                                                .onKeyPress(keys: [.tab, KeyEquivalent("\u{19}")], phases: .down) { crossRow($0, proxy: proxy) }
                                                .help("% repeats the previous bar. For %2 or %4, leave the remaining boxes in the group empty.")
                                        }
                                    }
                                }.padding(12).background(.quaternary.opacity(0.45),in:RoundedRectangle(cornerRadius:12)).id(line.id)
                            }
                        }
                    }
                    Button("Add four bars",systemImage:"plus") {
                        let next = Line()
                        chart.lines.append(next)
                        DispatchQueue.main.async {proxy.scrollTo(next.id,anchor:.bottom)}
                    }.keyboardShortcut(.return,modifiers:.command)
                }
            }.textFieldStyle(.roundedBorder).padding().frame(width:420)
            Divider()
            Preview(data:chart.pdf()).frame(minWidth:470,minHeight:610)
        }.sheet(isPresented: $showingTranspose) { transposePanel }
        .toolbar {
            Button("Transpose", systemImage: "music.note.list") { showingTranspose = true }
                .help("Transpose a copy")
            Button("Export PDF",systemImage:"arrow.down.doc",action:export).keyboardShortcut("e",modifiers:[.command,.shift])
            Button("Print",systemImage:"printer",action:printChart).keyboardShortcut("p")
        }
    }
}
@main struct Chartbook: App {
    init() {
        if CommandLine.arguments.contains("--test") {
            try! stageTests()
            let sample = URL(fileURLWithPath:"examples/study-1.json")
            var c = try! Chart(data: Data(contentsOf: sample))
            precondition(c.lines.count == 9 && c.lines[2].section == "A" && c.lines[6].section == "Chorus")
            try! c.pdf().write(to:URL(fileURLWithPath:"outputs/Sample.pdf"))
            let original = c.lines[0].bars
            let shifted = c.transposed(by: 2, spelling: .flats)
            precondition(c.lines[0].bars == original && shifted.skipped.isEmpty)
            precondition(shifted.chart.lines[0].bars == ["Cmaj7", "Am7", "F G", "C/E"])
            var probe = c
            probe.lines[2].bars = ["Bbmaj7/D  Eb F/A", "C♯m7/G♯", "Break N.C.", "Db6/9"]
            let check = probe.transposed(by: 2, spelling: .sharps)
            precondition(check.chart.lines[2].bars == ["Cmaj7/E  F G/B", "D#m7/A#", "Break N.C.", "D#6/9"])
            precondition(check.skipped == ["Break"])
            precondition(check.chart.lines[2].start && check.chart.lines[2].cue == "Drums in")
            precondition(Spelling.flats.transpose("C7(b9)/E", by: -2) == "Bb7(b9)/D")
            probe.lines[0].bars = ["", "%", "N.C.", "Bbmaj7/D"]
            let preview = probe.transposed(by: 2, spelling: .flats).chart.firstChangedBar(comparedTo: probe)
            precondition(preview?.before == "Bbmaj7/D" && preview?.after == "Cmaj7/E")
            precondition(probe.firstChangedBar(comparedTo: probe) == nil)
            var repeats = c
            repeats.lines[0].bars[0] = "%"
            precondition(repeats.repeatLength(row:0, column:0) == nil)
            repeats.lines[1].bars = ["%", "F", "%2", ""]
            precondition(repeats.repeatLength(row:1, column:0) == 1)
            precondition(repeats.repeatLength(row:1, column:2) == 2)
            repeats.lines[1].bars[3] = "G"
            precondition(repeats.repeatLength(row:1, column:2) == nil)
            repeats.lines[1].bars = ["%4", "", "", ""]
            precondition(repeats.repeatLength(row:1, column:0) == 4)
            precondition(PDFDocument(data: repeats.pdf())?.string?.contains("%4") == false)
            repeats.lines[2].bars = ["Bbmaj7/D", "%", "%2", ""]
            let moved = repeats.transposed(by: 2, spelling: .sharps)
            precondition(moved.skipped.isEmpty)
            precondition(moved.chart.lines[1].bars == ["%4", "", "", ""])
            precondition(moved.chart.lines[2].bars == ["Cmaj7/E", "%", "%2", ""])
            precondition(moved.chart.repeatLength(row:2, column:2) == 2)
            c.lines.append(Line(section:"Bridge", cue:"Drums in"))
            c.meter = "6/8"
            c.title = String(repeating: "Long title ", count: 7) + "Finale"
            let copy = try! Chart(data: c.encoded())
            let doc = PDFDocument(data:copy.pdf())!
            precondition(doc.pageCount == 2 && doc.string!.contains("Finale"))
            let page = doc.page(at:1)!
            let words = page.string!.split(whereSeparator: { $0.isWhitespace })
            for expected: Substring in ["Bridge", "37", "6", "8", "2"] {
                precondition(words.contains(expected), "Missing page 2 content: \(expected)")
            }
            exit(0)
        }
    }
    var body:some Scene {
        DocumentGroup(newDocument:Chart()) { file in Editor(chart:file.$document) }.defaultSize(width:1030,height:800)
    }
}
#endif
