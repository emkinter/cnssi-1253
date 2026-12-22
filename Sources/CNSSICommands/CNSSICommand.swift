import ArgumentParser
import ComplianceKitCore

/// `cnssi` — CNSSI-1253 baselines for mSCP and other security compliance repositories, powered by ComplianceKit.
public struct CNSSICommand: AsyncParsableCommand {
    public static let configuration = CommandConfiguration(
        commandName: "cnssi",
        abstract: "Plan, install and contribute CNSSI-1253 baselines for the macOS Security Compliance Project and other repositories with rules in its format.",
        discussion: """
        Every command previews by default. Add --write, --apply or --output to change files.
        Rules come from ../macos_security unless --repository names another checkout, such as the Linux
        Security Compliance Project's. The checkout is changed only by `contribute … --apply` and `install --apply`.
        """,
        subcommands: [PlanCommand.self, InstallCommand.self, GuidanceCommand.self, ContributeCommand.self,
                      HistoryCommand.self, MigrateCommand.self, DataCommand.self])

    public init() {}
}

extension CNSSICommand {
    /// Runs the command tree with the async entry point (the synchronous `main()` cannot run async subcommands).
    public static func start() async {
        await launch(Self.self)
    }

    private static func launch<Command: AsyncParsableCommand>(_ command: Command.Type) async {
        await command.main()
    }
}
