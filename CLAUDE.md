# Notes for Claude

SuperAwesomeMagicalLinux is a bootc image (Fedora 45 via `ghcr.io/ublue-os/base-main`) with
Caelestia's Quickshell shell on Hyprland. The README explains the layout; this is what to know
when changing it.

## Design

Match the owner's apps (SuperAwesomeMagicalWeather, SuperAwesomeMagicalMusic, Cockpit-Manager):
Lexend for all text, Material 3, the shared slate neutrals (`#0B1220` dark / `#F5F7FB` light), soft
rounded corners.

The SuperAwesomeMagical colours are the aurora's, purple and green (the owner's choice for the whole
ecosystem from November 2026 on): primary `#CFBDFF` dark / `#5B3FD1` light (Music's violet),
secondary `#6EF2B0` / `#0B7A4F`, tertiary the original blue `#8DB4FF` / `#2563EB`. That original
blue scheme stays available as "Clear Sky". The values live in `tools/schemes.py`; regenerate the
scheme files from it rather than editing them by hand. The sign-in theme
(`system_files/usr/share/sddm/themes/superawesomemagical/Main.qml` and its `theme.conf`) repeats the
dark tokens.

The desktop is ours, not stock Caelestia: nothing a person sees (text, notifications, logos, app
names) should say Caelestia, and the novelties are gone (no bongo cat, kurukuru or dino). Headings,
names and buttons are Lexend Bold or DemiBold; body text Medium. The SuperAwesomeMagical mark (twin
sparkles: a big four-point one fading from purple into green, a small green one beside it, in a 128
design; the owner's pick) is drawn in `shell/components/Logo.qml` (`AnimatedLogo.qml` animates it),
the hicolor `superawesomemagical.svg` and `build_files/plymouth.py`; change them together, then
redraw fastfetch's copy with `tools/fastfetch-logo.py`. Internal names (the `caelestia` command, `~/.config/caelestia`, QML module names)
stay, since renaming them buys nothing and breaks people's settings.

The default wallpaper is a public-domain NPS photo (credits beside it); keep any new bundled image
public domain or CC0/CC BY and credited in `CREDITS.md`.

## Pins and how to bump them

- The shell is source in `shell/` (our fork); `shell/UPSTREAM.md` says how to take in an upstream
  release. Quickshell, M3Shapes, libcava: top of `build_files/deps.sh` (take Quickshell's and
  M3Shapes' revisions from the upstream shell release's `flake.lock`). The CLI: top of
  `build_files/shell.sh`, which also patches it (Lexend pickers, our name on notifications, no
  dotfiles install/update); like the dotfiles patches, they fail loudly if they stop matching.
- Caelestia dotfiles (Hyprland config): `DOTS_REV` in `build_files/build.sh`, matched to the
  Hyprland version the `lionheartp/Hyprland` COPR ships (its 0.57 takes Lua configs, and the Lua
  API still moves; `check-image` runs Hyprland's own config check, so a mismatch fails CI). `build.sh` patches a few lines of the dotfiles and fails loudly if they
  no longer match; fix the patch list rather than loosening it.
- The family's apps (SuperAwesomeMagical Browser in place of Fedora's Firefox, the Music and
  Email desktop apps, SuperAwesomeMagicalOrchestrator's agent): not pinned on purpose. They're the
  owner's own releases, and the browser's carry Ladybird's security fixes (it follows Ladybird's releases). CI looks up each one's
  newest release (`build_files/newest-release.sh`, which reads where `releases/latest/download/`
  redirects: the sandbox's proxy blocks the release pages), passes it as
  `BROWSER_TAG`/`MUSIC_TAG`/`EMAIL_TAG`/`ORCHESTRATOR_TAG` and labels the image with it
  (`io.github.603madison.superawesomemagical<app>`); `follow-apps.yml` rebuilds when one is behind.
  Both workflows list the apps as `name=repository`, since the Orchestrator's repository is
  `SAM-DeviceOrchestrator` and its .rpm `SuperAwesomeMagicalOrchestrator-Linux-<tag>-x86_64.rpm`.
  `build.sh` checks each .rpm against its release's SHA256SUMS where there is one. Email and the
  Orchestrator's agent are left out while no release of theirs can be seen (a repository that's
  still private looks the same as one with no release: 404), and come in by themselves once one
  can; `check-image` and Settings both cope with the agent not being there. Music and Email are
  built on Ubuntu 24.04 and link OpenSSL 3, so the image carries Fedora's `openssl3-libs` (Fedora
  45's own is OpenSSL 4); the agent links only glibc.
- Hyprland itself: `HYPRLAND_VERSION` in the `Containerfile`, used by `build.sh` and by the title
  bars plugin's stage (`build_files/titlebars/build.sh`), since a plugin only loads into the Hyprland it
  was built against (`check-image` compares them). Bump it with `DOTS_REV`, and `PLUGINS_REV` in
  `titlebars/build.sh` to the hyprland-plugins commit the COPR builds for that version.
- Fonts: revisions and SHA-256s at the top of `build.sh`.
- Fedora version: `FEDORA_VERSION` in the workflow, `Containerfile` and `Justfile`.

## Windows

A normal floating desktop (`system_files/usr/share/superawesomemagical/hypr/desktop.lua`, loaded
after Caelestia's config): windows float, centred; title bars come from our build of hyprbars
(`build_files/titlebars/build.sh`), patched to put a bar only on windows that asked for server-side
decorations (GTK apps draw their own and never ask) and to turn apps' own minimize requests into
Hyprland's minimize event, which `desktop.lua` handles by moving the window to
`special:minimized`. The shell's taskbar (`shell/modules/bar/components/Windows.qml`) restores it.
Snapping (Aero Snap: edges, top, corners, restore on drag-away, `hl.plugin.hyprbars.snap()` for
the keys) is `build_files/titlebars/snap.cpp`, compiled into the same plugin; it announces the zone
under the pointer as the IPC event `samsnap>>x,y,w,h` (empty to hide), which the shell's
`modules/snap/SnapPreview.qml` draws. `tools/shell-preview/fake_hypr.py emit` fakes such events.
Plugin settings must sit inside `if hl.plugin.hyprbars then`: plugins load after the first read of
the config (and `--verify-config` never loads them), so they'd be unknown keys there. Hyprland
can't run in the sandbox (no GPU), so the title bars can't be screenshotted here; the taskbar can
(`FAKE_WINDOWS=1` with the shell preview).

## Settings

The Settings window is `shell/modules/nexus`. `PageRegistry.qml` lists the pages (with the setting
names and keywords search looks through) and `PageCompRegistry.qml` their contents, in the same
order: add a page to both. Search is in `navpane/NavLocations.qml`.

What belongs to the desktop rather than the shell (displays, mouse/touchpad/keyboard, night light,
light/dark by the time of day, time zone, pointer size) goes through `shell/services/DesktopSettings.qml`:
it keeps `~/.config/caelestia/desktop.json`, applies Hyprland options and monitor rules live with
`hyprctl eval`, and writes them to `~/.config/caelestia/hypr-settings.lua`, which `hyprland.lua`
loads before `hypr-user.lua`. Hyprland's Lua config spells option names with underscores where
hyprlang has hyphens (`tap_to_click`, not `tap-to-click`; `hyprctl descriptions` still reports the
hyphens). `check-image` runs Hyprland's config check over a sample of everything Settings can write
and fails if `InputPage.qml` uses an option the sample lacks, so add new ones there. Night light is
`hyprsunset`, run by DesktopSettings while it's on. The clock is chrony (patched in `build.sh`), and
a polkit rule (`50-superawesomemagical-time.rules`) lets administrators set the time zone and network
time without a password.

## One sign-in, and your devices (SuperAwesomeMagicalOrchestrator)

The agent (`sam-orchestrator`, from SAM-DeviceOrchestrator's release; that repository's
`docs/PROTOCOL.md` and `linux/README.md` are the contract) is a user service the session bus starts
when asked, `app.superawesomemagical.Orchestrator`. Its package's XDG autostart entry isn't run by a
plain Hyprland session, so `start-shell` runs `sam-orchestrator autostart` (nothing unless someone's
signed in). Music's and Email's desktop apps ask it for their sign-in tickets by themselves.

The shell's side is `shell/services/Orchestrator.qml`. Quickshell can't call D-Bus methods, so it
runs `sam-orchestrator … --json` (always as an argument list, with `--` before a device id or an
address: those come from other devices and the server). Whether the agent is running comes from
the bus's own `NameOwnerChanged` (`gdbus monitor --dest org.freedesktop.DBus`), and its
`Changed`/`ActivitiesChanged` signals from a second `gdbus monitor` on the agent's connection
(`:1.42`), never on its name: `gdbus monitor --dest <a name>` starts the service. It only asks the
agent anything while the agent is already running or a Settings page holds `Orchestrator.refs`, so
the agent isn't started for people who don't use it. Addresses from outside (a carry-on's, an app's)
open only through `Orchestrator.open`, which keeps the agent's own rule: http(s) or one of the
family's schemes. Settings: the sign-in (server address, pairing code, sign out) is a section of
Your account (`AccountPage.qml`); devices, carry on, the family's apps and the sharing toggles are
Your devices (`YourDevicesPage.qml`, page id `yourdevices`; `devices` is Bluetooth's). The quick
settings panel shows a Devices card (`modules/utilities/cards/Devices.qml`) to people who are signed
in and have another device. The agent's command has no rename or remove for a device, so Settings
has none either; that's done on the orchestrator's web page.

## Updates

Installed systems follow `ghcr.io/603madison/superawesomemagicallinux:latest`. The base already
downloads and stages a new image nightly (`rpm-ostreed-automatic.timer`, policy `stage`) and updates
Flatpaks; ours adds `superawesomemagical-update` (update now) and a user timer that notifies when an
update is staged (`update-notify`), plus the About page's button. `check-image` checks they're all
wired up. The boot splash lives in the initramfs, which `build.sh` regenerates with dracut.

## Per-user files

Nothing in the image writes into home folders except `user-setup` and `start-shell` in
`system_files/usr/libexec/superawesomemagical/`, and those only create files that are missing.
System-wide defaults go in `/usr` or `/etc` (dconf, fontconfig, `/etc/xdg`), so they update with
the image; keep it that way.

## Checks before pushing

```sh
just build && just check
```

`check-image` (`system_files/usr/libexec/superawesomemagical/check-image`) is also what CI runs:
programs present, every compiled file's libraries resolve, every QML module the shell imports is
installed, fonts resolve, patches applied, branding. Add a check when adding something the desktop
depends on.

After pushing, follow the whole chain through: "Build image" (build, check, publish), then "Build
installer ISO", which runs by itself after every publish and checks the ISO is a bootable EFI
installer of sensible size. The procedure isn't done until both are green. Changes to
`disk_config/iso.toml` or the ISO workflow can be tried with that workflow's *Run workflow* button
(it uses the last published image). The sandbox hasn't the disk for a local ISO; `just iso` builds
one on a real machine.

The installer's look is `disk_config/installer/branding.py`: the ISO workflow makes a `product.img`
from it (Anaconda's boot scripts lay `images/product.img` over the installer before it starts) and
adds it with lorax's `mkksiso --skip-mkefiboot`, keeping the unbranded ISO if the boot records come
out different. The product name already comes from os-release. The disc label is still
bootc-image-builder's `Fedora-S-dvd-x86_64-45`: `mkksiso -V` would change it, but that rebuilds the
EFI boot image (a loop mount, not possible in the sandbox) and can't be tried without booting it.

The installer must make people create an account (there's no first-run wizard to do it later):
never put `rootpw` (even `--lock`) in `disk_config/iso.toml`, since the installer then treats an
admin as already set up and lets the account screens be skipped. The ISO workflow refuses it.

## Building in a Claude cloud sandbox

- Start Docker yourself: `dockerd > /tmp/dockerd.log 2>&1 &`.
- Network goes through a TLS-intercepting proxy, so make a local base that trusts its CA and pass
  the proxy through:
  ```sh
  printf 'FROM ghcr.io/ublue-os/base-main:45\nCOPY ca.crt /etc/pki/ca-trust/source/anchors/\nRUN update-ca-trust\n' > /tmp/b/Containerfile
  cp /root/.ccr/ca-bundle.crt /tmp/b/ca.crt && docker build -t localhost/base-main-ccr:45 /tmp/b
  docker build --network host --build-arg BASE_IMAGE=localhost/base-main-ccr \
    --build-arg https_proxy=$HTTPS_PROXY -t localhost/superawesomemagicallinux .
  docker run --rm localhost/superawesomemagicallinux /usr/libexec/superawesomemagical/check-image
  ```
- There's no KVM or GPU, so the desktop itself can't be run. What can be verified:
  `check-image`; `bootc container lint`; Hyprland's own config check, as a non-root user after
  `user-setup` (`useradd -m t; su - t -c "/usr/libexec/superawesomemagical/user-setup;
  XDG_RUNTIME_DIR=/tmp Hyprland --verify-config --config /usr/share/superawesomemagical/hypr/hyprland.lua"`);
  the sign-in screen rendered offscreen (`tools/signin-preview.qml`, see `just signin-preview`;
  Fedora's Qt logs to the journal unless `QT_FORCE_STDERR_LOGGING=1`); and the shell itself,
  screenshotted under headless sway with lavapipe and a fake Hyprland IPC:
  ```sh
  docker run --rm --network host -e https_proxy=$HTTPS_PROXY -e SHOTS="dash:drawers toggle dashboard;lock:lock lock" \
    -v $PWD/tools/shell-preview:/preview:ro -v $PWD/shell:/etc/xdg/quickshell/caelestia:ro \
    -v /tmp/shots:/out localhost/superawesomemagicallinux bash /preview/run.sh
  ```
  Mounting `shell/` shows QML edits without a rebuild; C++ (config defaults) needs one.
  Settings opens on a page with `nexus openPage <id>`; as a shot it needs the `!` form and the
  window before it closed (`run.sh`'s header has the line). `-e FAKE_ORCHESTRATOR=signed-out`
  (or `signing-in`, `failed`, `signed-in`) swaps the Orchestrator's agent for
  `tools/shell-preview/fake-sam-orchestrator`, which answers with canned devices, apps and a
  carry-on shaped as the real agent's; keep it in step with the agent's JSON.
- The image is ~12 GB unpacked on a ~10 GB base and the sandbox's disk allowance is ~30 GB: delete
  old images and run `docker builder prune -f` between builds, and keep the stage 1 cache.

## QML gotchas met so far

- Property names starting with `on` + a capital are read as signal handlers, so Material's
  `onSurface`-style token names can't be QML properties (the sign-in theme calls them `ink`).
- Hidden or zero-size `ListView`s don't create delegates; use a `Repeater` to read model rows.
- `Variants` keys its instances by value and can't take JS objects as model entries; give it
  strings (and look the rest up), or use a `Repeater`. It doesn't give delegates an `index`.
- A settings page (`PageBase`) takes only visual children; put `Process`, `Timer`, `FileView` and
  the like inside its `ColumnLayout`.
- A full-screen layer window that's mapped but empty can come out black under the preview's sway;
  map it only while it has something to show (`SnapPreview.qml`).
