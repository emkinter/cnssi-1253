import Foundation
import ArgumentParser
import ComplianceKitCore
import CNSSIWorkflow

struct ContributeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "contribute",
        abstract: "Prepare upstream changes, such as for usnistgov/macos_security, in your checkout of the repository.",
        discussion: """
        Plans cover every platform with rules for --version and all three levels unless you narrow them, because
        rule files are shared by every platform. For platforms with different releases, name each one, such as
        --platform ubuntu:24.04 --platform redhat:9. Only CNSSI fields change and the formatting is kept.
        Nothing is committed, pushed or opened as a pull request.
        """,
        subcommands: [ReferencesCommand.self, BaselineCommand.self])

    struct ReferencesCommand: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "references",
            abstract: "Set references.cnss.cnssi-1253 on every rule a CNSSI-1253 mapping selects.",
            discussion: "Use --code to update one code at a time, for example to make one commit per code.")

        @OptionGroup var planning: PlanningOptions

        @Option(name: .customLong("code"), help: "Only update these codes (CH, CM, CL, IH, IM, IL, AH, AM, AL). Repeatable.")
        var codes: [String] = []

        @Option(name: .customLong("report"), help: "Also write a Markdown summary, for example for a pull request description.")
        var report: String?

        @Flag(name: .customLong("apply"), help: "Edit the rule files. Without it, only a preview is shown.")
        var apply = false

        func run() async throws {
            let only = try codes.isEmpty ? nil : Set(codes.map { text -> CNSSICode in
                guard let code = CNSSICode(rawValue: text) else { throw ValidationError("Unknown code \(text)") }
                return code
            })
            try await ContributeCommand.perform(await planning.resolve(defaultPlatforms: .all),
                kind: .references(only), report: report.map(PlanningOptions.url), apply: apply)
        }
    }

    struct BaselineCommand: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "baseline",
            abstract: "Fix cnssi-1253_<level> rule tags and regenerate the upstream cnssi-1253 baseline files.")

        @OptionGroup var planning: PlanningOptions

        @Option(name: .customLong("report"), help: "Also write a Markdown summary, for example for a pull request description.")
        var report: String?

        @Flag(name: .customLong("apply"), help: "Edit the rule and baseline files. Without it, only a preview is shown.")
        var apply = false

        func run() async throws {
            try await ContributeCommand.perform(await planning.resolve(defaultPlatforms: .all),
                kind: .baseline, report: report.map(PlanningOptions.url), apply: apply)
        }
    }

    enum Kind: Sendable { case references(Set<CNSSICode>?), baseline }

    @MainActor static func perform(_ input: PlanningInput, kind: Kind, report: URL?, apply: Bool) async throws {
        if !apply { print(CNSSIActions.previewBanner(input.repository, flag: "--apply") + "\n") }
        let plan = try await CNSSIActions.makePlan(input)
        defer { plan.discard() }
        CNSSIActions.report(plan, listControls: input.verbose)
        if !input.verbose { print("\n(Add --verbose to list every unmatched control.)") }
        let contribution: CNSSIContributionPlan
        let title: String
        switch kind {
        case .references(let only):
            contribution = try await CNSSIContribution().referencesPlan(plan, only: only)
            title = "CNSSI-1253 references" + (only.map { " (" + $0.sorted().map(\.rawValue).joined(separator: ", ") + ")" } ?? "")
        case .baseline:
            contribution = try await CNSSIContribution().baselinePlan(plan)
            title = "CNSSI-1253 baselines"
        }
        let markdown = CNSSIContributionReport(title: title, plan: plan, contribution: contribution).markdown
        let heading = apply ? "Changes being made" : "Proposed changes, not yet made"
        print("\n===== \(heading) (also the pull request description) =====\n")
        print(markdown)
        print("\n===== End of \(apply ? "changes" : "proposed changes") =====")
        if let report {
            try Data(markdown.utf8).write(to: report, options: .atomic)
            print("Wrote \(report.path)")
        }
        guard !contribution.isEmpty else {
            print("Nothing to change: \(input.repository.path) already matches the mapping.")
            return
        }
        guard apply else {
            print("\n" + CNSSIActions.previewBanner(input.repository, flag: "--apply"))
            print("With --apply, \(contribution.entries.count) files would be edited.")
            return
        }
        try contribution.apply()
        print("Edited \(contribution.entries.count) files. Review them with `git diff` in \(input.repository.path).")
    }
}
