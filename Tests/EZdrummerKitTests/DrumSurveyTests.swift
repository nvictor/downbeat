import Foundation
import MIDIKit
import Testing
@testable import EZdrummerKit

/// A one track file at 960 ticks per quarter, from delta times and event bytes.
private func raw(_ events: [[UInt8]]) -> Data {
    let track: [UInt8] = Array(events.joined()) + [0, 0xFF, 0x2F, 0]
    var file: [UInt8] = Array("MThd".utf8) + [0, 0, 0, 6, 0, 0, 0, 1, 0x03, 0xC0]
    file += Array("MTrk".utf8) + [0, 0, 0, UInt8(track.count)]
    return Data(file + track)
}

@Test func namesEveryPitchOnce() {
    let map = DrumMap.ezdrummer
    #expect(map.name(of: 40) == "snare-rimshot")
    #expect(map.name(of: 126) == "snare-rimshot")
    #expect(map.name(of: 49) == "crash-1")
    #expect(map.name(of: 5) == nil)
}

@Test func countsArticulationsFlamsAndChokes() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let folder = root.appendingPathComponent("Midi/A/groove")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try raw([
        [0, 0x90, 38, 50], [20, 0x80, 38, 0],
        [30, 0x90, 38, 100], [20, 0x80, 38, 0],
        [0, 0x90, 86, 100], [20, 0xA0, 86, 127], [0, 0xA0, 84, 127], [0, 0xA0, 83, 127],
        [10, 0xA0, 86, 0], [0, 0x80, 86, 0],
        [0, 0xD0, 127], [10, 0xD0, 0],
        [0, 0x90, 5, 100], [10, 0x80, 5, 0],
        [0, 0xB0, 4, 10],
    ]).write(to: folder.appendingPathComponent("one.mid"))
    let library = try #require(DrumSurvey(folders: [root.appendingPathComponent("Midi")]).libraries.first)
    #expect(library.library == "A")
    #expect(library.notes == 4)
    #expect(library.articulations.map(\.name) == ["snare-center", "crash-2", "pitch 5"])
    #expect(library.flams.map(\.name) == ["snare-center"])
    #expect(library.chokes.map(\.name) == ["choke all", "crash-2"])
    #expect(library.chokes.map(\.notes) == [1, 1])
    #expect(library.unknownEvents.map(\.name) == ["CC 4"])
}
