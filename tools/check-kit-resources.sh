#!/bin/sh
# Check staged Kit resources against the actual source used by SwiftPM.
set -eu
fail() { printf 'Playback Kit resource or license: %s\n' "$*" >&2; exit 1; }

kit_module() {
    if [ -d "$1/Sources/ClipGlanceKit/Resources" ] && [ ! -d "$1/Sources/NextFramePlayerKit/Resources" ]; then
        printf '%s\n' ClipGlanceKit
    elif [ -d "$1/Sources/NextFramePlayerKit/Resources" ] && [ ! -d "$1/Sources/ClipGlanceKit/Resources" ]; then
        printf '%s\n' NextFramePlayerKit
    else
        fail 'expected exactly one Kit source module'
    fi
}

[ "$#" -eq 2 ] || { echo 'Usage: sh tools/check-kit-resources.sh KIT_SOURCE APP_RESOURCES' >&2; exit 2; }
if [ "$1" = --module ]; then kit_module "$2"; exit; fi
source=$1
resources=$2
module=$(kit_module "$source")
source_resources="$source/Sources/$module/Resources"
if [ "$module" = ClipGlanceKit ]; then
    bundle="$resources/ClipGlance_ClipGlanceKit.bundle"
    other_bundle="$resources/NextFramePlayer_NextFramePlayerKit.bundle"
    vendor_prefix=ClipGlance
else
    bundle="$resources/NextFramePlayer_NextFramePlayerKit.bundle"
    other_bundle="$resources/ClipGlance_ClipGlanceKit.bundle"
    vendor_prefix=NextFramePlayer
fi
[ ! -e "$other_bundle" ] || fail "unexpected resource bundle: $other_bundle"
kit_resources="$bundle/Contents/Resources"
[ -d "$kit_resources" ] || kit_resources="$bundle"

check_license() {
    [ -s "$1" ] && [ -s "$2" ] && cmp -s "$1" "$2" || fail "missing or changed: $2"
}

check_license "$source/LICENSE" "$resources/$module-LICENSE.txt"
check_license "$source/Vendor/MediaPlayback/LICENSE" "$resources/$vendor_prefix-MediaPlayback-LICENSE.txt"
check_license "$source_resources/Tabler/LICENSE.txt" "$kit_resources/Tabler/LICENSE.txt"

# The pinned native snapshot currently declares four localized catalogs. Follow
# the source resource directories so a verified two-language historical Kit or a
# future Kit adding a catalog does not require editing the host packager.
count=0
for locale in "$source_resources"/*.lproj; do
    [ -d "$locale" ] || continue
    name=${locale##*/}
    [ -s "$locale/Localizable.strings" ] || fail "missing source catalog: $name/Localizable.strings"
    [ -s "$kit_resources/$name/Localizable.strings" ] || fail "missing distributed catalog: $name/Localizable.strings"
    count=$((count + 1))
done
[ "$count" -gt 0 ] || fail 'no source localization catalogs found'
printf 'Verified %s Kit localization catalogs and three source licenses.\n' "$count"
