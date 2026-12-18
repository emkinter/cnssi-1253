# Add CNSSI-1253 references to rules

## Summary

mSCP's `cnssi-1253_high`, `cnssi-1253_moderate` and `cnssi-1253_low` tags say which CNSSI baseline a rule belongs to, but not why. CNSSI-1253 selects controls separately for confidentiality, integrity and availability, and national security systems are often categorized differently for each, for example confidentiality high, integrity moderate and availability low. The tags can't express that.

I'd like to add a CNSSI-1253 reference to each rule, listing the objectives and levels that select it:

```yaml
references:
  cnss:
    cnssi-1253:
      - CH
      - IH
```

This issue proposes the key, describes how the values are derived, and outlines the pull request so the approach can be agreed first. It's separate from the cnssi-1253 baseline updates issue (#<baseline issue number>), which corrects the existing tags and baselines; either can be merged first.

## Proposed key

- **Path:** `references.cnss.cnssi-1253`, following mSCP's publisher → document pattern (`nist.800-53r5`, `disa.cmmc`, `hhs.hicp`). CNSS is the publisher and CNSSI-1253 the document.
- **Values:** one code per objective and level that selects the rule:

  | | High | Moderate | Low |
  |---|---|---|---|
  | Confidentiality | CH | CM | CL |
  | Integrity | IH | IM | IL |
  | Availability | AH | AM | AL |

- **One list for every release:** the codes are derived from `references.nist.800-53r5`, which isn't split by OS release, so the list isn't either.

## Source and method

- **Source:** CNSSI No. 1253, *Categorization and Control Selection for National Security Systems* (December 22, 2022). Its tables select NIST SP 800-53 Rev. 5 controls for each objective and impact level.
- **Rule:** a rule gets a code when at least one of its `references.nist.800-53r5` controls is selected for that objective and level.
- **Curation:** where two rule variants configure the same setting, each level keeps one variant, as proposed in the baseline updates issue. The references follow that choice, so `auth_smartcard_certificate_trust_enforce_high` gets only CH and IH, and `auth_smartcard_certificate_trust_enforce_moderate` gets CM, CL, IM and IL.

**Example:** `system_settings_firewall_enable`

| 800-53r5 | CH | CM | CL | IH | IM | IL | AH | AM | AL |
|---|---|---|---|---|---|---|---|---|---|
| AC-4 | ✓ | ✓ | | ✓ | ✓ | | | | |
| CM-7 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| CM-7(1) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| SC-7 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| SC-7(12) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| **Rule** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

The rule gets all nine codes, because SC-7(12) is selected for all three objectives at every level.

## Scope

Measured against usnistgov/macos_security `main` at `6be8866`, for macOS, iOS and visionOS 27.0.

**286 rules** get a CNSSI-1253 reference: 213 apply to macOS, 111 to iOS and 54 to visionOS (many apply to more than one).

| Rule folder | Rules |
|---|---|
| `os` | 159 |
| `system_settings` | 57 |
| `audit` | 26 |
| `icloud` | 19 |
| `pwpolicy` | 17 |
| `auth` | 8 |

| Code | Rules | Code | Rules | Code | Rules |
|---|---|---|---|---|---|
| CH | 253 | IH | 267 | AH | 32 |
| CM | 252 | IM | 266 | AM | 30 |
| CL | 250 | IL | 263 | AL | 30 |

Most rules share one of a few patterns:

| Codes | Rules |
|---|---|
| CH CM CL IH IM IL | 212 |
| IH IM IL | 25 |
| all nine | 24 |
| CH CM CL | 12 |
| AH AM AL | 6 |
| other combinations | 7 |

The seven others are the two smartcard variants above, `os_filevault_autologin_disable` (confidentiality and integrity at every level, plus AH), `os_secure_boot_verify` (IH, IM), and `pwpolicy_account_inactivity_enforce` and `pwpolicy_temporary_or_emergency_accounts_disable` (CH, CM, IH, IM).

**Left out:**

- **Fixed sections:** rules in the Inherent, Permanent, Not Applicable and Supplemental sections, which describe the platform rather than a configuration.
- **Rules without 800-53r5 references:** the 69 rules listed in the baseline updates issue have no `references.nist.800-53r5` entries, so there is nothing to derive codes from.

A matching rule supports a control; it does not by itself establish CNSSI-1253 compliance.

## Changes mSCP needs to support the key

mSCP's rule schema already accepts the new key, so the rule files validate as they are. But the loader files reference namespaces it doesn't know under custom references, so CNSSI-1253 would never appear in guidance, documents or spreadsheets. A setup change, modeled on the HHS (`hhs.hicp`) reference, would add:

| File (under `src/mscp/`) | Change |
|---|---|
| `classes/references.py` | A `CnssReferences` model with a sorted `cnssi_1253` list, and `cnss` on `References` |
| `classes/macsecurityrule.py` | Loading `cnss`, mapping the YAML key `cnssi-1253` to `cnssi_1253` the way `800-53r5` is mapped, and writing it back unchanged |
| `data/schema/mscp_rule.json` | A documented `cnss.cnssi-1253` array limited to the nine codes |
| `data/templates/documents/{markdown,html,typst}/` | A **CNSSI-1253** row in each rule's references table, shown for CNSSI baselines and with `show_all_tags` |
| `generate/spreadsheet.py`, `generate/guidance_support/excel.py` | A `cnss_cnssi_1253` column |

## Proposed pull request

One pull request, organized so each part can be reviewed on its own:

1. **Setup commit:** the support changes above, with tests.
2. **Nine reference commits:** one per code (CH, CM, CL, IH, IM, IL, AH, AM, AL), each adding only that code to the rules it applies to.

The rule changes only add lines: a `cnss:` block at the end of each rule's `references:`. No existing key, tag or formatting changes, and no baseline file changes. The values are generated from the CNSSI-1253 tables, so I can regenerate them whenever rules or their 800-53r5 references change.

## Questions for maintainers

1. Is `references.cnss.cnssi-1253` the right key, or would you prefer another name?
2. Should the setup change come as its own pull request before the references?
3. Is one commit per code helpful for review, or would you prefer a single commit for the rule changes?
