# Build Video Locator for macOS

Video Locator uses Swift, SQLite and AVFoundation for its library, manual tags and native playback. The Python tools in `Index/` support optional visual search. The app is available under the [MIT License](../LICENSE).

## Build the app

Use an Apple Silicon or Intel Mac with Xcode 26.3 or later and the macOS SDK. The app targets macOS 14 or later. Build natively on the target architecture. Optional visual search requires Apple Silicon.

```sh
git clone https://github.com/ixiehao/ClipLocate.git
cd ClipLocate
sh build-app.sh
```

The build creates and ad-hoc signs `dist/ClipLocate.app`. Open that app to use the library, preview and manual tagging. Run `VIDELOCATOR_RELEASE_REPOSITORY=ixiehao/ClipLocate sh build-app.sh` to configure the official GitHub update source.

The buildable source is on the default branch. The `v0.3.95` tag predates source publication and contains the release README. The original installer is the DMG attached to that release.

### Preview player: ClipGlanceKit

The shared player has been renamed [ClipGlanceKit](https://github.com/ixiehao/ClipGlance). The default build still uses the historical `NextFramePlayerKit` module pinned to the public native-only commit `7c4e52a5ce680edf7212adeb319c461e124d9bcc` in `Package.swift` and `Package.resolved`. This is the last shared Kit commit before the libmpv integration and includes the improved filmstrip sampling, layout, and pointer-position seeking. The first build resolves the package from GitHub; no separate checkout is needed. `ClipGlanceKit.lock.json` records this untagged snapshot on the `native` update channel. Publish the central Kit updater with support for both lock filenames before publishing the host transition. The scheduled check validates the exact pinned revision and compares it with the approved native baseline. A tagged native release is only offered as an upgrade when it contains the pinned snapshot in its source history.

```sh
swift package resolve
sh build-app.sh
```

Set `VIDEOLOCATOR_CLIPGLANCE_PATH` to an absolute checkout exporting the renamed `ClipGlanceKit` product while developing it, or use `VIDEOLOCATOR_NEXTFRAMEPLAYER_PATH` for a historical checkout exporting `NextFramePlayerKit`. The new override takes precedence when both are set. The dependency then resolves locally instead of from GitHub. To package that development build, also set `VIDEOLOCATOR_ALLOW_DEVELOPMENT_KIT=1`. The resulting app uses the version suffix `-dev`.

One Kit session is shared by the compact and expanded previews. The existing library, search, index verification, draft and mark submission still own their original data, and the timeline and marked thumbnails remain available. The 12/24/48 quick browse panel is hidden. The embedded filmstrip adds full/local time ranges, pointer-position seeking, hover previews and filtering of visible marks. A media file the session cannot open falls back to the original native and compatible-still paths. Marking checks the current source, confirmed transport and original database preconditions; no new database schema or bridge connection is needed. `build-app.sh` bundles the Kit resources and verifies the complete set of localized catalogs and all three MIT licenses against the resolved Kit source before signing. `sh tools/test-kit-resources.sh` exercises that packaging check independently, including missing catalogs and altered licenses.


## Package a DMG

Python 3.14 is used here as a build tool. Install the pinned packaging tools, then build and verify the disk image.

```sh
python3.14 -m venv .build/dmg-tools
.build/dmg-tools/bin/python3 -m pip install -r Resources/Installer/requirements.txt
sh build-app.sh
sh package-trial.sh
```

The architecture-specific DMG and its `.sha256` file are written under `dist/`. The [macOS workflow](../.github/workflows/macos.yml) verifies both architectures. On the default branch it also records the verified release files. The packaging script mounts the image to verify the Finder layout and the app signature. `PACKAGING_PYTHON` can point to a separate interpreter with the same packaging tools installed.

The packaging preflight is also available for an existing app with `sh tools/check-app.sh [APP_PATH]`. It checks the signature, component layout, executable architectures and minimum macOS version. Set `EXPECTED_ARCH` and `VIDELOCATOR_RELEASE_REPOSITORY` to check the intended build configuration.

## Run tests

`sh tools/check-project.sh` runs the native, Python index and website checks together, reporting each result and returning a nonzero status if any check fails. It creates the same synthetic media as CI using FFmpeg and ffprobe, and removes the temporary fixtures on exit. `sh tools/check-project.sh native`, `sh tools/check-project.sh index` and `sh tools/check-project.sh website` run the individual checks. Use `native --fixtures DIR` with an existing complete set of fixtures, or `native -- --filter LibraryLanguageTests` to select a Swift test suite. `PYTHON` selects the Python interpreter, and an existing `PYTHONPATH` can supply optional inference dependencies.

```sh
swift test --disable-sandbox
PYTHONPATH="$PWD/Index" python3.14 -B -m unittest discover -s Index/tests
python3 .github/scripts/check-website.py
```

Use synthetic or licensed media for playback tests. FFmpeg and these environment variables enable media-dependent tests. See the [Swift tests](../Tests/VideoLibraryTests) for the fixture expectations.

The `MediaPlayback` Swift target supplies wheel and trackpad input, timecode formatting, and native seeking. The shared Kit handles native preview seeking, while Video Locator handles compatible still-frame seeking. To check input routing, scroll over the video in both preview sizes, then scroll over the filmstrip and a marked thumbnail strip. Check that Option reduces the seek distance and that the marked thumbnails still scroll horizontally.

| Variable | Fixture |
| --- | --- |
| `VL_SCRUB_TEST_VIDEO` | H.264 MP4 of at least 20 seconds |
| `VL_COVER_TEST_VIDEO` | MP4 with distinct colors across its timeline |
| `VL_COMPATIBLE_SCRUB_TEST_VIDEO` | 24 fps WebM with distinct final frames |
| `VL_RELIABILITY_FIXTURES` | Folder with `02-h264.mkv`, `03-vp9.webm`, `transport.mkv` and `audio-tail.webm` |
| `VL_LONG_PREVIEW_FIXTURES` | Folder with `long-h264.mp4`, `long-h264.mkv` and `long-vp9.webm` |
| `VL_FORMAT_MATRIX_FIXTURES` | Sixteen codec/container samples generated with `sh tools/create-format-fixtures.sh FIXTURES/sample.mp4 MATRIX_DIR` |

The optional inference dependencies can be configured under **Models & Runtimes**. If validating the Python tests against that installed runtime, include its dependency directory alongside `Index` in `PYTHONPATH`. See [index and component documentation](../Index/README.md).

## Third-party components

- The shared MediaPlayback module uses the MIT License. [Included license](../Vendor/MediaPlayback/LICENSE)
- Tabler Icons Outline v3.57.0 uses the MIT License. [Included license](../Resources/Tabler/LICENSE.txt)
- The optional SigLIP 2 and Qwen model weights and inference dependencies are installed separately. Their sources and individual licenses are documented in the [visual search notice](../Resources/SemanticModel/NOTICE.md) and [action search notice](../Resources/ActionModel/NOTICE.md).
- FFmpeg and ffprobe are optional external executables. Installed runtime components retain their upstream license files.
