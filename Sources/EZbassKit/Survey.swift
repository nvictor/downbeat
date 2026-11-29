import Foundation
import MIDIKit

/// How often each articulation appears in a set of MIDI files.
public struct Survey: Encodable, Sendable {
    public typealias Count = SurveyCount

    public struct Library: Encodable, Sendable {
        public let library: String
        public let files: Int
        public let notes: Int
        /// Each articulation, and `plain` for notes with none.
        public let articulations: [Count]
        /// Two or more articulations on one note.
        public let combinations: [Count]
        /// The articulations of two notes in a row, unless both are plain.
        public let transitions: [Count]
        public let unusedKeyswitches: [Count]
        public let unknownEvents: [Count]
    }

    public let libraries: [Library]
    public let failed: [SurveyFailure]

    /// Reads every MIDI file under the folders, grouped by `MIDILibraries`.
    public init(folders: [URL]) throws {
        let groups = try MIDILibraries.files(in: folders)

        var failed: [SurveyFailure] = []
        libraries = groups.map { name, paths in
            var tallies = [SurveyTally](repeating: SurveyTally(), count: 5)
            var files = 0
            var notes = 0
            for file in paths {
                let path = file.path
                let report: ClipReport
                do {
                    report = try ClipReport(data: Data(contentsOf: file), file: path)
                } catch {
                    failed.append(SurveyFailure(file: path, error: "\(error)"))
                    continue
                }
                files += 1
                var previous: String?
                for note in report.notes {
                    notes += 1
                    let names = note.articulations
                    for articulation in names.isEmpty ? ["plain"] : names { tallies[0].add(articulation, path) }
                    let label = names.isEmpty ? "plain" : names.joined(separator: " + ")
                    if names.count > 1 { tallies[1].add(label, path) }
                    if let previous, previous != "plain" || label != "plain" {
                        tallies[2].add("\(previous) > \(label)", path)
                    }
                    previous = label
                }
                for (key, count) in report.unusedKeyswitches { tallies[3].add(key, path, count) }
                for (kind, count) in report.unknownEvents { tallies[4].add(kind, path, count) }
            }
            return Library(
                library: name, files: files, notes: notes, articulations: tallies[0].counts,
                combinations: tallies[1].counts, transitions: tallies[2].counts,
                unusedKeyswitches: tallies[3].counts, unknownEvents: tallies[4].counts
            )
        }
        self.failed = failed
    }
}
