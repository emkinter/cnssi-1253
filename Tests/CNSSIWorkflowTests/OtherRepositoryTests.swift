import Foundation
import Testing
import ComplianceKitCore
@testable import CNSSICommands
@testable import CNSSIWorkflow

/// Runs against a small repository laid out like the Linux project's: draft rules only, for Ubuntu and Red Hat,
/// with no baselines, schemas or metadata.
struct OtherRepositoryTests {
    static let ubuntu = RuleTarget(platform: .ubuntu, version: "24.04")
    static let redHat = RuleTarget(platform: .redHat, version: "9")

    /// A repository and a project folder that are removed with the test.
    final class Fixture {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("cnssi-linux-\(UUID().uuidString)")
        var repository: URL { root.appendingPathComponent("linux_security") }
        var project: URL { root.appendingPathComponent("project") }

        init() throws {
            try write(Self.rule("audit_shared", control: "AU-2", platforms: ["ubuntu: {'24.04': {}}", "redhat: {'9': {}}"]), to: "audit/audit_shared.yaml")
            try write(Self.rule("os_ubuntu", control: "CM-6", platforms: ["ubuntu: {'24.04': {}, '22.04': {}}"]), to: "os/os_ubuntu.yaml")
            try write(Self.rule("os_redhat", control: "CM-6", platforms: ["redhat: {'9': {}}"]), to: "os/os_redhat.yaml")
            // An unfinished draft: it uses a value it doesn't define.
            try write(Self.rule("os_unfinished", control: "CM-6", platforms: ["ubuntu: {'24.04': {}}"], discussion: "Set $ODV."), to: "os/os_unfinished.yaml")
            try FileManager.default.createDirectory(at: project.appendingPathComponent("curation"), withIntermediateDirectories: true)
        }

        deinit { try? FileManager.default.removeItem(at: root) }

        func url(_ path: String) -> URL { repository.appendingPathComponent("drafts/2working").appendingPathComponent(path) }

        func write(_ text: String, to path: String) throws {
            try FileManager.default.createDirectory(at: url(path).deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url(path))
        }

        static func rule(_ id: String, control: String, platforms: [String], discussion: String = "Configure it.") -> String {
            """
            id: \(id)
            title: \(id)
            discussion: \(discussion)
            references:
              nist:
                800-53r5:
                  - \(control)
            platforms:
            \(platforms.map { "  " + $0 }.joined(separator: "\n"))
            tags:
              - cnssi-1253_low
            severity: medium

            """
        }

        func plan(_ targets: [RuleTarget], profiles: [ImpactProfile] = [.uniform(.high)],
                  curations: [RuleTarget: CNSSICuration] = [:]) async throws -> CNSSIPlan {
            try await CNSSIWorkflow().plan(CNSSIPlanRequest(repositoryURL: repository, dataDirectory: CNSSIMappingTableTests.data,
                targets: targets, profiles: profiles, targetCurations: curations))
        }
    }

    // MARK: Planning

    @Test func plansEachPlatformsRules() async throws {
        let fixture = try Fixture()
        let plan = try await fixture.plan([Self.ubuntu, Self.redHat])
        defer { plan.discard() }
        #expect(plan.baselines.map(\.baselineID) == ["cnssi-1253_high_ubuntu_24.04", "cnssi-1253_high_redhat_9"])
        #expect(plan.baselines.map(\.generation.baseline.rules) == [["audit_shared", "os_ubuntu"], ["audit_shared", "os_redhat"]])
        #expect(plan.baselines[1].generation.baseline.title == "Red Hat 9: Security Configuration - cnssi-1253_high")
        #expect(plan.notices.contains { $0.path.hasSuffix("os_unfinished.yaml") })
        #expect(plan.notices.filter { $0.path.hasSuffix("os_unfinished.yaml") }.count == 1, "Each notice is reported once")
    }

    @Test func curationAppliesOnlyToItsTarget() async throws {
        let fixture = try Fixture()
        let curation = CNSSICuration(all: ["audit_shared": TailoringDecision(included: false, reason: "Test")])
        let plan = try await fixture.plan([Self.ubuntu, Self.redHat], curations: [Self.redHat: curation])
        defer { plan.discard() }
        #expect(plan.baselines.map(\.generation.baseline.rules) == [["audit_shared", "os_ubuntu"], ["os_redhat"]])
        #expect(plan.baselines.map(\.curation) == [.empty, curation])
    }

