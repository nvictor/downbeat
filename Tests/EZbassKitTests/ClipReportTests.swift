import Foundation
import MIDIKit
import Testing
@testable import EZbassKit

private func clip(_ notes: [SMFNote]) -> Data {
    SMF.clip(name: "test", tempo: 120, meter: .common, length: 7680, notes: notes)
}

private func note(_ tick: Int, _ pitch: Int, velocity: Int = 100, length: Int = 960) -> SMFNote {
    SMFNote(tick: tick, length: length, pitch: pitch, velocity: velocity)
}

/// A one track file at 960 ticks per quarter, from delta times and event bytes.
private func raw(_ events: [[UInt8]]) -> Data {
    let track: [UInt8] = Array(events.joined()) + [0, 0xFF, 0x2F, 0]
    var file: [UInt8] = Array("MThd".utf8) + [0, 0, 0, 6, 0, 0, 0, 1, 0x03, 0xC0]
    file += Array("MTrk".utf8) + [0, 0, 0, UInt8(track.count)]
    return Data(file + track)
}

@Test func appliesKeyswitchesToTheirNotes() throws {
    let report = try ClipReport(data: clip([
        note(0, 28, length: 10), note(0, 45),
        note(960, 45),
        // Slightly late, as a played keyswitch is.
        note(1940, 23, length: 10), note(1920, 45, velocity: 124),
        note(3840, 23, length: 10), note(3840, 28, length: 10), note(3840, 45, velocity: 90),
    ]), file: "test.mid")
    #expect(report.notes.map(\.keyswitches) == [["ghost note"], [], ["pop"], ["slap", "ghost note"]])
    #expect(report.bars.map(\.notes.count) == [3, 1])
    #expect(report.unusedKeyswitches.isEmpty)
}

@Test func holdsASwitchOverSeveralNotes() throws {
    let report = try ClipReport(data: clip([
        note(0, 30, length: 1920), note(0, 45), note(960, 47), note(1920, 48),
    ]), file: "test.mid")
    #expect(report.notes.map(\.keyswitches) == [["slide"], ["slide"], []])
}

@Test func namesUnknownKeysAndCountsUnusedOnes() throws {
    let report = try ClipReport(data: clip([
        note(0, 15, length: 10), note(0, 45), note(4800, 32, length: 10),
    ]), file: "test.mid")
    #expect(report.notes.map(\.keyswitches) == [["key 15"]])
    #expect(report.unusedKeyswitches == ["legato": 1])
}

@Test func readsControllersAndPressure() throws {
    let report = try ClipReport(data: raw([
        [0, 0xB0, 67, 40],
        [0, 0x90, 45, 100],
        [0, 0xB0, 99, 1],
        [10, 0xA0, 45, 80],
        [0x87, 0x40, 0x80, 45, 0],
        [0, 0xB0, 67, 0],
        [0, 0x90, 45, 100],
        [10, 0xB0, 1, 70],
        [10, 0xE0, 0, 80],
        [0x87, 0x40, 0x80, 45, 0],
    ]), file: "test.mid")
    let notes = report.notes
    #expect(notes[0].articulations == ["bend", "damping"])
    #expect(notes[0].bend == .init(low: 80, high: 80))
    #expect(notes[0].damping == .init(low: 40, high: 40))
    #expect(notes[1].articulations == ["vibrato", "pitch wheel"])
    #expect(report.unknownEvents == ["CC 99": 1])
}

@Test func surveysEachLibrary() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    for library in ["A", "B"] {
        let folder = root.appendingPathComponent("MIDI/\(library)/groove")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try clip([note(0, 28, length: 10), note(0, 45), note(960, 45)])
            .write(to: folder.appendingPathComponent("one.mid"))
    }
    try Data("no".utf8).write(to: root.appendingPathComponent("MIDI/B/groove/bad.mid"))
    let survey = try Survey(folders: [root.appendingPathComponent("MIDI")])
    #expect(survey.libraries.map(\.library) == ["A", "B"])
    #expect(survey.libraries[1].files == 1)
    #expect(survey.libraries[0].articulations.map(\.name) == ["ghost note", "plain"])
    #expect(survey.libraries[0].transitions.map(\.name) == ["ghost note > plain"])
    #expect(survey.failed.count == 1)
}
