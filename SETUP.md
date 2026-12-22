# One-time setup

Do this once per Mac before following the [Quick start](README.md#quick-start). Replace `<you>` with your GitHub username wherever it appears.

## What you need

* [Git](https://git-scm.com)
* Swift 6.2 or later, from Xcode or the command line tools
* Python 3
* The [GitHub CLI](https://cli.github.com) (`gh`)

## 1. Sign in to GitHub

```sh
gh auth login
gh auth status                                   # shows your account
```

## 2. Clone the three repositories side by side

ComplianceKit is a local package dependency, so the three folders must sit in the same parent folder with these names. The `cnssi` tool and the ComplianceKit version it needs are on the `next` branch of both.

```sh
mkdir -p ~/Projects && cd ~/Projects
git clone -b next https://github.com/emkinter/ComplianceKit.git
git clone -b next https://github.com/emkinter/macos_security_cnssi.git
gh repo fork usnistgov/macos_security --clone    # your fork as origin, usnistgov as upstream
```

If you already have an mSCP checkout, skip the `gh repo fork` line and follow [One-time setup: fork and remotes](README.md#one-time-setup-fork-and-remotes) instead.

To make Linux baselines too, also clone the Linux Security Compliance Project's rewrite branch. Its `main` branch has an older rule format that `cnssi` can't use:

```sh
git clone -b rewrite-drafts/stigs https://github.com/usnistgov/linux_security.git
```

## 3. Check the mSCP remotes

```sh
cd ~/Projects/macos_security
git remote -v                                    # upstream → usnistgov, origin → your fork
```

## 4. Install mSCP's Python environment

Needed only to check how the CNSSI-1253 references render, before you open the references pull request.

```sh
cd ~/Projects/macos_security
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install --upgrade -r requirements-dev.txt
deactivate
```

## 5. Build and test cnssi

```sh
cd ~/Projects/macos_security_cnssi
swift build
swift test
```

The integration tests run against `~/Projects/macos_security` on any mSCP 2.0 branch and never change it. On an older branch, they are skipped. The other tests need no checkout.

Next: [create the baselines for a release](README.md#b-create-the-baselines-for-a-release-details), or for Linux, see [Using another repository](README.md#using-another-repository).
