import Foundation

/// How often something appears in a set of MIDI files.
public struct SurveyCount: Encodable, Equatable, Sendable {
    public let name: String
    public var notes: Int
    public var files: [String]
}

public struct SurveyFailure: Encodable, Sendable {
    public let file: String
    public let error: String

    public init(file: String, error: String) {
        self.file = file
        self.error = error
    }
}

public struct SurveyTally: Sendable {
    private var entries: [String: SurveyCount] = [:]

    public init() {}

    /// Add the files one at a time.
    public mutating func add(_ name: String, _ file: String, _ notes: Int = 1) {
        var entry = entries[name] ?? SurveyCount(name: name, notes: 0, files: [])
        entry.notes += notes
        if entry.files.last != file { entry.files.append(file) }
        entries[name] = entry
    }

    /// Most frequent first.
    public var counts: [SurveyCount] { entries.values.sorted { ($1.notes, $0.name) < ($0.notes, $1.name) } }
}

public enum MIDILibraries {
    /// Every MIDI file under the folders, by library, in order of path. A folder below one
    /// named `MIDI`, in any case, is a library of its own; otherwise the given folder is.
    public static func files(in folders: [URL]) throws -> [(library: String, files: [URL])] {
        var groups: [String: [URL]] = [:]
        for folder in folders {
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue else {
                throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: folder.path])
            }
            let found = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
            while let file = found?.nextObject() as? URL {
                guard ["mid", "midi"].contains(file.pathExtension.lowercased()) else { continue }
                let parts = file.pathComponents
                let marker = parts.lastIndex { $0.uppercased() == "MIDI" }
                let library = marker.flatMap { $0 + 2 < parts.count ? parts[$0 + 1] : nil } ?? folder.lastPathComponent
                groups[library, default: []].append(file)
            }
        }
        return groups.keys.sorted().map { ($0, groups[$0]!.sorted { $0.path < $1.path }) }
    }
}
