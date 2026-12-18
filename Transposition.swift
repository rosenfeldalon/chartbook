import Foundation

enum Spelling: String {
    case flats, sharps

    private var names: [String] {
        switch self {
        case .flats: return ["C","Db","D","Eb","E","F","Gb","G","Ab","A","Bb","B"]
        case .sharps: return ["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"]
        }
    }

    private func pitch(_ note: Substring, by shift: Int) -> String {
        let natural: [Character:Int] = ["C":0,"D":2,"E":4,"F":5,"G":7,"A":9,"B":11]
        let accidental = ["b":-1,"♭":-1,"#":1,"♯":1][String(note.dropFirst())] ?? 0
        return names[(natural[note.first!]! + accidental + shift % 12 + 24) % 12]
    }

    func transpose(_ token: Substring, by shift: Int) -> String? {
        // Require a complete chord. Never rewrite the start of a word or half a slash chord.
        let chord = #/([A-G][b♭#♯]?)((?:maj|min|dim|aug|sus|add|alt|omit|no|m|M|Δ|ø|°|\+|-|6\/9|[0-9]|[b♭#♯][0-9]|\([b♭#♯0-9,+-]+\))*)(?:\/([A-G][b♭#♯]?))?/#
        guard let match = token.wholeMatch(of: chord) else { return nil }
        let bass = match.3.map { "/" + pitch($0, by: shift) } ?? ""
        return pitch(match.1, by: shift) + match.2 + bass
    }
}

extension Chart {
    func firstChangedBar(comparedTo original: Chart) -> (before: String, after: String)? {
        for (source, shifted) in zip(original.lines, lines) {
            for (before, after) in zip(source.bars, shifted.bars) where before != after {
                return (before, after)
            }
        }
        return nil
    }

    func transposed(by shift: Int, spelling: Spelling) -> (chart: Chart, skipped: [String]) {
        var copy = self
        var skipped = Set<String>()
        for i in lines.indices {
            copy.lines[i].bars = lines[i].bars.map { bar in
                bar.replacing(#/\S+/#) { match in
                    let token = match.output
                    if let chord = spelling.transpose(token, by: shift) { return chord }
                    if Self.repeatTokens[String(token)] == nil && !["N.C.", "NC", "-", "—"].contains(token) {
                        skipped.insert(String(token))
                    }
                    return String(token)
                }
            }
        }
        return (copy, skipped.sorted())
    }
}
