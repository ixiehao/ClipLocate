#!/bin/sh
# Read-only verification of an existing app, also run before DMG packaging.
set -eu
cd "$(dirname "$0")/.."

if [ "${1:-}" = --help ] || [ "${1:-}" = -h ]; then
    printf '%s\n' 'Usage: sh tools/check-app.sh [APP_PATH]' \
        'EXPECTED_ARCH and VIDELOCATOR_RELEASE_REPOSITORY optionally verify the expected build configuration.'
    exit 0
fi
if [ "$#" -gt 1 ]; then
    printf '%s\n' 'Usage: sh tools/check-app.sh [APP_PATH]' >&2
    exit 2
fi
app=${1:-dist/Video Locator.app}
contents="$app/Contents"
plist="$contents/Info.plist"

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

plist_value() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist"; }

architectures() {
    archs=$(lipo -archs "$1")
    case "$archs" in
        arm64|x86_64) printf '%s\n' "$archs" ;;
        'arm64 x86_64'|'x86_64 arm64') printf '%s\n' 'arm64 x86_64' ;;
        *) fail "Unsupported architecture in $1: $archs" ;;
    esac
}

[ -f "$contents/Resources/component-catalog.json" ] || fail 'Missing component catalog.'
for directory in Model PythonRuntime Python; do
    [ ! -e "$contents/Resources/$directory" ] || fail "Unexpected bundled component: $directory"
done
codesign --verify --deep --strict "$app"
[ "$(plist_value LSMinimumSystemVersion)" = 14.0 ] || fail 'Unexpected minimum macOS version in Info.plist.'
if [ "${VIDELOCATOR_RELEASE_REPOSITORY+x}" = x ]; then
    repository=$(plist_value VideoLocatorReleaseRepository)
    [ "$repository" = "$VIDELOCATOR_RELEASE_REPOSITORY" ] || \
        fail 'Unexpected GitHub release repository in Info.plist.'
fi
archs=$(architectures "$contents/MacOS/VideoLibrary")
if [ -n "${EXPECTED_ARCH:-}" ]; then
    [ "$archs" = "$EXPECTED_ARCH" ] || fail "Expected $EXPECTED_ARCH, found $archs."
fi
for executable in VideoLibrary VisualWorker; do
    binary="$contents/MacOS/$executable"
    [ "$(architectures "$binary")" = "$archs" ] || fail "Architecture mismatch: $executable"
    for arch in $archs; do
        xcrun vtool -arch "$arch" -show-build "$binary" | grep -Eq 'minos[[:space:]]+14\.0$' || \
            fail "Unexpected minimum macOS version in $executable ($arch)."
    done
done
version=$(plist_value CFBundleShortVersionString)
printf 'Verified %s (%s, macOS 14.0): %s\n' "$version" "$archs" "$app"
