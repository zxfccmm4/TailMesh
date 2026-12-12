#!/usr/bin/env bash
# Build release artifacts for TailMesh:
#   - Unsigned iOS/iPadOS sideloadable IPA: dist/TailMesh-v<version>.ipa
#   - Universal macOS ad-hoc signed DMG:    dist/TailMesh-v<version>-macOS.dmg
#   - SHA-256 checksums:                    dist/SHA256SUMS.txt
#
# Usage:
#   bash scripts/build-release.sh [all|ios|mac]
#
# Environment overrides:
#   DEVELOPER_DIR      Path to Xcode Developer directory (auto-detected if unset)
#   VERSION_OVERRIDE   Override MARKETING_VERSION (default: from project.yml)
#   BUILD_NUMBER       Override CURRENT_PROJECT_VERSION (default: from project.yml)
#   OUTPUT_DIR         Output directory (default: ./dist)
#   SKIP_TESTS         Set to 1 to skip `swift test`

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:-all}"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT_DIR/dist}"
WORK_DIR="${WORK_DIR:-$ROOT_DIR/build/release-work}"

case "$TARGET" in
    all|ios|mac) ;;
    *)
        echo "Usage: bash $0 [all|ios|mac]" >&2
        exit 2
        ;;
esac

step() { printf '\n==> %s\n' "$*"; }

detect_developer_dir() {
    if [[ -n "${DEVELOPER_DIR:-}" && -d "$DEVELOPER_DIR" ]]; then
        export DEVELOPER_DIR
        return
    fi
    # Check active xcode-select first if it points to full Xcode.app
    local active
    active="$(xcode-select -p 2>/dev/null || true)"
    if [[ "$active" == *.app/Contents/Developer && -x "$active/usr/bin/xcodebuild" ]]; then
        export DEVELOPER_DIR="$active"
        return
    fi
    # Otherwise pick the newest installed Xcode 26+ / 27+ app
    local candidate
    candidate="$(
        ls -d /Applications/Xcode*.app 2>/dev/null \
            | sort -V \
            | tail -n 1
    )"
    if [[ -n "$candidate" && -d "$candidate/Contents/Developer" ]]; then
        export DEVELOPER_DIR="$candidate/Contents/Developer"
        return
    fi
    echo "Error: Could not locate a full Xcode installation. Set DEVELOPER_DIR explicitly." >&2
    exit 1
}

read_project_setting() {
    local key="$1"
    awk -v k="$key:" '$1 == k { gsub(/"/, "", $2); print $2; exit }' "$ROOT_DIR/project.yml"
}

detect_developer_dir
step "Using Xcode at: $DEVELOPER_DIR"
xcodebuild -version

VERSION="${VERSION_OVERRIDE:-$(read_project_setting MARKETING_VERSION)}"
BUILD_NUM="${BUILD_NUMBER:-$(read_project_setting CURRENT_PROJECT_VERSION)}"
if [[ -z "$VERSION" ]]; then
    echo "Error: Could not determine MARKETING_VERSION from project.yml." >&2
    exit 1
fi
if [[ -z "$BUILD_NUM" ]]; then
    BUILD_NUM="1"
fi
TAG="v${VERSION}"
step "Building TailMesh ${TAG} (build ${BUILD_NUM}) [target=${TARGET}]"

# Regenerate Xcode project when XcodeGen is available and project.yml is newer (or project missing)
if [[ ! -d "$ROOT_DIR/TailMesh.xcodeproj" ]] || [[ "$ROOT_DIR/project.yml" -nt "$ROOT_DIR/TailMesh.xcodeproj/project.pbxproj" ]]; then
    if command -v xcodegen >/dev/null 2>&1; then
        step "Regenerating TailMesh.xcodeproj via XcodeGen"
        (cd "$ROOT_DIR" && xcodegen generate)
    fi
fi

# Run HeadscaleKit unit tests unless skipped
if [[ "${SKIP_TESTS:-0}" != "1" ]]; then
    step "Running HeadscaleKit unit tests"
    swift test --package-path "$ROOT_DIR/Packages/HeadscaleKit"
fi

mkdir -p "$OUTPUT_DIR" "$WORK_DIR"
rm -rf "$WORK_DIR/ios" "$WORK_DIR/mac"

