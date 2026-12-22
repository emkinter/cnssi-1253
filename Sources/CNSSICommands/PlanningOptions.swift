import Foundation
import ArgumentParser
import ComplianceKitCore
import CNSSIWorkflow

/// Inputs shared by every planning command.
struct PlanningOptions: ParsableArguments {
    @Option(name: [.customLong("repository"), .customLong("macos-security")],
            help: "Checkout with rules in the mSCP 2.0 format (default: ../macos_security next to the project).")
    var repository: String?

    @Option(name: .customLong("project"), help: "This project's checkout (default: current directory).")
    var project: String = "."

    @Option(name: .customLong("version"), help: "Target OS release, such as 27.0. Applies to each --platform without its own.")
    var version: String?

    @Option(name: .customLong("platform"),
            help: "A platform the repository has rules for, such as macOS, or with a release, such as ubuntu:24.04. Repeat for several.")
    var platforms: [String] = []

    @Option(name: .customLong("level"), help: "low, moderate, high or all. Repeat for several (default: all).")
    var levels: [String] = []

    @Option(name: .customLong("profile"), help: "Mixed categorization, such as c-high,i-moderate,a-low. Repeatable.")
    var profiles: [String] = []

    @Option(name: .customLong("data"), help: "Mapping directory (default: data/cnssi-1253_2022.12.22_csv).")
    var data: String?

    @Option(name: .customLong("curation"), help: "Curation JSON (default: curation/cnssi-1253_<platform>_<version>.json or curation/cnssi-1253_<version>.json, when present).")
    var curation: String?

    @Flag(name: .customLong("no-curation"), help: "Ignore the default curation files.")
    var noCuration = false

    @Flag(name: .customLong("verbose"), help: "List every unmatched control, not only the counts. `plan` always lists them.")
    var verbose = false

    /// Which platforms to plan when no `--platform` is given.
    enum DefaultPlatforms: Sendable {
        /// macOS when the repository has rules for that release of it, or else every platform that has that release.
        case primary
        /// Every platform the repository has rules for with that release, for files all platforms share.
        case all
    }

    func resolve(defaultPlatforms: DefaultPlatforms = .primary) async throws -> PlanningInput {
        let project = Self.url(project)
        let repository = repository.map(Self.url) ?? project.deletingLastPathComponent().appendingPathComponent("macos_security")
        guard CKRepository(rootPath: repository).containsRules else {
            throw ValidationError("No rules were found in \(repository.path). Name a checkout with --repository.")
        }
        let targets = platforms.isEmpty ? try await Self.targets(in: repository, version: version, default: defaultPlatforms)
            : try platforms.map { try Self.target($0, version: version) }
        var selected: [ImpactProfile] = []
        for level in levels.isEmpty && profiles.isEmpty ? ["all"] : levels {
            if level == "all" { selected += ImpactLevel.allCases.reversed().map(ImpactProfile.uniform) }
            else if let value = ImpactLevel(rawValue: level) { selected.append(.uniform(value)) }
            else { throw ValidationError("--level must be low, moderate, high or all") }
        }
        for text in profiles {
            guard let profile = ImpactProfile(argument: text) else {
                throw ValidationError("--profile expects c-<level>,i-<level>,a-<level>, such as c-high,i-moderate,a-low")
            }
            selected.append(profile)
        }
        var unique: [ImpactProfile] = []
        for profile in selected where !unique.contains(profile) { unique.append(profile) }
        var curations: [RuleTarget: URL] = [:]
        for target in targets where !noCuration {
            curations[target] = curation.map(Self.url) ?? Self.defaultCuration(for: target, project: project)
        }
        return PlanningInput(project: project, repository: repository,
            data: data.map(Self.url) ?? project.appendingPathComponent("data/cnssi-1253_2022.12.22_csv"),
            targets: Self.ordered(targets), profiles: unique, curations: curations, verbose: verbose)
    }

    /// Reads `macOS` or `ubuntu:24.04`.
    static func target(_ text: String, version: String?) throws -> RuleTarget {
        let parts = text.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        guard let platform = ContentPlatform(name: parts[0]) else { throw ValidationError("Unknown --platform \(text)") }
        guard let version = parts.count == 2 ? parts[1] : version else {
            throw ValidationError("Add --version, or the release to the platform, such as --platform \(parts[0]):<version>")
        }
        guard RuleTarget.isVersionKey(version) else { throw ValidationError("Invalid version \(version) for \(platform.rawValue)") }
        return RuleTarget(platform: platform, version: version)
    }

    /// The targets a release names when no platform is given.
    static func targets(in repository: URL, version: String?, default choice: DefaultPlatforms) async throws -> [RuleTarget] {
        guard let version else { throw ValidationError("Add --version, or --platform with a release, such as --platform ubuntu:24.04") }
        guard RuleTarget.isVersionKey(version) else { throw ValidationError("Invalid --version \(version)") }
        await CKLogger.shared.setDestinations([])
        let available = Set(try await ComplianceKit(repositoryPath: repository).loadAllRules().flatMap(\.targets))
        let matching = available.filter { $0 == RuleTarget(platform: $0.platform, version: version) }
        guard !matching.isEmpty else {
            let names = ordered(available).map { "\($0.platform.rawValue) \($0.version)" }.joined(separator: ", ")
            throw ValidationError("No rules support version \(version). \(repository.lastPathComponent) has rules for \(names).")
        }
        if choice == .primary, let mac = matching.first(where: { $0.platform == .macOS }) { return [mac] }
        return ordered(matching)
    }

    /// Unique targets by platform name, then release.
    static func ordered(_ targets: some Sequence<RuleTarget>) -> [RuleTarget] {
        Set(targets).sorted {
            $0.platform == $1.platform ? $0.version.compare($1.version, options: .numeric) == .orderedAscending
                : $0.platform.rawValue < $1.platform.rawValue
        }
    }

    /// Decisions for one platform's release, or else those for the release on every platform.
    static func defaultCuration(for target: RuleTarget, project: URL) -> URL? {
        ["\(target.platform.metadataKey)_\(target.version)", target.version]
            .map { project.appendingPathComponent("curation/cnssi-1253_\($0).json") }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    static func url(_ path: String) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        return URL(fileURLWithPath: expanded, relativeTo: base).standardizedFileURL
    }
}

/// Resolved planning inputs, safe to hand to the main actor.
struct PlanningInput: Sendable {
    var project: URL
    var repository: URL
    var data: URL
    var targets: [RuleTarget]
    var profiles: [ImpactProfile]
    /// The curation file for each target that has one.
    var curations: [RuleTarget: URL] = [:]
    /// List every unmatched control in the plan summary.
    var verbose = false
}
