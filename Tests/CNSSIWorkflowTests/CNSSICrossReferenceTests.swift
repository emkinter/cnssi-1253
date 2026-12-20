import Foundation
import Testing
@testable import CNSSIWorkflow

@Suite struct CNSSICrossReferenceTests {
    static let ch = CNSSICode(rawValue: "CH")!, il = CNSSICode(rawValue: "IL")!

    @Test func padsControlsTheWayControlFreakDoes() {
        #expect(CNSSICrossReference.paddedID("AC-2") == "AC-02")
        #expect(CNSSICrossReference.paddedID("AC-2(1)") == "AC-02(01)")
        #expect(CNSSICrossReference.paddedID("sc-12(13)") == "SC-12(13)")
        #expect(CNSSICrossReference.paddedID("CCI-000366") == nil)
        #expect(CNSSICrossReference.paddedID("AC-2(1)(a)") == nil)
    }

    @Test func linksCodesAndControls() throws {
        var table = CNSSIMappingTable()
        table.insert("AC-2(1)", code: Self.ch)
        table.insert("AC-2(1)", code: Self.il)
        table.insert("SC-7", code: Self.ch)
        let reference = CNSSICrossReference(table: table, edition: "2022.12.22", baseURL: "https://example.com/docs/")
        #expect(reference.codeURLTemplate == "https://example.com/docs/{id}.md")
        #expect(reference.controlURL("AC-2(1)") == "https://controlfreak.risk-redux.io/controls/AC-02(01)")

        let files = try reference.files()
        #expect(Set(files.keys) == Set(CNSSICode.allCases.map(CNSSICrossReference.pageFilename) + ["README.md", "cnssi-1253-cross-reference.json"]))
        let page = try #require(files["CH.md"])
        #expect(page.contains("(December 22, 2022)"))
        #expect(page.contains("## AC: Access Control"))
        #expect(page.contains("| [AC-2(1)](https://controlfreak.risk-redux.io/controls/AC-02(01)) | [IL](IL.md) |"))
        #expect(page.contains("| [SC-7](https://controlfreak.risk-redux.io/controls/SC-07) | None |"))
        #expect(try #require(files["CM.md"]).contains("The 0 NIST"))

        let json = try JSONSerialization.jsonObject(with: Data(try #require(files["cnssi-1253-cross-reference.json"]).utf8)) as? [String: Any]
        let controls = try #require(json?["controls"] as? [[String: Any]])
        #expect(controls.map { $0["id"] as? String } == ["AC-2(1)", "SC-7"])
        #expect(controls.first?["codes"] as? [String] == ["CH", "IL"])
        #expect(controls.first?["paddedID"] as? String == "AC-02(01)")
    }

    @Test func generatesTheSameOutputTwice() throws {
        let data = CNSSIMappingTableTests.data
        let table = try CNSSIMappingTable.load(directory: data)
        let first = try CNSSICrossReference(table: table, edition: "2022.12.22").files()
        let second = try CNSSICrossReference(table: table, edition: "2022.12.22").files()
        #expect(first == second)
        #expect(first["README.md"]?.contains("| `cnssi-1253_high` | [CH](CH.md), [IH](IH.md), [AH](AH.md) |") == true)
    }

    @Test func findsEditionsAndRelativePaths() {
        #expect(CNSSICrossReference.edition(fromDataFolder: "cnssi-1253_2022.12.22_csv") == "2022.12.22")
        #expect(CNSSICrossReference.edition(fromDataFolder: "mapping") == nil)
        let path = CNSSICrossReference.relativePath(from: URL(fileURLWithPath: "/repo/docs/cnssi-1253"),
                                                    to: URL(fileURLWithPath: "/repo/data/x_csv/table.csv"))
        #expect(path == "../../data/x_csv/table.csv")
    }
}
