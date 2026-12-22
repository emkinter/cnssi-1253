import Foundation
import ArgumentParser
import CNSSIWorkflow

struct InstallCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "install",
        abstract: "Install planned baselines into the repository's custom/ folder, leaving upstream rules untouched.",
        discussion: "All planned levels are combined, so each custom rule file carries every CNSSI tag and code at once.")

    @OptionGroup var planning: PlanningOptions

    @Option(name: .customLong("custom-dir"), help: "Target custom folder (default: <repository>/custom).")
    var customDirectory: String?

    @Flag(name: .customLong("apply"), help: "Write the files. Without it, only a preview is shown.")
    var apply = false

    func run() async throws {
        try await Self.perform(await planning.resolve(), customDirectory: customDirectory.map(PlanningOptions.url), apply: apply)
    }

    @MainActor static func perform(_ input: PlanningInput, customDirectory: URL?, apply: Bool) async throws {
        if !apply { print(CNSSIActions.previewBanner(input.repository, flag: "--apply") + "\n") }
        let plan = try await CNSSIActions.makePlan(input)
        defer { plan.discard() }
        CNSSIActions.report(plan, listControls: input.verbose)
        if !input.verbose { print("\n(Add --verbose to list every unmatched control.)") }
        let directory = customDirectory ?? CNSSIInstallation.defaultCustomDirectory(repositoryURL: input.repository)
        let edits = try await CNSSIInstallation().plan(plan, customDirectory: directory)
        print("\n\(edits.changes.count) files in \(directory.path)\(apply ? ":" : " would change:")")
        CNSSIActions.report(edits, relativeTo: directory)
        guard apply else {
            print("\n" + CNSSIActions.previewBanner(input.repository, flag: "--apply"))
            return
        }
        try edits.apply()
        print("Installed into \(directory.path)")
    }
}
