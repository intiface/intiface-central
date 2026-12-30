# Linux ARM64 & Flatpak Builds Plan (Steam Deck / Steam Machine / Steam Frame)

## Goal

Ship native Linux builds for both `x86_64` (Steam Deck, Steam Machine, desktop Linux) and `aarch64` (Steam Frame, ARM64 Linux) from Forgejo CI:

- **Phase 1 (this plan):** Produce both Debian 12 (`glibc 2.36`) `.zip` bundles and single-file `.flatpak` bundles for `linux-amd64` and `linux-arm64` in `.forgejo/workflows/platform-builds.yml`.
- **Phase 2 (later, once Steam store page is live):** Reuse the same Debian 12 (`glibc 2.36`) bundles for Steam Linux Runtime 3.0 (`sniper` and `sniper-arm64`) depots in `steam/app_build_2273160.vdf`, and validate `pressure-vessel` BlueZ D-Bus access on hardware.

## Verified Architecture Decisions

- **Two Linux targets total:** `linux-amd64` (`x86_64`) covers Steam Deck, Steam Machine, and desktop Linux; `linux-arm64` (`aarch64`) covers Steam Frame and ARM64 Linux. No separate Steam Deck/Machine build flavour.
- **Container baseline:** Run both Linux jobs in `container: image: node:24-bookworm` (multi-arch `amd64`/`arm64`, Debian 12 / `glibc 2.36`, Node 24 preinstalled for Forgejo Actions). This keeps `glibc` aligned with Steam Linux Runtime 3.0 (`sniper`) while remaining compatible with all modern Linux distros.
- **Unprivileged Flatpak bundling:** Assemble the `.flatpak` bundle without `flatpak-builder` / `bwrap` or `--privileged` by writing `metadata` directly, copying the Flutter release bundle + desktop entry + metainfo + icons into `files/`, and running:
  - `flatpak build-finish` (`--command=run_intiface_central`, `--share=ipc`, `--socket=wayland`, `--socket=fallback-x11`, `--device=dri`, `--share=network`, `--allow=bluetooth`, `--system-talk-name=org.bluez`, `--device=all`)
  - `flatpak build-export --disable-sandbox --arch=<x86_64|aarch64>`
  - `flatpak build-bundle --arch=<x86_64|aarch64> ... --runtime-repo=https://flathub.org/repo/flathub.flatpakrepo`
- **Flatpak runtime:** `org.gnome.Platform//48` (includes GTK 3).
- **ARM64 runner:** `house-pi` (`forgejo-runner-arm64`, 16GB RAM, NVMe, Debian 13 host running Docker) is already connected to `forgejo.buttplug.haus` with label `linux-arm64`. Cap `CARGO_BUILD_JOBS=3` on `linux-arm64` to keep sustained compile thermals comfortable on the Pi 5.

## Implementation Commits

### Commit 1: Fix Linux AppStream metadata and Sentry ARM64 symbol path
- `linux/com.nonpolynomial.intiface_central.metainfo.xml`:
  - Change `<component type="desktop">` to `<component type="desktop-application">`.
  - Fix `<developer id="com.nonpolyomial">` typo to `<developer id="com.nonpolynomial">`.
  - Add release entry matching current version in `pubspec.yaml` (`3.2.2`).
- `scripts/upload-sentry-symbols.sh`:
  - Update `linux)` case to check both `build/linux/x64/release/bundle` and `build/linux/arm64/release/bundle`.

### Commit 2: Add Flatpak single-file bundle packaging script
- `scripts/create-flatpak.sh` (executable):
  - Usage: `./scripts/create-flatpak.sh <x64|arm64> <version> [output-dir]`
  - Maps `x64 -> x86_64`, `arm64 -> aarch64`.
  - Copies `build/linux/<arch>/release/bundle/*` into `/app/lib/intiface-central/` (inside staging `files/lib/intiface-central/`).
  - Installs a launcher at `files/bin/run_intiface_central` that `exec`s `/app/lib/intiface-central/intiface_central "$@"`.
  - Installs:
    - `linux/com.nonpolynomial.intiface_central.desktop` -> `files/share/applications/com.nonpolynomial.intiface_central.desktop`
    - `linux/com.nonpolynomial.intiface_central.metainfo.xml` -> `files/share/metainfo/com.nonpolynomial.intiface_central.metainfo.xml`
    - `assets/icons/intiface_central_icon.png` -> `files/share/icons/hicolor/512x512/apps/com.nonpolynomial.intiface_central.png`
    - `assets/icons/intiface_central_icon.svg` -> `files/share/icons/hicolor/scalable/apps/com.nonpolynomial.intiface_central.svg`
  - Writes Flatpak `metadata` targeting `org.gnome.Platform/<flatpak_arch>/48` and `org.gnome.Sdk/<flatpak_arch>/48`.
  - Runs `flatpak build-finish`, `flatpak build-export --disable-sandbox`, and `flatpak build-bundle` producing `intiface-central-v<version>-linux-<flatpak_arch>.flatpak`.

### Commit 3: Update Forgejo CI for `linux-amd64` + `linux-arm64` Debian 12 and Flatpak artifacts
- `.forgejo/workflows/platform-builds.yml`:
  - Add `container: image: node:24-bookworm` to `linux-amd64` and install `flatpak` alongside existing apt packages.
  - Run `./scripts/create-flatpak.sh x64 "$BUILD_NAME"` and upload both the `.zip` and `.flatpak` in `linux-amd64-build`.
  - Add `linux-arm64` job (`runs-on: linux-arm64`, `container: image: node:24-bookworm`, `CARGO_BUILD_JOBS: "3"`) mirroring `linux-amd64` with `build/linux/arm64/release/bundle`, `arm64` zip naming, `./scripts/create-flatpak.sh arm64 "$BUILD_NAME"`, and uploading both `.zip` and `.flatpak` as `linux-arm64-build`.

## Verification
- Syntax-check all shell scripts (`bash -n scripts/upload-sentry-symbols.sh scripts/create-flatpak.sh`).
- Validate YAML syntax of `.forgejo/workflows/platform-builds.yml`.
- Validate XML well-formedness of `linux/com.nonpolynomial.intiface_central.metainfo.xml`.
- Trigger `workflow_dispatch` on Forgejo to verify both `linux-amd64` and `linux-arm64` succeed end-to-end and produce valid `.zip` and `.flatpak` artifacts.
- Smoke-test installing and launching the `.flatpak` on Steam Deck and Steam Frame (BLE discovery via BlueZ, Gamescope windowing, background WebSocket server while a game runs).