build_ios_ipa() {
    step "Archiving unsigned iOS Release build (TailMesh + TailMeshWidgets)"
    local archive_path="$WORK_DIR/ios/TailMesh-iOS.xcarchive"
    local log_file="$WORK_DIR/ios-build.log"
    mkdir -p "$WORK_DIR/ios"

    if ! xcodebuild archive \
        -project "$ROOT_DIR/TailMesh.xcodeproj" \
        -scheme TailMesh \
        -configuration Release \
        -destination 'generic/platform=iOS' \
        -archivePath "$archive_path" \
        -derivedDataPath "$WORK_DIR/dd-ios" \
        -clonedSourcePackagesDirPath "$WORK_DIR/spm-cache" \
        CODE_SIGNING_ALLOWED=NO \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGN_IDENTITY="" \
        AD_HOC_CODE_SIGNING_ALLOWED=NO \
        OTHER_SWIFT_FLAGS='$(inherited) -Xfrontend -solver-expression-time-threshold=60 -Xfrontend -solver-memory-threshold=1073741824' \
        MARKETING_VERSION="$VERSION" \
        CURRENT_PROJECT_VERSION="$BUILD_NUM" \
        >"$log_file" 2>&1; then
        echo "--- iOS archive errors ---" >&2
        grep -E '(^|[^A-Za-z])(error|fatal error):' "$log_file" | tail -n 30 >&2 || true
        echo "Full log: $log_file" >&2
        exit 1
    fi

    local app_src="$archive_path/Products/Applications/TailMesh.app"
    if [[ ! -d "$app_src" ]]; then
        echo "Error: TailMesh.app not found in archive at $app_src" >&2
        exit 1
    fi

    step "Packaging unsigned IPA"
    local stage="$WORK_DIR/ios/stage"
    local ipa_path="$OUTPUT_DIR/TailMesh-${TAG}.ipa"
    rm -rf "$stage" "$ipa_path"
    mkdir -p "$stage/Payload"
    ditto "$app_src" "$stage/Payload/TailMesh.app"

    # Strip any residual signatures/provisioning profiles so sideloaders sign cleanly
    find "$stage/Payload/TailMesh.app" -name '_CodeSignature' -type d -exec rm -rf {} + 2>/dev/null || true
    find "$stage/Payload/TailMesh.app" -name 'embedded.mobileprovision' -type f -delete 2>/dev/null || true

    (cd "$stage" && /usr/bin/zip -qry "$ipa_path" Payload)
    echo "Built IPA: $ipa_path ($(du -h "$ipa_path" | awk '{print $1}'))"
}

build_mac_dmg() {
    step "Archiving Universal macOS Release build (TailMesh + TailMeshWidgets)"
    local archive_path="$WORK_DIR/mac/TailMesh-macOS.xcarchive"
    local log_file="$WORK_DIR/mac-build.log"
    mkdir -p "$WORK_DIR/mac"

    if ! xcodebuild archive \
        -project "$ROOT_DIR/TailMesh.xcodeproj" \
        -scheme TailMesh \
        -configuration Release \
        -destination 'generic/platform=macOS' \
        -archivePath "$archive_path" \
        -derivedDataPath "$WORK_DIR/dd-mac" \
        -clonedSourcePackagesDirPath "$WORK_DIR/spm-cache" \
        ONLY_ACTIVE_ARCH=NO \
        CODE_SIGNING_ALLOWED=NO \
        CODE_SIGNING_REQUIRED=NO \
        CODE_SIGN_IDENTITY="" \
        OTHER_SWIFT_FLAGS='$(inherited) -Xfrontend -solver-expression-time-threshold=60 -Xfrontend -solver-memory-threshold=1073741824' \
        MARKETING_VERSION="$VERSION" \
        CURRENT_PROJECT_VERSION="$BUILD_NUM" \
        >"$log_file" 2>&1; then
        echo "--- macOS archive errors ---" >&2
        grep -E '(^|[^A-Za-z])(error|fatal error):' "$log_file" | tail -n 30 >&2 || true
        echo "Full log: $log_file" >&2
        exit 1
    fi

    local app_src="$archive_path/Products/Applications/TailMesh.app"
    if [[ ! -d "$app_src" ]]; then
        echo "Error: TailMesh.app not found in archive at $app_src" >&2
        exit 1
    fi

    step "Ad-hoc signing macOS app bundle (required for Apple Silicon launch)"
    local stage="$WORK_DIR/mac/dmg-stage"
    local app_dst="$stage/TailMesh.app"
    rm -rf "$stage"
    mkdir -p "$stage"
    ditto "$app_src" "$app_dst"

    # Sign nested bundles/extensions/frameworks depth-first, then the outer app bundle (ad-hoc, no Developer ID).
    find "$app_dst/Contents" -depth \( \
        -name '*.framework' -o -name '*.dylib' -o -name '*.appex' -o -name '*.xpc' -o -name '*.app' \
    \) -print0 | while IFS= read -r -d '' nested; do
        /usr/bin/codesign --force --sign - --timestamp=none "$nested"
    done
    /usr/bin/codesign --force --sign - --timestamp=none "$app_dst"
    /usr/bin/codesign --verify --deep --strict "$app_dst"

    step "Packaging macOS DMG"
    local dmg_path="$OUTPUT_DIR/TailMesh-${TAG}-macOS.dmg"
    rm -f "$dmg_path"
    ln -s /Applications "$stage/Applications"
    hdiutil create \
        -volname "TailMesh ${VERSION}" \
        -srcfolder "$stage" \
        -fs HFS+ \
        -format UDZO \
        -ov "$dmg_path" >/dev/null
    echo "Built DMG: $dmg_path ($(du -h "$dmg_path" | awk '{print $1}'))"
}

[[ "$TARGET" == "all" || "$TARGET" == "ios" ]] && build_ios_ipa
[[ "$TARGET" == "all" || "$TARGET" == "mac" ]] && build_mac_dmg

step "Generating SHA-256 checksums"
(
    cd "$OUTPUT_DIR"
    shasum -a 256 TailMesh-"${TAG}"*.ipa TailMesh-"${TAG}"*.dmg 2>/dev/null > SHA256SUMS.txt || true
    cat SHA256SUMS.txt
)

# Clean intermediate staging & xcarchive work dir (keep DerivedData package caches optional? clean full work dir so repo stays lean)
rm -rf "$WORK_DIR"

step "Release artifacts ready in $OUTPUT_DIR"
ls -lh "$OUTPUT_DIR"/TailMesh-"${TAG}"* "$OUTPUT_DIR/SHA256SUMS.txt" 2>/dev/null || true
