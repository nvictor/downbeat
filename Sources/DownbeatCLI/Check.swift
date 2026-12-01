import ArgumentParser
import DownbeatKit

struct Check: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Check that Logic Pro can be controlled.")

    @Flag(help: "Print JSON.")
    var json = false

    func run() throws {
        let environment = LogicApp.environment()
        if json {
            try printJSON(environment)
        } else {
            let unknown = "unknown"
            print("Accessibility: \(environment.accessibilityTrusted ? "granted" : "missing")")
            let status = environment.running.map { $0 ? "running" : "not running" } ?? unknown
            print("Logic Pro:     " + [status, environment.version].compactMap { $0 }.joined(separator: " "))
            print("Language:      \(environment.language ?? unknown)")
            print("Project:       \(environment.projectPath ?? unknown)")
            for problem in environment.problems { print("! \(problem)") }
        }
        if !environment.problems.isEmpty { throw ExitCode.failure }
    }
}
