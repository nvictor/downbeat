import ArgumentParser
import Foundation
import EZbassKit
import MIDIKit

struct EZbass: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "ezbass",
        abstract: "Read the articulations of EZbass MIDI files.",
        subcommands: [Inspect.self, Survey.self]
    )

    struct Inspect: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Report the notes of MIDI files bar by bar, with their articulations.",
            discussion: "Reads the files only. EZbass does not need to run."
        )

        @Argument(help: "MIDI files.")
        var inputs: [String]

        @Flag(help: "Print JSON.")
        var json = false

        func run() throws {
            let reports = try inputs.map { path in
                let url = URL(fileURLWithPath: path).standardizedFileURL
                return try ClipReport(data: Data(contentsOf: url), file: url.path)
            }
            if json {
                try printJSON(reports)
                return
            }
            for report in reports {
                print(report.file)
                for bar in report.bars {
                    print("  bar \(bar.bar)\(bar.notes.isEmpty ? "  empty" : "")")
                    for note in bar.notes { print("    \(line(note))") }
                }
                for (name, count) in report.unusedKeyswitches.sorted(by: { $0.key < $1.key }) {
                    print("  unused keyswitch  \(name)  \(count)")
                }
                for (kind, count) in report.unknownEvents.sorted(by: { $0.key < $1.key }) {
                    print("  unknown  \(kind)  \(count)")
                }
                if report.slideSteps > 0 { print("  slide steps  \(report.slideSteps)") }
                if report.unpairedNotes > 0 { print("  unpaired notes  \(report.unpairedNotes)") }
            }
        }

        private func line(_ note: ClipReport.Note) -> String {
            func number(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0...3))) }
            func range(_ span: ClipReport.Span) -> String {
                span.low == span.high ? "\(span.low)" : "\(span.low)-\(span.high)"
            }
            var words = note.techniques
            if let bend = note.bend {
                words.removeAll { $0 == "bend" }
                words.append("bend \(range(bend))")
            }
            if let vibrato = note.vibrato { words.append("vibrato \(range(vibrato))") }
            if let damping = note.damping { words.append("damping \(range(damping))") }
            if note.sustain { words.append("sustain") }
            if note.pitchWheel { words.append("pitch wheel") }
            return "\(number(note.position))  pitch \(note.pitch)  vel \(note.velocity)  len \(number(note.duration))"
                + (words.isEmpty ? "" : "  \(words.joined(separator: ", "))")
        }
    }

    struct Survey: ParsableCommand {
        static let configuration = CommandConfiguration(
            abstract: "Count the articulations of every MIDI file under the folders, per library.",
            discussion: "--json lists the files of every count."
        )

        @Argument(help: "Folders with MIDI files.")
        var folders: [String]

        @Option(help: "Rows to print per list.")
        var top = 20

        @Flag(help: "Print JSON.")
        var json = false

        func run() throws {
            let survey = try EZbassKit.Survey(
                folders: folders.map { URL(fileURLWithPath: $0).standardizedFileURL }
            )
            if json {
                try printJSON(survey)
                return
            }
            for library in survey.libraries {
                print("\(library.library)  \(library.files) files  \(library.notes) notes")
                section("articulations", library.articulations)
                section("combinations", library.combinations)
                section("transitions", library.transitions)
                section("unused keyswitches", library.unusedKeyswitches)
                section("unknown events", library.unknownEvents)
            }
            for failure in survey.failed { print("failed  \(failure.file)  \(failure.error)") }
        }

        private func section(_ title: String, _ counts: [EZbassKit.Survey.Count]) {
            guard !counts.isEmpty else { return }
            print("  \(title)")
            for count in counts.prefix(max(top, 0)) {
                print("    \(count.name)  \(count.notes)  in \(count.files.count) files")
            }
            if counts.count > max(top, 0) { print("    \(counts.count - max(top, 0)) more") }
        }
    }
}