    @Test func writesBundlesInOneFolderPerTarget() async throws {
        let fixture = try Fixture()
        let plan = try await fixture.plan([Self.ubuntu, Self.redHat])
        defer { plan.discard() }
        _ = try CNSSIBundleWriter(projectDirectory: fixture.project).write(plan)
        for path in ["ubuntu_24.04_cnssi-1253/cnssi-1253_high/baselines/cnssi-1253_high_ubuntu_24.04.yaml",
                     "redhat_9_cnssi-1253/cnssi-1253_high/rules/audit/audit_shared.yaml"] {
            #expect(FileManager.default.fileExists(atPath: fixture.project.appendingPathComponent("builds/\(path)").path), "\(path)")
        }
    }

    // MARK: Contributing

    @Test func contributesReferencesToDraftRules() async throws {
        let fixture = try Fixture()
        let plan = try await fixture.plan([Self.ubuntu, Self.redHat], profiles: ImpactLevel.allCases.map(ImpactProfile.uniform))
        defer { plan.discard() }
        let contribution = try await CNSSIContribution().referencesPlan(plan)
        #expect(Set(contribution.entries.map(\.ruleID)) == ["audit_shared", "os_redhat", "os_ubuntu"])
        try contribution.apply()
        let rule = try String(contentsOf: fixture.url("os/os_ubuntu.yaml"), encoding: .utf8)
        #expect(rule.contains("cnssi-1253"))
        #expect(try await CNSSIContribution().referencesPlan(plan).isEmpty)
    }

    @Test func contributesTagsAndBaselinesWithoutSchemas() async throws {
        let fixture = try Fixture()
        let plan = try await fixture.plan([Self.ubuntu, Self.redHat])
        defer { plan.discard() }
        let contribution = try await CNSSIContribution().baselinePlan(plan)
        try contribution.apply()
        #expect(try String(contentsOf: fixture.url("os/os_redhat.yaml"), encoding: .utf8).contains("- cnssi-1253_high"))
        let baselines = CKRepository(rootPath: fixture.repository).baselinesDirectory
        let ubuntu = try String(contentsOf: baselines.appendingPathComponent("ubuntu/cnssi-1253_high_ubuntu_24.04.yaml"), encoding: .utf8)
        #expect(ubuntu.contains("  os: Ubuntu\n  version: 24.04\n"))
        #expect(ubuntu.contains("- os_ubuntu") && !ubuntu.contains("- os_redhat") && !ubuntu.contains("- os_unfinished"))
    }

    @Test func baselineVersionsKeepTheirSpelling() {
        #expect(["27.0", "24.04", "9", "24.10", "8.10"].map(MSCPBaselineRenderer.version) == ["27.0", "24.04", "9", "'24.10'", "'8.10'"])
    }

    // MARK: Options

    @Test func platformsCanCarryTheirOwnVersion() throws {
        #expect(try PlanningOptions.target("ubuntu:24.04", version: nil) == Self.ubuntu)
        #expect(try PlanningOptions.target("rhel", version: "9") == Self.redHat)
        #expect(try PlanningOptions.target("redhat:9", version: "24.04") == Self.redHat)
        #expect(throws: (any Error).self) { try PlanningOptions.target("ubuntu", version: nil) }
        #expect(throws: (any Error).self) { try PlanningOptions.target("ubuntu:", version: nil) }
        #expect(throws: (any Error).self) { try PlanningOptions.target("macOS", version: "latest") }
    }

    @Test func platformsDefaultToThoseWithTheVersion() async throws {
        let fixture = try Fixture()
        #expect(try await PlanningOptions.targets(in: fixture.repository, version: "24.04", default: .primary) == [Self.ubuntu])
        #expect(try await PlanningOptions.targets(in: fixture.repository, version: "9", default: .all) == [Self.redHat])
        await #expect { try await PlanningOptions.targets(in: fixture.repository, version: "27.0", default: .all) } throws: {
            "\($0)".contains("Red Hat 9, Ubuntu 22.04, Ubuntu 24.04")
        }
    }

    @Test func curationFilesCanNameAPlatform() throws {
        let fixture = try Fixture()
        let folder = fixture.project.appendingPathComponent("curation")
        #expect(PlanningOptions.defaultCuration(for: Self.ubuntu, project: fixture.project) == nil)
        try Data("{}".utf8).write(to: folder.appendingPathComponent("cnssi-1253_24.04.json"))
        #expect(PlanningOptions.defaultCuration(for: Self.ubuntu, project: fixture.project)?.lastPathComponent == "cnssi-1253_24.04.json")
        try Data("{}".utf8).write(to: folder.appendingPathComponent("cnssi-1253_ubuntu_24.04.json"))
        #expect(PlanningOptions.defaultCuration(for: Self.ubuntu, project: fixture.project)?.lastPathComponent == "cnssi-1253_ubuntu_24.04.json")
    }
}
