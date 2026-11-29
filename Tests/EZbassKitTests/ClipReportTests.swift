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
    #expect(report.notes.map(\.techniques) == [["ghost note"], [], ["pop"], ["slap", "ghost note"]])
    #expect(report.bars.map(\.notes.count) == [3, 1])
    #expect(report.unusedKeyswitches.isEmpty)
}

@Test func holdsASwitchOverSeveralNotes() throws {
    let report = try ClipReport(data: clip([
        note(0, 32, length: 1920), note(0, 45), note(960, 47), note(1920, 48),
    ]), file: "test.mid")
    #expect(report.notes.map(\.techniques) == [["legato"], ["legato"], []])
}

@Test func namesUnknownKeysAndCountsUnusedOnes() throws {
    let report = try ClipReport(data: clip([
        note(0, 18, length: 10), note(0, 45), note(4800, 32, length: 10),
    ]), file: "test.mid")
    #expect(report.notes.map(\.techniques) == [["key 18"]])
    #expect(report.unusedKeyswitches == ["legato": 1])
}

@Test func readsControllersAndPressure() throws {
    let report = try ClipReport(data: raw([
        [0, 0xB0, 67, 40],
        [0, 0x90, 45, 100],
        [0, 0xB0, 99, 5],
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

@Test func foldsSlideStepsIntoTheTarget() throws {
    let report = try ClipReport(data: clip([
        note(0, 40, length: 1000),
        note(900, 30, length: 60),
        note(900, 19, length: 20), note(920, 41, length: 80),
        note(920, 19, length: 20), note(940, 42, length: 80),
        note(961, 43),
    ]), file: "test.mid")
    #expect(report.notes.map(\.pitch) == [40, 43])
    #expect(report.notes.map(\.techniques) == [[], ["slide"]])
    #expect(report.slideSteps == 2)
    #expect(report.unusedKeyswitches.isEmpty)
}

@Test func keepsTheLastStepAsTheArrivalOrSlidesOut() throws {
    func run(lastVelocity: Int) throws -> ClipReport {
        try ClipReport(data: clip([
            note(0, 40, length: 1000),
            note(900, 30, length: 40),
            note(900, 19, length: 20), note(920, 41, length: 80),
            note(920, 19, length: 20), note(940, 42, velocity: lastVelocity, length: 80),
        ]), file: "test.mid")
    }
    #expect(try run(lastVelocity: 100).notes.map(\.pitch) == [40, 42])
    #expect(try run(lastVelocity: 100).notes.map(\.techniques) == [[], ["slide"]])
    #expect(try run(lastVelocity: 20).notes.map(\.techniques) == [["slide out"]])
}

@Test func foldsAGraceNoteIntoTheMainNote() throws {
    let report = try ClipReport(data: clip([
        note(0, 36, length: 10), note(5, 38),
        note(1920, 40, length: 10), note(1925, 38),
    ]), file: "test.mid")
    #expect(report.notes.map(\.techniques) == [["grace slide up"], ["grace slide down"]])
}

@Test func pairsANoteOfNoLengthWrittenEndFirst() throws {
    let report = try ClipReport(data: raw([
        [0, 0x80, 45, 0],
        [0, 0x90, 45, 100],
        [0, 0xB0, 99, 1],
        [0, 0xB0, 98, 1],
        [0, 0xB0, 6, 38],
        [0, 0xB0, 38, 40],
    ]), file: "test.mid")
    #expect(report.notes.map(\.duration) == [0])
    #expect(report.unpairedNotes == 0)
    #expect(report.unknownEvents.isEmpty)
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
