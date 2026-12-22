#!/bin/zsh
# Adds references.cnss.cnssi-1253 to a rule repository as one commit per CNSSI-1253 code
# (CH, CM, CL, IH, IM, IL, AH, AM, AL) on the branch that is currently checked out there.
#
# Usage: scripts/contribute-references.sh [checkout] [version]
#        scripts/contribute-references.sh <checkout> <cnssi options>
# For platforms with different releases, name each one:
#        scripts/contribute-references.sh ../linux_security --platform ubuntu:24.04 --platform redhat:9
# Run it on a branch you created for the pull request, after the groundwork commit
# (schema, loader and template support for references.cnss.cnssi-1253).
# Nothing is pushed. Set CNSSI to a built cnssi binary to skip `swift run`.
set -euo pipefail

REPOSITORY=${1:-../macos_security}
if [[ ${2:-} == --* ]]; then OPTIONS=("${@:2}"); else OPTIONS=(--version "${2:-27.0}"); fi
CNSSI=(${=CNSSI:-swift run --scratch-path /tmp/cnssi-spm cnssi})

if ! git -C "$REPOSITORY" diff --quiet || ! git -C "$REPOSITORY" diff --cached --quiet; then
    echo "The checkout at $REPOSITORY has uncommitted changes; commit or stash them first." >&2
    exit 1
fi

for code in CH CM CL IH IM IL AH AM AL; do
    "${CNSSI[@]}" contribute references "${OPTIONS[@]}" --repository "$REPOSITORY" --code "$code" --apply
    git -C "$REPOSITORY" add --update
    if git -C "$REPOSITORY" diff --cached --quiet; then
        echo "No changes for $code"
    else
        git -C "$REPOSITORY" commit --quiet -m "refactor[rules] Added CNSSI-1253 $code references"
        echo "Committed $code"
    fi
done
