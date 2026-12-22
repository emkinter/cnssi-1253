# CNSSI-1253 Baselines for mSCP and Other Security Compliance Repositories

This project creates CNSSI-1253 baselines for the [macOS Security Compliance Project (mSCP)](https://github.com/usnistgov/macos_security) and prepares them for contribution upstream. It also works with [other repositories](#using-another-repository) whose rules use mSCP 2.0's format, such as the Linux Security Compliance Project's rewrite. The `cnssi` tool is built on the [ComplianceKit](https://github.com/emkinter/ComplianceKit) package and needs no Python.

**[CNSSI-1253 cross-reference](docs/cnssi-1253/README.md):** the NIST 800-53r5 controls each CNSSI-1253 code (CH … AL) selects, with every control linked to [Control Freak](https://controlfreak.risk-redux.io).

Clone [macos_security](https://github.com/usnistgov/macos_security), this repository and ComplianceKit (its `next` branch) into the same parent folder. ComplianceKit is a local package dependency, so the folder names must match:

```
Projects/
  ComplianceKit/
  macos_security/
  macos_security_cnssi/
```

For Linux baselines, add a [linux_security](#linux-security-compliance-project) checkout beside them.

Sections, from most to least common:

* [One-time setup](SETUP.md): a separate page, for a new Mac
* [Quick start](#quick-start): every command, in order
* [Creating CNSSI-1253 baselines for a new OS release](#creating-cnssi-1253-baselines-for-a-new-os-release)
* [Contributing to usnistgov/macos_security](#contributing-to-usnistgovmacos_security): overview and setup
  * [Contributing baseline tag fixes](#contributing-baseline-tag-fixes)
  * [Contributing CNSSI-1253 references](#contributing-cnssi-1253-references)
* [Using a baseline locally](#using-a-baseline-locally)
* [Using another repository](#using-another-repository): Linux and other platforms
  * [Linux Security Compliance Project](#linux-security-compliance-project)
* [The CNSSI-1253 control table](#the-cnssi-1253-control-table)
* [Building and testing](#building-and-testing)
* [Project layout](#project-layout)

Every command shows a preview first. Files change only with `--write`, `--apply` or `--output`; `install` and `contribute` previews start and end with a `PREVIEW: nothing in … is changed` line.

------------------------------------------------------------------------------------------

## Quick start

Every command, from creating the baselines to both pull requests, in the order you run them. Each block starts with the `cd` it needs. Replace `27.0` with the release you're working on and `<you>` with your GitHub username. The sections linked from each heading explain the steps and what to expect.

### A. One-time setup ([details](SETUP.md))

On a new Mac, follow [SETUP.md](SETUP.md) once: sign in to GitHub, clone the three repositories, set up mSCP's remotes and Python environment, and build `cnssi`.

### B. Create the baselines for a release ([details](#creating-cnssi-1253-baselines-for-a-new-os-release))

```sh
# Put the mSCP checkout on usnistgov's latest main
cd ~/Projects/macos_security
git switch main
git pull upstream main

# 1. Plan: preview only
cd ~/Projects/macos_security_cnssi
swift run cnssi plan --version 27.0 --platform macOS --platform iOS --platform visionOS

# 2. Curate: if the plan reports "curation required", record a decision for each conflict
open -e curation/cnssi-1253_27.0.json            # rerun step 1 until no curation is required

# 3. Write the bundles to builds/
swift run cnssi plan --version 27.0 --platform macOS --platform iOS --platform visionOS --write

# 4. Compare with the previous release
swift run cnssi history list
swift run cnssi history diff <older-id> <newer-id>
```

### C. Pull request 1: baseline tag fixes ([details](#contributing-baseline-tag-fixes))

```sh
# 1. Open the issue (recommended); note its number
cd ~/Projects/macos_security_cnssi
gh issue create --repo usnistgov/macos_security --title "cnssi-1253 baseline updates" \
    --body-file contributions/cnssi-1253-baseline-updates-issue.md

# 2. Branch from usnistgov's latest main
cd ~/Projects/macos_security
git status                                       # must be clean
git fetch upstream
git switch -c cnssi-1253-baseline-fixes upstream/main

# 3. Preview, and write the pull request description
cd ~/Projects/macos_security_cnssi
swift run cnssi contribute baseline --version 27.0 --report /tmp/baselines.md

# 4. Apply the tag fixes to the mSCP checkout
swift run cnssi contribute baseline --version 27.0 --apply

# 5. Review and commit
cd ~/Projects/macos_security
git status --short                               # only src/mscp/data/rules and src/mscp/data/baselines
git diff -- src/mscp/data/rules | grep '^[-+] ' | sort | uniq -c   # only cnssi-1253_<level> tag lines
git add src/mscp/data/rules src/mscp/data/baselines
git commit -m "fix(cnssi): correct cnssi-1253 rule tags and regenerate cnssi-1253 baselines"

# 6. Push and open the pull request (first add "Closes #<issue number>" to /tmp/baselines.md)
git push -u origin cnssi-1253-baseline-fixes
gh pr create --repo usnistgov/macos_security --base main --head <you>:cnssi-1253-baseline-fixes \
    --title "Correct cnssi-1253 rule tags and baselines" --body-file /tmp/baselines.md
```

### D. Pull request 2: CNSSI-1253 references ([details](#contributing-cnssi-1253-references))

```sh
# 1. Open the issue (recommended), and wait for agreement on the key name; note its number
cd ~/Projects/macos_security_cnssi
gh issue create --repo usnistgov/macos_security --title "Add CNSSI-1253 references to rules" \
    --body-file contributions/cnssi-1253-references-issue.md

# 2. Branch from usnistgov's latest main
cd ~/Projects/macos_security
git status                                       # must be clean
git fetch upstream
git switch -c cnssi-1253-references upstream/main

# 3. Write the setup commit by hand (see the table in step 3 of the details), then test and commit it
source .venv/bin/activate
python3 -m pytest
git add src/mscp/classes src/mscp/data/schema src/mscp/data/templates src/mscp/generate
git commit -m "feat(references): add the CNSS CNSSI-1253 reference key"

# 4. Preview, and write the pull request description
cd ~/Projects/macos_security_cnssi
swift run cnssi contribute references --version 27.0 --report /tmp/references.md

# 5. Add the references, one commit per code
scripts/contribute-references.sh ../macos_security 27.0
cd ~/Projects/macos_security
git log --oneline upstream/main..HEAD            # setup commit + up to nine reference commits

# 6. Check the rendering: each rule shows a CNSSI-1253 row
python3 mscp.py guidance baselines/macos/cnssi-1253_high_macos_27.0.yaml
deactivate

# 7. Push and open the pull request (first add "Closes #<issue number>" to /tmp/references.md)
git push -u origin cnssi-1253-references
gh pr create --repo usnistgov/macos_security --base main --head <you>:cnssi-1253-references \
    --title "Add CNSSI-1253 references to rules" --body-file /tmp/references.md
```

The two pull requests are independent and can be done in either order, one at a time.

------------------------------------------------------------------------------------------

## Creating CNSSI-1253 baselines for a new OS release

### 1. Plan

```sh
swift run cnssi plan --version 27.0 --platform macOS --platform iOS --platform visionOS
```

Each release is planned for low, moderate and high unless you narrow it with `--level`. A mixed categorization can be planned with `--profile c-high,i-moderate,a-low`. For every baseline, the preview shows:

* the number of rules and sections;
* the mapped controls with no rule, split into *policy and procedures* controls (`XX-1`, met by documentation) and technical controls *without a rule*;
* any **curation required**: selected rules that are variants of one setting, such as `auth_smartcard_certificate_trust_enforce_high` and `…_moderate`;
* anything to know **about this repository**, such as draft rules that were skipped or a missing schema. mSCP has none of these.

A matching rule supports a control; it does not by itself establish CNSSI compliance. Assess unmatched controls separately.

### 2. Curate

Record a decision for every reported conflict in `curation/cnssi-1253_<version>.json`, or `curation/cnssi-1253_<platform>_<version>.json` for one platform. The file is picked up automatically, and a platform's own file is used instead of the shared one:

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

Bundles go to `builds/<platform>_<version>_cnssi-1253/cnssi-1253_<level>/`, for example `builds/macos_27.0_cnssi-1253/cnssi-1253_high/` or `builds/ubuntu_24.04_cnssi-1253/cnssi-1253_high/`. Existing bundles are never overwritten. Each bundle contains:

* `baselines/<id>.yaml`: the baseline, checked against the repository's schema when it has one;
* `rules/<section>/<rule>.yaml`: partial rule overlays (CNSSI tag and codes);
* `coverage.json`: control-to-rule coverage, including the classification of each unmatched control;
* `manifest.json`: package version, repository revision, rule, schema and mapping hashes, exclusions. The repository path is relative, so bundles match on every machine;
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

| | [Baseline tag fixes](#contributing-baseline-tag-fixes) | [CNSSI-1253 references](#contributing-cnssi-1253-references) |
|---|---|---|
| **What it changes** | The `cnssi-1253_<level>` tags in rule files, and the `cnssi-1253_low`, `_moderate` and `_high` baseline files | Adds `references.cnss.cnssi-1253` with each rule's CNSSI-1253 codes to rule files |
| **Changes mSCP's code?** | No | Yes, one setup commit you write by hand |
| **Branch** | `cnssi-1253-baseline-fixes` | `cnssi-1253-references` |
| **Command** | `cnssi contribute baseline` | `cnssi contribute references` and `scripts/contribute-references.sh` |

They're independent: each gets its own branch from usnistgov's `main` and can be reviewed and merged in either order. Do them one at a time, finishing one branch before starting the other. The baseline tag fixes come first here because they need no change to mSCP's code.

Both start with the [checklist](#before-you-start) and [one-time setup](#one-time-setup-fork-and-remotes) below.

`cnssi contribute`:

* plans every platform with rules for the release (macOS, iOS and visionOS for 27.0) at all three levels by default, because rule files are shared by every platform (`--platform` and `--level` narrow it);
* changes only the CNSSI fields and keeps the files' formatting and comments;
* checks every edited file against the checkout's own schemas, when it has them;
* refuses to write files that changed after planning;
* never commits, pushes or opens a pull request. You do that with `git` and the [GitHub CLI](https://cli.github.com) (`gh`), as shown below.

### Before you start

**Where to run each command.** The commands below assume all three repositories are in `~/Projects`:

```
~/Projects/
  ComplianceKit/
  macos_security/          ← git, gh and mSCP commands run here
  macos_security_cnssi/    ← swift run cnssi and scripts/ run here
```

If yours are elsewhere, replace `~/Projects`. Every code block starts with the `cd` it needs. Run `cnssi` from the `macos_security_cnssi` folder itself, not a subfolder such as `scripts/`: it finds `data/`, `curation/` and `../macos_security` relative to the folder you run it from.

**Checklist.** Each item must be true before you create a pull request branch:

- [ ] You're signed in to GitHub: `gh auth status` shows your account. If not, run `gh auth login`.
- [ ] The release is curated: `curation/cnssi-1253_<version>.json` exists, and `swift run cnssi plan --version <version> --platform macOS --platform iOS --platform visionOS` reports no **curation required**. `contribute` refuses to run otherwise. See [Creating CNSSI-1253 baselines](#creating-cnssi-1253-baselines-for-a-new-os-release).
- [ ] The mSCP checkout has no uncommitted changes: `git status` in `~/Projects/macos_security` says `nothing to commit, working tree clean`.

The examples use version `27.0`; replace it with the release you're contributing.

### One-time setup: fork and remotes

You need a fork of usnistgov/macos_security on your GitHub account to push branches to. The commands below expect two remotes in `~/Projects/macos_security`:

* `upstream`: `https://github.com/usnistgov/macos_security.git`, where pull requests go;
* `origin`: your fork, `https://github.com/<you>/macos_security.git`, where you push branches.

Check what you have:

```sh
cd ~/Projects/macos_security
git remote -v
```

* **`origin` points to usnistgov** (a plain clone): run `gh repo fork --remote`. It creates your fork, renames usnistgov's remote to `upstream` and adds your fork as `origin`.
* **You already have both, under other names** (for example `NIST` and `<you>`): either rename them with `git remote rename NIST upstream` and `git remote rename <you> origin`, or substitute your names for `upstream` and `origin` in every command below.
* **No checkout yet:** from `~/Projects`, run `gh repo fork usnistgov/macos_security --clone`. It sets up both remotes.

Run `git remote -v` again and confirm `upstream` → usnistgov and `origin` → your fork.

For the references, which you check by rendering guidance before you push, also install mSCP's Python environment once, as described in mSCP's `install.md`:

```sh
cd ~/Projects/macos_security
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install --upgrade -r requirements-dev.txt
```

### After you open a pull request

* **The maintainers ask for changes:** switch to the pull request's branch (`git switch <branch>` in `~/Projects/macos_security`), make the changes, commit, and `git push`. The pull request updates itself.
* **A curation decision or the control table changes:** switch to the branch, make sure `git status` is clean, rerun the step that applies changes ([step 4](#step-4-apply-the-tag-fixes) of the baseline tag fixes, or [step 5](#step-5-add-the-references-as-one-commit-per-code) of the references), review, commit and push. Only the differences are written.
* **usnistgov's `main` moves on and GitHub reports a conflict:** on the branch, run `git fetch upstream` and `git rebase upstream/main`, then rerun the apply step if rule files conflicted, and `git push --force-with-lease`.

------------------------------------------------------------------------------------------

## Contributing baseline tag fixes

This pull request corrects the `cnssi-1253_low`, `cnssi-1253_moderate` and `cnssi-1253_high` tags on mSCP's rules so they match CNSSI-1253's control selections. It also regenerates the matching baseline files for macOS, iOS and visionOS. mSCP's code doesn't change, so you can do this one without the references.

Before you begin, complete the [checklist](#before-you-start) and the [one-time setup](#one-time-setup-fork-and-remotes).

The path:

1. [Open an issue](#step-1-open-an-issue-recommended) describing the fixes (recommended).
2. [Create a branch](#step-2-create-the-branch) in your mSCP checkout.
3. [Preview the fixes](#step-3-preview-and-write-the-pull-request-description) and write the pull request description.
4. [Apply the tag fixes](#step-4-apply-the-tag-fixes) to the rule and baseline files.
5. [Review and commit](#step-5-review-and-commit).
6. [Push and open the pull request](#step-6-push-and-open-the-pull-request).

### Step 1. Open an issue (recommended)

mSCP asks for contributions to be discussed in an issue first. [contributions/cnssi-1253-baseline-updates-issue.md](contributions/cnssi-1253-baseline-updates-issue.md) documents every change and its source. Check that its counts still match the preview in step 3, then:

```sh
cd ~/Projects/macos_security_cnssi
gh issue create --repo usnistgov/macos_security --title "cnssi-1253 baseline updates" \
    --body-file contributions/cnssi-1253-baseline-updates-issue.md
```

`gh` prints the issue's URL; note its number. If the maintainers ask you to target a development branch instead of `main`, use that branch wherever `main` appears in steps 2 and 6.

### Step 2. Create the branch

Create the branch from usnistgov's latest `main`:

```sh
cd ~/Projects/macos_security
git fetch upstream
git switch -c cnssi-1253-baseline-fixes upstream/main
```

Expected: `Switched to a new branch 'cnssi-1253-baseline-fixes'`. `cnssi` reads whatever branch is checked out, so stay on this branch until step 6.

### Step 3. Preview, and write the pull request description

Run the preview from this repository. It changes nothing in mSCP:

```sh
cd ~/Projects/macos_security_cnssi
swift run cnssi contribute baseline --version 27.0 --report /tmp/baselines.md
```

Expected: the output starts and ends with `PREVIEW: nothing in …/macos_security is changed.` In between, a summary per baseline is followed by the section between `===== Proposed changes, not yet made =====` and `===== End of proposed changes =====`, listing each rule whose tags change and each baseline that is regenerated. That section is also what `/tmp/baselines.md` contains. The last line is `With --apply, <n> files would be edited.` Nothing in mSCP has changed yet; `git status` there is still clean. If it says `Nothing to change` instead, usnistgov's `main` already matches the mapping and there is nothing to contribute. Add `--verbose` to list every unmatched control.

### Step 4. Apply the tag fixes

Run the same command with `--apply`. This edits the files in your mSCP checkout, on the branch from step 2:

```sh
cd ~/Projects/macos_security_cnssi
swift run cnssi contribute baseline --version 27.0 --apply
```

Expected: `Edited <n> files.`, with the same `<n>` as the preview. This changes two kinds of files:

* **Rule tags:** the `cnssi-1253_<level>` tags are set to match the curated mapping.
* **Baseline files:** `baselines/<platform>/cnssi-1253_<level>_<platform>_<version>.yaml` is regenerated from the tags with ComplianceKit's tag-based selection, the same way mSCP builds baselines. Only the `profile:` block is replaced; the title, description and authors are kept as they are.

It deliberately leaves two kinds of rules unchanged, and the report lists them:

* rules in the Inherent, Permanent, Not Applicable and Supplemental sections, which keep their existing tags;
* rules without NIST 800-53r5 references, which no mapping can evaluate.

### Step 5. Review and commit

In your mSCP checkout, check that only CNSSI tags and CNSSI baselines changed, then commit:

```sh
cd ~/Projects/macos_security
git status --short                                            # every path is under src/mscp/data/rules/ or src/mscp/data/baselines/
git diff --name-only -- src/mscp/data/baselines              # only cnssi-1253_* baseline files
git diff -- src/mscp/data/rules | grep '^[-+] ' | sort | uniq -c   # only "- cnssi-1253_<level>" tag lines
git add src/mscp/data/rules src/mscp/data/baselines
git commit -m "fix(cnssi): correct cnssi-1253 rule tags and regenerate cnssi-1253 baselines"
```

If anything other than CNSSI tags and CNSSI baselines changed, stop: discard the changes with `git restore .` and check that step 2 left you on a clean branch.

### Step 6. Push and open the pull request

If you opened an issue, first add `Closes #<issue number>` as the first line of `/tmp/baselines.md`. Replace `<you>` with your GitHub username:

```sh
cd ~/Projects/macos_security
git push -u origin cnssi-1253-baseline-fixes
gh pr create --repo usnistgov/macos_security --base main --head <you>:cnssi-1253-baseline-fixes \
    --title "Correct cnssi-1253 rule tags and baselines" --body-file /tmp/baselines.md
```

`gh` prints the pull request's URL. Open it and check that the **Files changed** tab shows only the files from step 5.

------------------------------------------------------------------------------------------

## Contributing CNSSI-1253 references

This pull request adds a new `references.cnss.cnssi-1253` key to mSCP's rules, listing the CNSSI-1253 codes that select each rule. Unlike the [baseline tag fixes](#contributing-baseline-tag-fixes), it needs a setup commit in mSCP's Python so the new key shows in guidance.

Before you begin, complete the [checklist](#before-you-start) and the [one-time setup](#one-time-setup-fork-and-remotes), including mSCP's Python environment.

The path:

1. [Open an issue](#step-1-open-an-issue-recommended-1) proposing the key (recommended).
2. [Create a branch](#step-2-create-the-branch-1) in your mSCP checkout.
3. [Write the setup commit](#step-3-write-and-commit-the-setup-commit) in mSCP's Python.
4. [Preview the references](#step-4-preview-and-write-the-pull-request-description) and write the pull request description.
5. [Add the references](#step-5-add-the-references-as-one-commit-per-code), one commit per code.
6. [Check the rendering](#step-6-check-the-rendering).
7. [Push and open the pull request](#step-7-push-and-open-the-pull-request).

Every rule a CNSSI-1253 mapping selects gets the codes of the objectives and levels that select it:

```yaml
references:
  cnss:
    cnssi-1253:
      - CH
      - IH
```

The codes are `CH`, `CM`, `CL` (confidentiality), `IH`, `IM`, `IL` (integrity) and `AH`, `AM`, `AL` (availability).

### Step 1. Open an issue (recommended)

Open an issue proposing the `cnss.cnssi-1253` key, and wait for the maintainers to agree to its name before writing the setup commit in step 3. Renaming it later means redoing steps 3–5.

[contributions/cnssi-1253-references-issue.md](contributions/cnssi-1253-references-issue.md) is a ready draft: it proposes the key, explains how the codes are derived, gives the scope and outlines the pull request. Before posting it:

* rerun the [step 4](#step-4-preview-and-write-the-pull-request-description) preview against usnistgov's latest `main` and update the counts and the revision in **Scope** if they changed;
* replace `#<baseline issue number>` with the number of the baseline updates issue, or remove that sentence if you haven't opened it.

```sh
cd ~/Projects/macos_security_cnssi
gh issue create --repo usnistgov/macos_security --title "Add CNSSI-1253 references to rules" \
    --body-file contributions/cnssi-1253-references-issue.md
```

`gh` prints the issue's URL; note its number for step 7.

### Step 2. Create the branch

Create the branch from usnistgov's latest `main`. If you just finished the baseline tag fixes, `git status` must be clean first.

```sh
cd ~/Projects/macos_security
git fetch upstream
git switch -c cnssi-1253-references upstream/main
```

### Step 3. Write and commit the setup commit

mSCP's schema already accepts unknown reference keys, so the rule files validate without it. But mSCP's Python would file `cnss` under custom references and never show it in guidance, documents or spreadsheets. The `hhs.hicp` reference is the closest model; add a `cnss.cnssi-1253` counterpart next to it in each file:

| File (under `src/mscp/`) | Change |
|---|---|
| `classes/references.py` | A `CnssReferences` model with a sorted `cnssi_1253: list[str] \| None` field, and `cnss: CnssReferences \| None = None` on `References`. |
| `classes/macsecurityrule.py` | A `cnss` branch in the reference-key loop, mapping the YAML key `cnssi-1253` to `cnssi_1253` as `nist_map` does for `800-53r5`. Check that `to_yaml` writes it back as `cnssi-1253`. |
| `data/schema/mscp_rule.json` | A `cnss` object with a `cnssi-1253` array of the nine codes, so the key is documented and checked. |
| `data/templates/documents/markdown/rule.md.jinja` | A **CNSSI-1253** row in both reference tables, shown when `"CNSSI-1253" in baseline.title \| upper or show_all_tags`. |
| `data/templates/documents/html/rule.html.jinja`, `data/templates/documents/typst/rule.typ.jinja` | The same row. |
| `generate/spreadsheet.py` | A `cnss_cnssi_1253` column: in the column list, the exported row, `simple_ref_map` and the import from a row. |
| `generate/guidance_support/excel.py` | `"cnss"` in the column order. |

Then run mSCP's tests and commit only the setup:

```sh
cd ~/Projects/macos_security
source .venv/bin/activate
python3 -m pytest                       # all tests pass
git status --short                      # only the files in the table above
git add src/mscp/classes src/mscp/data/schema src/mscp/data/templates src/mscp/generate
git commit -m "feat(references): add the CNSS CNSSI-1253 reference key"
```

### Step 4. Preview, and write the pull request description

Run the preview from this repository. It changes nothing in mSCP:

```sh
cd ~/Projects/macos_security_cnssi
swift run cnssi contribute references --version 27.0 --report /tmp/references.md
```

Expected: the output starts and ends with `PREVIEW: nothing in …/macos_security is changed.` The section between `===== Proposed changes, not yet made =====` and `===== End of proposed changes =====` lists the codes each rule would get, and is also what `/tmp/references.md` contains. The last line is `With --apply, <n> files would be edited.` Nothing in mSCP has changed yet.

### Step 5. Add the references as one commit per code

One commit per code keeps the diff reviewable:

```sh
cd ~/Projects/macos_security_cnssi
scripts/contribute-references.sh ../macos_security 27.0
```

Expected: `Committed CH`, `Committed CM` and so on for each of the nine codes (or `No changes for <code>`). Both arguments are optional and default to `../macos_security` and `27.0`. In place of the version you can give `cnssi` options, such as `--platform ubuntu:24.04 --platform redhat:9` for [another repository](#using-another-repository). Set `CNSSI` to a built `cnssi` binary to skip `swift run`. The script refuses to run if the checkout has uncommitted changes, and it never pushes. Without the script, `--code CH --apply` updates one code at a time, and `--apply` alone updates all nine; then commit yourself.

Check the branch's commits: the setup commit followed by up to nine `Added CNSSI-1253 <code> references` commits.

```sh
cd ~/Projects/macos_security
git log --oneline upstream/main..HEAD
git status --short                      # empty
```

### Step 6. Check the rendering

Generate guidance for a CNSSI baseline and open it: each rule's references table should show a **CNSSI-1253** row with its codes.

```sh
cd ~/Projects/macos_security
source .venv/bin/activate
python3 mscp.py guidance baselines/macos/cnssi-1253_high_macos_27.0.yaml
git status --short                      # still empty: generated guidance goes to the ignored build/ folder
```

### Step 7. Push and open the pull request

If you opened an issue, first add `Closes #<issue number>` as the first line of `/tmp/references.md`. Replace `<you>` with your GitHub username:

```sh
cd ~/Projects/macos_security
git push -u origin cnssi-1253-references
gh pr create --repo usnistgov/macos_security --base main --head <you>:cnssi-1253-references \
    --title "Add CNSSI-1253 references to rules" --body-file /tmp/references.md
```

`gh` prints the pull request's URL. Check its **Files changed** tab.

------------------------------------------------------------------------------------------

## Using a baseline locally

Install into the repository's `custom/` folder instead of editing upstream rules. All planned levels are combined, so each custom rule file carries every CNSSI tag at once:

```sh
swift run cnssi install --version 27.0 --platform macOS            # preview
swift run cnssi install --version 27.0 --platform macOS --apply    # writes ../macos_security/custom
```

Render guidance, profiles or scripts straight from a plan, without merging anything:

```sh
swift run cnssi guidance --version 27.0 --platform macOS --level high --artifacts html,pdf,profiles --output /tmp/cnssi-high
```

Available artifacts: `markdown`, `markdownTree`, `html`, `pdf`, `profiles`, `ddm`, `scripts`, `manifest`, `xlsx`. `profiles` and `ddm` apply only to Apple platforms. The guidance names the project that publishes the rules unless you add `--organization`.

Convert a legacy bundle's baseline to the current format, for releases the checkout still supports:

```sh
swift run cnssi migrate builds/tahoe_cnssi-1253/cnssi-1253_high/baseline/cnssi-1253_high.yaml --version 26.0 --id cnssi-1253_high_macos_26.0                         # preview
swift run cnssi migrate builds/tahoe_cnssi-1253/cnssi-1253_high/baseline/cnssi-1253_high.yaml --version 26.0 --id cnssi-1253_high_macos_26.0 --output /tmp/tahoe-high  # writes a new folder
```

Rules the checkout no longer has are reported, not dropped silently.

------------------------------------------------------------------------------------------

## Using another repository

Every command works with any checkout whose rules use the mSCP 2.0 format, whatever platforms they cover. Name the checkout with `--repository` (`--macos-security` still works) and each platform with its release:

```sh
swift run cnssi plan --repository ../linux_security --platform ubuntu:24.04 --platform redhat:9
swift run cnssi guidance --repository ../linux_security --platform ubuntu:24.04 --level high --artifacts html,scripts --output /tmp/ubuntu-high
swift run cnssi contribute references --repository ../linux_security --platform ubuntu:24.04 --platform redhat:9
```

* `--platform` takes the names the repository's rules use, such as `macOS`, `ubuntu` or `redhat` (`rhel` also works).
* `--version` sets the release of every `--platform` without its own. With only `--version`, `plan`, `install` and `guidance` use macOS if the repository has it, or else every platform with that release.
* For `contribute`, name every platform and release the repository publishes. Rule files are shared, so a rule keeps only the tags and codes that the planned platforms select.
* Baselines, schemas and metadata are optional. The plan says when there's no schema to check against.
* Draft rules in `drafts/3final` and `drafts/2working` are included. Drafts that can't be read, use a value they don't define or repeat another rule's ID are skipped and listed in the plan.

* Curation decisions for one platform go in `curation/cnssi-1253_<platform>_<version>.json`, such as `curation/cnssi-1253_ubuntu_24.04.json`.
* `scripts/contribute-references.sh <checkout> --platform …` makes one commit per code, as it does for mSCP.

### Linux Security Compliance Project

Use its `rewrite-drafts/stigs` branch. The rules on `main` have an older format (`os_specifics`), which is rejected with an explanation:

```sh
cd ~/Projects
git clone -b rewrite-drafts/stigs https://github.com/usnistgov/linux_security.git
```

If you already have a checkout, run `git fetch origin` and `git switch rewrite-drafts/stigs` in it.

As of December 22, 2026, every rule on that branch is a draft, and it has no baselines or schemas:

| Rules selected | High | Moderate | Low |
|---|---|---|---|
| Ubuntu 24.04 | 183 | 175 | 166 |
| Red Hat 9 | 49 | 49 | 49 |

* None of these baselines needs curation.
* Red Hat 9 has rules for auditing only so far, so most of its controls are listed *without a rule*.
* Four drafts are skipped until they're corrected in the branch: `audit_setxattr_extended_attributes_syscalls`, `auth_configure_sssd_for_mfa`, `auth_pkcs11_mapping` and `pwpolicy_enforce_min_lifetime`.
* Generated Linux scripts have been checked for syntax and dry-run on a Mac, but not run on a Linux system. Test them on a disposable system first.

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

### Cross-reference pages

The [CNSSI-1253 cross-reference](docs/cnssi-1253/README.md) is generated from the control table: one page per code ([CH](docs/cnssi-1253/CH.md) … [AL](docs/cnssi-1253/AL.md)) listing its 800-53r5 controls, an index with the full control matrix, and [`cnssi-1253-cross-reference.json`](docs/cnssi-1253/cnssi-1253-cross-reference.json) for tools. Every control links to its [Control Freak](https://controlfreak.risk-redux.io) page, such as `AC-2(1)` to `https://controlfreak.risk-redux.io/controls/AC-02(01)`. Regenerate them whenever the control table changes:

```sh
swift run cnssi data crossref            # preview: lists the pages that would change
swift run cnssi data crossref --write
```

Because each code has a stable address, ComplianceKit can link a rule's `references.cnss.cnssi-1253` codes with one template:

| ComplianceKit key | Address |
| --- | --- |
| `ReferenceLinks.reference.cnssi-1253` | `https://github.com/emkinter/macos_security_cnssi/blob/main/docs/cnssi-1253/{id}.md` |
| `ReferenceLinks.reference.800-53r5` | `https://controlfreak.risk-redux.io/controls/{paddedID}` (already shipped) |
| `ReferenceLinks.tag.cnssi-1253` | `https://github.com/emkinter/macos_security_cnssi/blob/main/docs/cnssi-1253/README.md` |

The addresses point at `main`, so they work once the pages are merged there. Pass `--base-url` to publish them elsewhere and `--output` to write them to another folder.

------------------------------------------------------------------------------------------

## Building and testing

Requires Swift 6.2 or later and macOS 14 or later.

* **SwiftPM:** `swift run cnssi --help` lists every command. Run the tests with `swift test`. The integration tests run against the sibling `macos_security` checkout when it is present and on any mSCP 2.0 branch, and never change it. The rest need no checkout, and include a small Linux-style repository.
* **Xcode:** the [Xcode project](macos_security_cnssi.xcodeproj) has shared schemes for `cnssi`, `cnssi-baseline-generator` and `cnssi-merge`. They use the repository root as their working directory and build with ad-hoc signing, so no development team is needed.

The library code uses main-actor isolation by default; pure data types are `nonisolated`. The libraries are:

* `CNSSIWorkflow`: CNSSI policy, including codes and profiles, the control table, curation, planning, bundles, the `custom/` installation and upstream contributions.
* `CNSSICommands`: the command-line interface.

### Deprecated tools

`cnssi-baseline-generator` and `cnssi-merge` still accept their old arguments and print a deprecation warning:

* `generate --apply` now runs `cnssi plan --write`.
* `cnssi-merge` still edits upstream rule files directly. Like the original Python script, it reports overlays for rules the checkout doesn't have and skips them instead of stopping. Prefer `cnssi install` or `cnssi contribute`.

The original Python and Swift scripts remain in `scripts/` for historical reproduction.

------------------------------------------------------------------------------------------

## Project layout

* [builds](/builds/): baseline bundles per platform and release. Folders from before 27.0 use the legacy layout (`baseline/`, no manifest) and older names, such as `tahoe_cnssi-1253`.
* [contributions](/contributions/): issue drafts for upstream discussion, one for the [baseline tag fixes](contributions/cnssi-1253-baseline-updates-issue.md) and one for the [CNSSI-1253 references](contributions/cnssi-1253-references-issue.md).
* [curation](/curation/): reviewed curation decisions per release, or per platform and release.
* [data](/data/): the CNSSI-1253 PDFs, spreadsheets and control tables.
* [docs/cnssi-1253](docs/cnssi-1253/README.md): the generated CNSSI-1253 cross-reference, linking codes to 800-53r5 controls on Control Freak.
* [scripts](/scripts/): the pull request helper and historical scripts.
* [Sources](/Sources/) and [Tests](/Tests/): the Swift package.
* [SETUP.md](SETUP.md): one-time setup on a new Mac.

mSCP receives three uniform baselines: `cnssi-1253_low`, `cnssi-1253_moderate` and `cnssi-1253_high`. Mixed categorizations can be planned and installed locally with `--profile`.
