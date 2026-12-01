import ApplicationServices
import Foundation

public struct FlexPitchConversion: Codable, Sendable {
    public let track: TrackSummary
    public let region: String
    public let noteCount: Int?
}

extension LogicApp {
    private static let flexPitch = "Flex Pitch"
    private static let createMIDI = "Create MIDI Track from Flex Pitch Data"

    public func enableFlexPitch(on reference: String) throws -> TrackSummary {
        try prepareForFlexPitch()
        let track = try selectTrack(reference)
        try setFlexPitch()
        return track
    }

    /// Converts one audio region at its original position, including regions off the bar lines.
    public func convertFlexPitch(_ reference: RegionReference) throws -> FlexPitchConversion {
        try prepareForFlexPitch()
        let source = try select(reference, anyPosition: true)
        guard let audio = try regions(on: source.track).first(where: {
            $0.selected && $0.help?.contains("Audio region.") == true
        }), let name = audio.name else {
            throw DownbeatError("Select an audio region to convert.")
        }
        try setFlexPitch()

        let count = try trackSummaries().count
        let item = try wait("Flex Pitch analysis and an enabled \"\(Self.createMIDI)\" command", seconds: 120) {
            try flexConversionItem()
        }
        try pickFlexMenuItem(item)

        let result: (TrackSummary, String)
        do {
            result = try wait("the new MIDI track and region") { () -> (TrackSummary, String)? in
                let headers = try trackSummaries()
                guard headers.count == count + 1,
                      let lane = try tracks().first(where: { lane in
                          lane.regions.contains {
                              $0.selected && $0.help?.contains("MIDI region.") == true
                                  && $0.help.flatMap(Self.position) == audio.help.flatMap(Self.position)
                                  && $0.name.map(Self.regionName) == Self.regionName(name)
                          }
                      }),
                      let track = headers.first(where: { $0.number == Self.trackParts(lane.name).number }) else {
                    return nil
                }
                return (track, Self.regionName(name))
            }
        } catch {
            throw DownbeatError("Logic Pro received the conversion command, but its result could not be verified. Check the Tracks area before retrying. \(error)")
        }
        // Logic selects the generated notes and shows their total in the Piano Roll inspector.
        let noteCount = try? wait("the Piano Roll note count", seconds: 2) { flexNoteCount }
        return FlexPitchConversion(track: result.0, region: result.1, noteCount: noteCount)
    }

    private func prepareForFlexPitch() throws {
        let transport = try status()
        guard !transport.playing && !transport.recording else {
            throw DownbeatError("Stop playback or recording before using Flex Pitch.")
        }
        try activate()
    }

    /// The audio editor has Track, File and Smart Tempo tabs. Use its Track tab even
    /// if the user last opened a different editor, and keep its Edit menu scoped here.
    private var audioEditor: AXElement? {
        projectWindow?.element.first { element in
            element.children.contains {
                $0.role == kAXRadioButtonRole && $0.string(kAXDescriptionAttribute) == "File"
            } && element.children.contains {
                $0.role == kAXRadioButtonRole && $0.string(kAXDescriptionAttribute) == "Track"
            }
        }
    }

    private var flexMode: AXElement? {
        audioEditor?.first {
            $0.role == kAXPopUpButtonRole && [$0.title, $0.string(kAXValueAttribute)].contains {
                $0?.hasPrefix("Flex") == true
            }
        }
    }

    private var isFlexPitch: Bool {
        guard let mode = flexMode else { return false }
        return mode.title == Self.flexPitch || mode.string(kAXValueAttribute) == Self.flexPitch
    }

    private func setFlexPitch() throws {
        let editors = try control { $0.identifier == "controlBar/editorsButton" }
        if editors.bool(kAXValueAttribute) != true {
            pressFlexControl(editors)
        }
        let editor = try wait("the Audio Track Editor for the selected audio track", seconds: 5) { audioEditor }
        if let tab = editor.children.first(where: {
            $0.role == kAXRadioButtonRole && $0.string(kAXDescriptionAttribute) == "Track"
        }), tab.bool(kAXValueAttribute) != true {
            pressFlexControl(tab)
        }

        let toggle = try wait("the Audio Track Editor's Flex button") {
            audioEditor?.first {
                $0.role == kAXCheckBoxRole && $0.string(kAXHelpAttribute)?.hasPrefix("Show/Hide Flex") == true
            }
        }
        if toggle.bool(kAXValueAttribute) != true {
            pressFlexControl(toggle)
        }
        var confirmed = false
        let mode = try wait("the Flex mode menu") {
            if !confirmed, let button = dialogs.lazy.compactMap({ dialog in
                dialog.first { $0.role == kAXButtonRole && $0.title == "Turn on Flex" }
            }).first {
                pressFlexControl(button)
                confirmed = true
            }
            return flexMode
        }
        guard !isFlexPitch else { return }

        pressFlexControl(mode)
        let item = try wait("the Flex Pitch menu item") {
            flexMode?.first(maxDepth: 3) { $0.role == kAXMenuItemRole && $0.title == Self.flexPitch }
        }
        try pickFlexMenuItem(item)
        try wait("Logic Pro to switch to Flex Pitch", seconds: 120) {
            isFlexPitch && dialogs.isEmpty ? true : nil
        }
    }

    private func flexConversionItem() throws -> AXElement? {
        guard dialogs.isEmpty,
              let edit = audioEditor?.first(where: {
                  $0.role == "AXMenuButton" && $0.string(kAXDescriptionAttribute) == "Edit"
              }) else { return nil }
        pressFlexControl(edit)
        let menu = try wait("the Audio Track Editor's Edit menu", seconds: 5) {
            edit.first(maxDepth: 3) { $0.role == kAXMenuRole }
        }
        if let item = menu.first(where: { $0.title == Self.createMIDI }),
           item.bool(kAXEnabledAttribute) != false {
            return item
        }
        try menu.perform(kAXCancelAction)
        return nil
    }

    private func pressFlexControl(_ control: AXElement) {
        // Logic can report an AX error after opening a menu or switching editors.
        // Verify the result at the call site.
        _ = AXUIElementPerformAction(control.raw, kAXPressAction as CFString)
    }

    private func pickFlexMenuItem(_ item: AXElement) throws {
        // Logic's local menus use Pick. Some macOS versions expose only Press.
        var actions: CFArray?
        AXUIElementCopyActionNames(item.raw, &actions)
        let available = actions as? [String] ?? []
        try item.perform(available.contains(kAXPickAction) ? kAXPickAction : kAXPressAction)
    }

    private var flexNoteCount: Int? {
        var count: Int?
        _ = projectWindow?.element.first { element in
            guard element.role == kAXStaticTextRole,
                  let text = element.string(kAXValueAttribute) ?? element.title,
                  let match = text.prefixMatch(of: /(\d+) Notes?\b/) else { return false }
            count = Int(match.1)
            return count != nil
        }
        return count
    }
}
