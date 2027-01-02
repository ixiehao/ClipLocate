#!/bin/sh
# Shared local and CI test entry point.
set -eu
cd "$(dirname "$0")/.."

usage() {
    cat <<'HELP'
Usage: sh tools/check-project.sh [all|native|index|website]
       sh tools/check-project.sh native [--fixtures DIR] [-- SWIFT_TEST_OPTIONS]

all      Run every check and return failure if any check fails (default).
native   Generate temporary synthetic videos with FFmpeg and run Swift tests.
         --fixtures DIR reuses an existing complete fixture directory.
index    Run Python 3.14 tests; PYTHONPATH may include optional NumPy dependencies.
website  Verify the website and localized README assets with Python 3.
PYTHON can select the interpreter for the Python checks.
HELP
}

native() (
    sh tools/test-kit-resources.sh
    fixtures=''
    if [ "${1:-}" = --fixtures ]; then
        if [ "$#" -lt 2 ] || [ -z "$2" ]; then
            usage >&2
            exit 2
        fi
        fixtures=$2
        shift 2
    fi
    if [ "$#" -gt 0 ]; then
        if [ "$1" != -- ]; then
            usage >&2
            exit 2
        fi
        shift
    fi
    for tool in swift ffmpeg ffprobe; do
        if ! command -v "$tool" >/dev/null 2>&1; then
            printf 'Required for native media tests: %s\n' "$tool" >&2
            exit 1
        fi
    done
    if [ -z "$fixtures" ]; then
        fixtures=$(mktemp -d "${TMPDIR:-/tmp}/videolocator-fixtures.XXXXXX")
        trap 'rm -rf "$fixtures"' EXIT
        trap 'exit 130' INT
        trap 'exit 143' HUP TERM
        sh .github/scripts/macos-fixtures.sh "$fixtures"
    fi
    fixtures=$(cd "$fixtures" && pwd -P)
    for file in sample.mp4 02-h264.mkv 03-vp9.webm transport.mkv audio-tail.webm \
        long/long-h264.mp4 long/long-h264.mkv long/long-vp9.webm; do
        if [ ! -s "$fixtures/$file" ]; then
            printf 'Missing or empty media fixture: %s\n' "$fixtures/$file" >&2
            exit 1
        fi
    done
    export VL_SCRUB_TEST_VIDEO="$fixtures/sample.mp4"
    export VL_COVER_TEST_VIDEO="$fixtures/sample.mp4"
    export VL_COMPATIBLE_SCRUB_TEST_VIDEO="$fixtures/03-vp9.webm"
    export VL_RELIABILITY_FIXTURES="$fixtures"
    export VL_LONG_PREVIEW_FIXTURES="$fixtures/long"

    # Use the same project-local SwiftPM cache paths as build-app.sh.
    build="$PWD/.build"
    export CLANG_MODULE_CACHE_PATH="$build/ModuleCache"
    mkdir -p "$build/cache" "$build/config" "$build/security"
    swift test --disable-sandbox --cache-path "$build/cache" \
        --config-path "$build/config" --security-path "$build/security" "$@"
)

index() {
    PYTHONPATH="$PWD/Index${PYTHONPATH:+:$PYTHONPATH}" \
        "${PYTHON:-python3.14}" -B -m unittest discover -s Index/tests
}

website() {
    "${PYTHON:-python3}" -B .github/scripts/check-website.py
}

mode=${1:-all}
if [ "$#" -gt 0 ]; then shift; fi
if [ "$mode" != native ] && [ "$#" -ne 0 ]; then
    usage >&2
    exit 2
fi
case "$mode" in
    all)
        result=0
        for check in native index website; do
            printf '\n== %s ==\n' "$check"
            # Each check needs its own shell so set -e still applies inside it.
            if sh tools/check-project.sh "$check"; then
                printf 'PASS: %s\n' "$check"
            else
                printf 'FAIL: %s\n' "$check" >&2
                result=1
            fi
        done
        exit "$result"
        ;;
    native) native "$@" ;;
    index) index ;;
    website) website ;;
    -h|--help) usage ;;
    *) usage >&2; exit 2 ;;
esac
