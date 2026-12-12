#!/usr/bin/env bash
# Build unsigned IPA + macOS DMG, create annotated git tag, push branch & tag,
# and publish (or update) the GitHub Release with structured release notes.
#
# Usage:
#   bash scripts/publish-release.sh [--skip-build] [--version X.Y.Z]
#
# Prerequisites:
#   - Clean git working tree (commit code + project.yml + CHANGELOG*.md first)
#   - `gh` CLI authenticated to zxfccmm4

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

SKIP_BUILD=0
VERSION_ARG=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-build) SKIP_BUILD=1; shift ;;
        --version) VERSION_ARG="$2"; shift 2 ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done

read_project_setting() {
    awk -v k="$1:" '$1 == k { gsub(/"/, "", $2); print $2; exit }' "$ROOT_DIR/project.yml"
}

VERSION="${VERSION_ARG:-$(read_project_setting MARKETING_VERSION)}"
VERSION="${VERSION#v}"
TAG="v${VERSION}"
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Error: Working tree has uncommitted changes. Commit them before publishing ${TAG}." >&2
    git status --short >&2
    exit 1
fi

if [[ "$SKIP_BUILD" != "1" ]]; then
    VERSION_OVERRIDE="$VERSION" bash "$ROOT_DIR/scripts/build-release.sh" all
fi

IPA_PATH="$ROOT_DIR/dist/TailMesh-${TAG}.ipa"
DMG_PATH="$ROOT_DIR/dist/TailMesh-${TAG}-macOS.dmg"
SUMS_PATH="$ROOT_DIR/dist/SHA256SUMS.txt"

for f in "$IPA_PATH" "$DMG_PATH" "$SUMS_PATH"; do
    if [[ ! -f "$f" ]]; then
        echo "Error: Expected release asset missing: $f" >&2
        exit 1
    fi
done

NOTES_FILE="$(mktemp "${TMPDIR:-/tmp}/tailmesh-release-notes.XXXXXX.md")"
trap 'rm -f "$NOTES_FILE"' EXIT

python3 "$ROOT_DIR/scripts/extract-release-notes.py" \
    --version "$VERSION" \
    --repo "$REPO" \
    --dist-dir "$ROOT_DIR/dist" \
    --root "$ROOT_DIR" \
    --output "$NOTES_FILE"

if git rev-parse -q --verify "refs/tags/${TAG}" >/dev/null; then
    echo "Tag ${TAG} already exists locally; verifying it points to HEAD..."
    if [[ "$(git rev-list -n 1 "${TAG}")" != "$(git rev-parse HEAD)" ]]; then
        echo "Error: Existing tag ${TAG} does not point to HEAD. Bump MARKETING_VERSION first." >&2
        exit 1
    fi
else
    git tag -a "${TAG}" -F "$NOTES_FILE"
fi

git push origin main "${TAG}"

if gh release view "${TAG}" >/dev/null 2>&1; then
    gh release edit "${TAG}" \
        --title "TailMesh ${TAG}" \
        --notes-file "$NOTES_FILE" \
        --latest
    gh release upload "${TAG}" "$IPA_PATH" "$DMG_PATH" "$SUMS_PATH" --clobber
else
    gh release create "${TAG}" \
        "$IPA_PATH" "$DMG_PATH" "$SUMS_PATH" \
        --title "TailMesh ${TAG}" \
        --notes-file "$NOTES_FILE" \
        --verify-tag \
        --latest
fi

echo "Published GitHub Release: https://github.com/${REPO}/releases/tag/${TAG}"
