# macOS Security Compliance Project (mSCP) CNSSI-1253 Baselines

This project creates CNSSI-1253 baselines for the [macOS Security Compliance Project (mSCP)](https://github.com/usnistgov/macos_security) and prepares them for contribution upstream. The `cnssi` tool is built on the [ComplianceKit](https://github.com/emkinter/ComplianceKit) package and needs no Python.

Clone [macos_security](https://github.com/usnistgov/macos_security), this repository and ComplianceKit (its `next` branch) into the same parent folder. ComplianceKit is a local package dependency, so the folder names must match:

```
Projects/
  ComplianceKit/
  macos_security/
  macos_security_cnssi/
```

Sections, from most to least common:

* [Creating CNSSI-1253 baselines for a new OS release](#creating-cnssi-1253-baselines-for-a-new-os-release)
* [Contributing to usnistgov/macos_security](#contributing-to-usnistgovmacos_security)
* [Using a baseline locally](#using-a-baseline-locally)
* [The CNSSI-1253 control table](#the-cnssi-1253-control-table)
* [Building and testing](#building-and-testing)
* [Project layout](#project-layout)

Every command shows a preview first. Files change only with `--write`, `--apply` or `--output`.

------------------------------------------------------------------------------------------

## Creating CNSSI-1253 baselines for a new OS release

### 1. Plan

```sh
swift run cnssi plan --version 27.0 --platform macOS --platform iOS --platform visionOS
```

Each release is planned for low, moderate and high unless you narrow it with `--level`. A mixed categorization can be planned with `--profile c-high,i-moderate,a-low`. For every baseline, the preview shows:

* the number of rules and sections;
* the mapped controls with no rule, split into *policy and procedures* controls (`XX-1`, met by documentation) and technical controls *without a rule*;
* any **curation required**: selected rules that are variants of one setting, such as `auth_smartcard_certificate_trust_enforce_high` and `…_moderate`.

A matching rule supports a control; it does not by itself establish CNSSI compliance. Assess unmatched controls separately.

### 2. Curate

Record a decision for every reported conflict in `curation/cnssi-1253_<version>.json`. The file is picked up automatically:

```json
{
  "version": "27.0",
  "levels": {
    "high":     { "auth_smartcard_certificate_trust_enforce_moderate": { "included": false, "reason": "…" } },
    "moderate": { "auth_smartcard_certificate_trust_enforce_high":     { "included": false, "reason": "…" } },
    "low":      { "auth_smartcard_certificate_trust_enforce_high":     { "included": false, "reason": "…" } }
  }
}
```

* Each exclusion needs a reason, which is recorded in the bundle's manifest and in pull request reports.
* Decisions under `"all"` apply to every level.
* An entry with `"included": true, "organizationDefinedValue": …` sets an organization-defined value.
* No rule is discarded automatically because of its name.
* The older flat format, `{ "rule_id": "reason" }`, is still read.

### 3. Write the bundles

```sh
swift run cnssi plan --version 27.0 --platform macOS --platform iOS --platform visionOS --write
```

Bundles go to `builds/<platform>_<version>_cnssi-1253/cnssi-1253_<level>/`, for example `builds/macos_27.0_cnssi-1253/cnssi-1253_high/`. Existing bundles are never overwritten. Each bundle contains:

* `baselines/<id>.yaml`: the schema-validated baseline;
* `rules/<section>/<rule>.yaml`: partial rule overlays (CNSSI tag and codes);
* `coverage.json`: control-to-rule coverage, including the classification of each unmatched control;
* `manifest.json`: package version, mSCP revision, rule, schema and mapping hashes, exclusions. The mSCP path is relative, so bundles match on every machine;
* `cnssi.json`: the CNSSI summary (profile, codes per rule, unmatched controls, mapping and curation hashes).

### 4. Compare with the previous release

Every written bundle is recorded in a local SwiftData history (`.compliancekit/history.store`, not committed):

```sh
swift run cnssi history list
swift run cnssi history diff <older-id> <newer-id>
```

The diff lists added and removed rules, newly matched and unmatched controls, changed codes and curation changes.

------------------------------------------------------------------------------------------

## Contributing to usnistgov/macos_security

Two separate pull requests carry CNSSI-1253 upstream:

* **[Rule tag fixes](#pull-request-1-rule-tag-fixes):** corrects the `cnssi-1253_<level>` tags and regenerates the `cnssi-1253_low`, `cnssi-1253_moderate` and `cnssi-1253_high` baselines. It needs no change to mSCP's code.
* **[Reference updates](#pull-request-2-reference-updates):** adds a new `references.cnss.cnssi-1253` key with each rule's CNSSI-1253 codes. It needs a setup commit in mSCP's Python first.

`cnssi contribute` prepares both in your mSCP checkout. It:

* plans macOS, iOS and visionOS at all three levels by default, because rule files are shared by every platform (`--platform` and `--level` narrow it);
* changes only the CNSSI fields and keeps mSCP's formatting;
* checks every edited file against the checkout's own schemas;
* refuses to write files that changed after planning.

`cnssi` never commits, pushes or opens a pull request. The steps below do that with `git` and the [GitHub CLI](https://cli.github.com) (`gh`).

### One-time setup

1. Sign in to GitHub: `gh auth login`.
2. Fork [usnistgov/macos_security](https://github.com/usnistgov/macos_security) to your account and give your `../macos_security` checkout a remote for each. The commands below call usnistgov's remote `upstream` and your fork `origin`:

   ```sh
   cd ../macos_security
   gh repo fork --remote --remote-name origin   # or: git remote add origin https://github.com/<you>/macos_security.git
   git remote -v                                # upstream → usnistgov, origin → your fork
   ```

   If your checkout uses other names, substitute them.

3. Set up mSCP's Python environment as its README describes, if you want to check rendering before you push (`pip install -r requirements-dev.txt` adds pytest).

Each pull request gets its own branch, made from usnistgov's latest `main`, so they can be reviewed and merged independently. Before starting one, make sure the checkout has no uncommitted changes (`git status`).

### Pull request 1: rule tag fixes

1. **Open an issue first (recommended).** mSCP asks for contributions to be discussed in an issue. [contributions/cnssi-1253-baseline-updates-issue.md](contributions/cnssi-1253-baseline-updates-issue.md) documents every change and its source:

   ```sh
   gh issue create --repo usnistgov/macos_security --title "cnssi-1253 baseline updates" \
       --body-file ../macos_security_cnssi/contributions/cnssi-1253-baseline-updates-issue.md
   ```

   The maintainers may ask you to target a development branch instead of `main`; if so, use it in place of `upstream/main` below and in `--base`.

2. **Create the branch** in `../macos_security`:

   ```sh
   git fetch upstream
   git switch -c cnssi-1253-baseline-fixes upstream/main
   ```

3. **Preview and write the pull request description**, from this repository. Read the preview: it lists every rule whose tags change and every baseline that is regenerated.

   ```sh
   cd ../macos_security_cnssi
   swift run cnssi contribute baseline --version 27.0 --report /tmp/baselines.md
   ```

4. **Apply the changes:**

   ```sh
   swift run cnssi contribute baseline --version 27.0 --apply
   ```

   This changes two kinds of files:

   * **Rule tags:** the `cnssi-1253_<level>` tags are set to match the curated mapping.
   * **Baseline files:** `baselines/<platform>/cnssi-1253_<level>_<platform>_<version>.yaml` is regenerated from the tags with ComplianceKit's tag-based selection, the same way mSCP builds baselines. Only the `profile:` block is replaced; the title, description and authors are kept as they are.

   The tool deliberately leaves two kinds of rules unchanged, and the report lists them:

   * rules in the Inherent, Permanent, Not Applicable and Supplemental sections, which keep their existing tags;
   * rules without NIST 800-53r5 references, which no mapping can evaluate.

5. **Review and commit** in `../macos_security`:

   ```sh
   cd ../macos_security
   git diff --stat && git diff               # only cnssi-1253 tags and the cnssi-1253 baselines should change
   git add -A src/mscp/data
   git commit -m "fix(cnssi): correct cnssi-1253 rule tags and regenerate cnssi-1253 baselines"
   ```

6. **Push and open the pull request.** Add `Closes #<issue>` to the top of `/tmp/baselines.md` if you opened an issue.

   ```sh
   git push -u origin cnssi-1253-baseline-fixes
   gh pr create --repo usnistgov/macos_security --base main \
       --title "Correct cnssi-1253 rule tags and baselines" --body-file /tmp/baselines.md
   ```

### Pull request 2: reference updates

Every rule a CNSSI-1253 mapping selects gets the codes of the objectives and levels that select it:

```yaml
references:
  cnss:
    cnssi-1253:
      - CH
      - IH
```

The codes are `CH`, `CM`, `CL` (confidentiality), `IH`, `IM`, `IL` (integrity) and `AH`, `AM`, `AL` (availability).

1. **Open an issue first (recommended)** to agree the `cnss.cnssi-1253` key with the maintainers before writing the setup commit.

2. **Create the branch** in `../macos_security`:

   ```sh
   git fetch upstream
   git switch -c cnssi-1253-references upstream/main
   ```

3. **Write the setup commit.** mSCP's schema already accepts unknown reference keys, so the rule files validate without it, but mSCP's Python would file `cnss` under custom references and never show it in guidance. The `hhs.hicp` reference is the closest model; add a `cnss.cnssi-1253` counterpart next to it in each file:

   | File (under `src/mscp/`) | Change |
   |---|---|
   | `classes/references.py` | A `CnssReferences` model with a sorted `cnssi_1253: list[str] \| None` field, and `cnss: CnssReferences \| None = None` on `References`. |
   | `classes/macsecurityrule.py` | A `cnss` branch in the reference-key loop, mapping the YAML key `cnssi-1253` to `cnssi_1253` as `nist_map` does for `800-53r5`. Check that `to_yaml` writes it back as `cnssi-1253`. |
   | `data/schema/mscp_rule.json` | A `cnss` object with a `cnssi-1253` array of the nine codes, so the key is documented and checked. |
   | `data/templates/documents/markdown/rule.md.jinja` | A **CNSSI-1253** row in both reference tables, shown when `"CNSSI-1253" in baseline.title \| upper or show_all_tags`. |
   | `data/templates/documents/html/rule.html.jinja`, `data/templates/documents/typst/rule.typ.jinja` | The same row. |
   | `generate/spreadsheet.py` | A `cnss_cnssi_1253` column: in the column list, the exported row, `simple_ref_map` and the import from a row. |
   | `generate/guidance_support/excel.py` | `"cnss"` in the column order. |

   Check it, then commit:

   ```sh
   python3 -m pytest
   git add -A src/mscp
   git commit -m "feat(references): add the CNSS CNSSI-1253 reference key"
   ```

4. **Preview and write the pull request description**, from this repository:

   ```sh
   cd ../macos_security_cnssi
   swift run cnssi contribute references --version 27.0 --report /tmp/references.md
   ```

5. **Add the references as one commit per code**, which keeps the diff reviewable:

   ```sh
   scripts/contribute-references.sh ../macos_security 27.0
   ```

   Both arguments are optional and default to `../macos_security` and `27.0`. Set `CNSSI` to a built `cnssi` binary to skip `swift run`. The script refuses to run if the mSCP checkout has uncommitted changes, and it never pushes. Without the script, `--code CH --apply` updates one code at a time, and `--apply` alone updates all nine.

6. **Check the rendering** in `../macos_security`: generate guidance for a CNSSI baseline and confirm each rule shows its **CNSSI-1253** row.

   ```sh
   cd ../macos_security
   python3 mscp.py guidance baselines/macos/cnssi-1253_high_macos_27.0.yaml
   git status                                 # should be clean: generated guidance goes to the ignored build/ folder
   ```

7. **Push and open the pull request:**

   ```sh
   git push -u origin cnssi-1253-references
   gh pr create --repo usnistgov/macos_security --base main \
       --title "Add CNSSI-1253 references to rules" --body-file /tmp/references.md
   ```

### After review

If the maintainers ask for changes, make them on the same branch, commit and `git push`; the pull request updates itself. If a curation decision or the control table changes, rerun the `contribute … --apply` step on the branch with no uncommitted changes, then commit and push the result: it only writes the differences.

------------------------------------------------------------------------------------------

## Using a baseline locally

Install into mSCP's `custom/` folder instead of editing upstream rules. All planned levels are combined, so each custom rule file carries every CNSSI tag at once:

```sh
swift run cnssi install --version 27.0 --platform macOS            # preview
swift run cnssi install --version 27.0 --platform macOS --apply    # writes ../macos_security/custom
```

Render guidance, profiles or scripts straight from a plan, without merging anything:

```sh
swift run cnssi guidance --version 27.0 --platform macOS --level high --artifacts html,pdf,profiles --output /tmp/cnssi-high
```

Available artifacts: `markdown`, `markdownTree`, `html`, `pdf`, `profiles`, `ddm`, `scripts`, `manifest`, `xlsx`.

Convert a legacy bundle's baseline to the current format, for releases the mSCP checkout still supports:

```sh
swift run cnssi migrate builds/tahoe_cnssi-1253/cnssi-1253_high/baseline/cnssi-1253_high.yaml --version 26.0 --id cnssi-1253_high_macos_26.0                         # preview
swift run cnssi migrate builds/tahoe_cnssi-1253/cnssi-1253_high/baseline/cnssi-1253_high.yaml --version 26.0 --id cnssi-1253_high_macos_26.0 --output /tmp/tahoe-high  # writes a new folder
```

Rules the checkout no longer has are reported, not dropped silently.

------------------------------------------------------------------------------------------

## The CNSSI-1253 control table

The [December 22, 2022 CNSSI-1253](/data/cnssi-1253_2022.12.22_pdf/cnssi-1253_2022.12.22.pdf) ([original](https://www.cnss.gov/CNSS/openDoc.cfm?a=SZHyltj%2BEoyvvdQxXXWdzg%3D%3D&b=9C06944A56B509BC53F8266316807AFC1A109C22611F471958A471C18604E0FE0C556DAEB64DE53C957F786C80E60F5E)) is recorded in one canonical file, [`cnssi-1253_controls.csv`](/data/cnssi-1253_2022.12.22_csv/cnssi-1253_controls.csv). It has one row per NIST 800-53r5 control and one column per code, marked `x`, matching the layout of the PDF's tables:

```
800-53r5,CH,CM,CL,IH,IM,IL,AH,AM,AL
AC-1,x,x,x,x,x,x,x,x,x
AC-2,x,x,x,x,x,x,,,
```

The nine per-objective CSVs beside it use the [generate_mapping](https://github.com/usnistgov/macos_security/wiki/Generate-Mapping) format (`cnssi-1253_high,800-53r5` then `IH,AC-2` rows), so mSCP's own script can still read them. The tools refuse to run if the two disagree. To keep them in step:

```sh
swift run cnssi data split --write          # after editing cnssi-1253_controls.csv
swift run cnssi data consolidate --write    # create cnssi-1253_controls.csv from the nine CSVs
```

`data consolidate` only creates the canonical file; it refuses to overwrite an existing `cnssi-1253_controls.csv`. Once that file exists, edit it and run `data split`.

For a new CNSSI-1253 edition, transcribe the PDF's tables into a new `data/cnssi-1253_<date>_csv/cnssi-1253_controls.csv`, run `data split --write`, and pass `--data` to the commands.

------------------------------------------------------------------------------------------

## Building and testing

Requires Swift 6.2 or later and macOS 14 or later.

* **SwiftPM:** `swift run cnssi --help` lists every command. Run the tests with `swift test`. The integration tests run against the sibling `macos_security` checkout when it is present and never change it.
* **Xcode:** the [Xcode project](macos_security_cnssi.xcodeproj) has shared schemes for `cnssi`, `cnssi-baseline-generator` and `cnssi-merge`. They use the repository root as their working directory and build with ad-hoc signing, so no development team is needed.

The library code uses main-actor isolation by default; pure data types are `nonisolated`. The libraries are:

* `CNSSIWorkflow`: CNSSI policy, including codes and profiles, the control table, curation, planning, bundles, the `custom/` installation and upstream contributions.
* `CNSSICommands`: the command-line interface.

### Deprecated tools

`cnssi-baseline-generator` and `cnssi-merge` still accept their old arguments and print a deprecation warning:

* `generate --apply` now runs `cnssi plan --write`.
* `cnssi-merge` still edits upstream rule files directly. Like the original Python script, it reports overlays for rules the mSCP checkout doesn't have and skips them instead of stopping. Prefer `cnssi install` or `cnssi contribute`.

The original Python and Swift scripts remain in `scripts/` for historical reproduction.

------------------------------------------------------------------------------------------

## Project layout

* [builds](/builds/): baseline bundles per OS release. Folders from before 27.0 use the legacy layout (`baseline/`, no manifest) and older names, such as `tahoe_cnssi-1253`.
* [contributions](/contributions/): drafts for upstream discussion, such as the issue describing the cnssi-1253 baseline updates.
* [curation](/curation/): reviewed curation decisions per release.
* [data](/data/): the CNSSI-1253 PDFs, spreadsheets and control tables.
* [scripts](/scripts/): the pull request helper and historical scripts.
* [Sources](/Sources/) and [Tests](/Tests/): the Swift package.

mSCP receives three uniform baselines: `cnssi-1253_low`, `cnssi-1253_moderate` and `cnssi-1253_high`. Mixed categorizations can be planned and installed locally with `--profile`.
