import AppKit

struct MusicInk {
    let g: CGContext

    static func text(_ s: String, size: CGFloat, bold: Bool = false, chord: Bool = false) -> NSAttributedString {
        let accidentalFont = NSFont(name: "AppleSymbols", size: 11) ?? .systemFont(ofSize: 11)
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
        return a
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
        if count > 1 {
            let number = Self.text(String(count), size: 12, bold: true)
            number.draw(at: CGPoint(x: center-number.size().width/2, y: y-17))
        }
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
}
