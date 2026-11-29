import Foundation

/// How often each articulation appears in a set of MIDI files.
public struct Survey: Encodable, Sendable {
    public struct Count: Encodable, Equatable, Sendable {
        public let name: String
        public var notes: Int
        public var files: [String]
    }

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

    public struct Failure: Encodable, Sendable {
        public let file: String
        public let error: String
    }

    public let libraries: [Library]
    public let failed: [Failure]

    /// Reads every MIDI file under the folders. A folder below one named `MIDI` is a library
    /// of its own; otherwise the given folder is.
    public init(folders: [URL]) throws {
        var groups: [String: [URL]] = [:]
        for folder in folders {
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue else {
                throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: folder.path])
            }
            let found = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
            while let file = found?.nextObject() as? URL {
                guard ["mid", "midi"].contains(file.pathExtension.lowercased()) else { continue }
                groups[Self.library(of: file, in: folder), default: []].append(file)
            }
        }

        var failed: [Failure] = []
        libraries = groups.keys.sorted().map { name in
            var tallies = [Tally](repeating: Tally(), count: 5)
            var files = 0
            var notes = 0
            for file in groups[name]!.sorted(by: { $0.path < $1.path }) {
                let path = file.path
                let report: ClipReport
                do {
                    report = try ClipReport(data: Data(contentsOf: file), file: path)
                } catch {
                    failed.append(Failure(file: path, error: "\(error)"))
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

    static func library(of file: URL, in folder: URL) -> String {
        let parts = file.pathComponents
        if let index = parts.lastIndex(of: "MIDI"), index + 2 < parts.count { return parts[index + 1] }
        return folder.lastPathComponent
    }

    private struct Tally {
        var entries: [String: Count] = [:]

        mutating func add(_ name: String, _ file: String, _ notes: Int = 1) {
            var entry = entries[name] ?? Count(name: name, notes: 0, files: [])
            entry.notes += notes
            // Files arrive one at a time, so only the last one can repeat.
            if entry.files.last != file { entry.files.append(file) }
            entries[name] = entry
        }

        /// Most frequent first.
        var counts: [Count] { entries.values.sorted { ($1.notes, $0.name) < ($0.notes, $1.name) } }
    }
}
