import ArgumentParser

@main
struct Downbeat: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "downbeat",
        abstract: "Work with MIDI files and control Logic Pro from the command line.",
        version: "0.3.1",
        subcommands: [MIDICommands.self, Logic.self, EZdrummer.self, EZbass.self]
    )
}
