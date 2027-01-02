#!/bin/sh
# Isolated packaging regressions: actual staged resource checker, no Swift build.
set -eu
cd "$(dirname "$0")/.."
root=$(mktemp -d "${TMPDIR:-/tmp}/clip-locate-kit-resources.XXXXXX")
trap 'rm -rf "$root"' EXIT
for module in NextFramePlayerKit ClipGlanceKit; do
source="$root/$module/source"
source_resources="$source/Sources/$module/Resources"
resources="$root/$module/staged/Contents/Resources"
if [ "$module" = ClipGlanceKit ]; then
    bundle=ClipGlance_ClipGlanceKit.bundle
    other_bundle=NextFramePlayer_NextFramePlayerKit.bundle
    vendor_prefix=ClipGlance
else
    bundle=NextFramePlayer_NextFramePlayerKit.bundle
    other_bundle=ClipGlance_ClipGlanceKit.bundle
    vendor_prefix=NextFramePlayer
fi
kit_resources="$resources/$bundle/Contents/Resources"
mkdir -p "$source/Vendor/MediaPlayback" "$source_resources/Tabler" "$kit_resources/Tabler"
printf 'Kit license\n' > "$source/LICENSE"
printf 'Vendor license\n' > "$source/Vendor/MediaPlayback/LICENSE"
printf 'Tabler license\n' > "$source_resources/Tabler/LICENSE.txt"
cp "$source/LICENSE" "$resources/$module-LICENSE.txt"
cp "$source/Vendor/MediaPlayback/LICENSE" "$resources/$vendor_prefix-MediaPlayback-LICENSE.txt"
cp "$source_resources/Tabler/LICENSE.txt" "$kit_resources/Tabler/LICENSE.txt"

for name in en zh-Hans ja zh-Hant; do
    mkdir -p "$source_resources/$name.lproj" "$kit_resources/$name.lproj"
    printf '"key" = "%s";\n' "$name" > "$source_resources/$name.lproj/Localizable.strings"
    cp "$source_resources/$name.lproj/Localizable.strings" "$kit_resources/$name.lproj/Localizable.strings"
done
check() { sh tools/check-kit-resources.sh "$source" "$resources"; }
reject() {
    if check > "$root/rejected.log" 2>&1; then
        printf 'Expected rejection: %s\n' "$1" >&2
        exit 1
    fi
    grep -F "$1" "$root/rejected.log" >/dev/null
}
check
mkdir "$resources/$other_bundle"
reject "$other_bundle"
rmdir "$resources/$other_bundle"
for name in ja zh-Hant; do
    catalog="$name.lproj/Localizable.strings"
    mv "$kit_resources/$catalog" "$root/catalog"
    reject "$catalog"
    mv "$root/catalog" "$kit_resources/$catalog"
done
for file in "$resources/$module-LICENSE.txt" "$resources/$vendor_prefix-MediaPlayback-LICENSE.txt" "$kit_resources/Tabler/LICENSE.txt"; do
    cp "$file" "$root/license"
    printf 'modified\n' >> "$file"
    reject "$file"
    mv "$root/license" "$file"
done
# Older native Kit resources may have only en and zh-Hans catalogs.
for name in ja zh-Hant; do
    mv "$source_resources/$name.lproj" "$root/$module/source-$name"
    mv "$kit_resources/$name.lproj" "$root/$module/bundle-$name"
done
check
done
printf 'Kit packaging regressions passed.\n'
