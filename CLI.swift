import AppKit

@main
struct ChartCommand {
    static let usage = """
    chartbook new OUTPUT.json TITLE ARTIST 'C|Am|F|G' [MORE_ROWS...]
    chartbook stage-copy INPUT.json OUTPUT.json
    chartbook transpose INPUT.json OUTPUT.json SEMITONES flats|sharps
    chartbook pdf INPUT.json OUTPUT.pdf
    Each quoted row has four bars separated by |. Existing files are preserved.
    """
    struct Problem: LocalizedError {
        let errorDescription: String?
        init(_ message: String) { errorDescription = message }
    }

    static func run(_ args: [String]) throws {
        if args == ["--help"] || args == ["-h"] {
            print(usage)
            return
        }
        let output: URL
        let data: Data
        switch args.first {
        case "new" where args.count >= 5:
            output = URL(fileURLWithPath: args[1])
            guard output.pathExtension.lowercased() == "json" else { throw Problem(usage) }
            var chart = Chart()
            chart.title = args[2]
            chart.artist = args[3]
            chart.lines = try args.dropFirst(4).enumerated().map { index, row in
                let bars = row.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
                guard bars.count == 4 else { throw Problem("Row \(index+1) needs four bars.") }
                return Line(bars: bars)
            }
            data = try chart.encoded(pretty: true)
        case "stage-copy" where args.count == 3:
            output = URL(fileURLWithPath: args[2])
            guard output.pathExtension.lowercased() == "json" else { throw Problem(usage) }
            let chart = try Chart(data: Data(contentsOf: URL(fileURLWithPath: args[1])))
            data = try chart.stageCopy().encoded(pretty: true)
        case "transpose" where args.count == 5:
            output = URL(fileURLWithPath: args[2])
            guard output.pathExtension.lowercased() == "json",
                  let shift = Int(args[3]), (-11...11).contains(shift),
                  let spelling = Spelling(rawValue: args[4]) else { throw Problem(usage) }
            let chart = try Chart(data: Data(contentsOf: URL(fileURLWithPath: args[1])))
            let result = chart.transposed(by: shift, spelling: spelling)
            if !result.skipped.isEmpty {
                let message = "Check unchanged symbols: \(result.skipped.joined(separator: ", "))\n"
                FileHandle.standardError.write(Data(message.utf8))
            }
            data = try result.chart.encoded()
        case "pdf" where args.count == 3:
            output = URL(fileURLWithPath: args[2])
            guard output.pathExtension.lowercased() == "pdf" else { throw Problem(usage) }
            let chart = try Chart(data: Data(contentsOf: URL(fileURLWithPath: args[1])))
            _ = NSApplication.shared
            let result = try chart.render()
            for warning in result.warnings { FileHandle.standardError.write(Data((warning+"\n").utf8)) }
            data = result.data
        default:
            throw Problem(usage)
        }
        try data.write(to: output, options: .withoutOverwriting)
    }

    static func main() {
        do { try run(Array(CommandLine.arguments.dropFirst())) }
        catch {
            FileHandle.standardError.write(Data("chartbook: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
