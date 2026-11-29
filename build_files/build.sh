#!/usr/bin/env bash
# Stage 2 of the image build: turn Universal Blue's base into SuperAwesomeMagicalLinux.
# Stage 1 (deps.sh, shell.sh) has already compiled Quickshell and our desktop shell and its CLI.
set -xeuo pipefail

FILES=/ctx-files
: "${HYPRLAND_VERSION:?}" # from the Containerfile, which pins it
IMAGE_REF=${IMAGE_REF:-ghcr.io/603madison/superawesomemagicallinux}

# Caelestia's dotfiles (its Hyprland config), at the commit matched to the Hyprland 0.57 the COPR
# builds.
DOTS_REV=01d2df329240be60148d25804690779a078c6378
# Fonts Fedora doesn't package, pinned by commit and checksum.
LEXEND_REV=c30b221beb0c1da59d563feb91ec8656a1fa972a # google/fonts
LEXEND_SHA256=3add53e641fbc81da64da4bb254285e2831b52b029527bc0714e2b9610832ee6
SYMBOLS_REV=10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7 # google/material-design-icons
SYMBOLS_SHA256=7e74e36533ccee12c2b81e75bfcf3ccf123d3bb7e7e46d65d94445f23db0c97c

HYPR_COPR=lionheartp/Hyprland

# The family's apps (SuperAwesomeMagical Browser, Music, Email and the Orchestrator's agent): a
# release tag each, or empty for the newest. CI passes the newest explicitly and labels the image with them;
# .github/workflows/follow-apps.yml rebuilds when any has a newer one (the browser's carry Ladybird's
# security fixes: it follows Ladybird's releases within hours).
BROWSER_TAG=${BROWSER_TAG:-}
MUSIC_TAG=${MUSIC_TAG:-}
EMAIL_TAG=${EMAIL_TAG:-}
ORCHESTRATOR_TAG=${ORCHESTRATOR_TAG:-}

### Repositories ##################################################################################

# Fedora dropped Hyprland in 2025; this COPR keeps it (and its companion tools) built for current
# Fedora. Quickshell is compiled in stage 1 against this image's Qt, so never take the COPR's.
dnf -y copr enable "$HYPR_COPR"
HYPR_REPO=$(grep -l 'lionheartp/Hyprland' /etc/yum.repos.d/*.repo)
test "$(echo "$HYPR_REPO" | wc -l)" -eq 1
echo "excludepkgs=quickshell*" >> "$HYPR_REPO"

### Packages ######################################################################################

packages=(
    # The desktop: Hyprland and its portal, colour picker, polkit agent, screen recorder and night
    # light
    "hyprland-$HYPRLAND_VERSION" xdg-desktop-portal-hyprland xdg-desktop-portal-gtk hyprland-guiutils
    hyprpicker hyprpolkitagent gpu-screen-recorder hyprsunset

    # Sign-in screen
    sddm sddm-wayland-generic

    # What the shell and Quickshell (built in stage 1) run on
    qt6-qtbase qt6-qtdeclarative qt6-qtwayland qt6-qtsvg qt6-qtimageformats qt6-qtmultimedia
    qt6-qt5compat jemalloc libqalculate aubio fftw-libs-double iniparser lm_sensors-libs
    pipewire-libs polkit-libs mesa-libgbm python3-pillow

    # Things the shell and CLI call on
    ddcutil brightnessctl lm_sensors upower tuned-ppd NetworkManager-wifi bluez
    # Fingerprint readers (the Framework 13's, for one): the lock screen unlocks with an enrolled
    # finger (fprintd-enroll), and the sign-in screen keeps the password the keyring needs
    fprintd fprintd-pam
    grim slurp swappy wl-clipboard cliphist fuzzel libnotify dconf trash-cli
    gnome-keyring xdg-user-dirs xdg-utils
    # What the Orchestrator's agent (below) rings with: pw-play and the sound it plays
    pipewire-utils sound-theme-freedesktop

    # Apps (and the family's own, below: the browser, Music, Email and the Orchestrator's agent)
    foot fish nautilus gvfs gvfs-mtp file-roller gnome-text-editor loupe mpv pavucontrol
    gnome-software fastfetch btop eza zoxide

    # Look
    papirus-icon-theme adw-gtk3-theme adwaita-cursor-theme cascadia-code-nf-fonts
)
dnf -y install --setopt=install_weak_deps=False "${packages[@]}"

### The family's apps ##############################################################################

# Each from its GitHub release: checked against the release's SHA256SUMS where it has one, and
# against rpm's own digests always.
install_release_rpm() { # owner/repo tag asset
    local dir=/tmp/apps/$2
    install -d "$dir"
    curl -fsSL --retry 5 -o "$dir/$3" "https://github.com/$1/releases/download/$2/$3"
    if curl -fsSL --retry 5 -o "$dir/SHA256SUMS" "https://github.com/$1/releases/download/$2/SHA256SUMS"; then
        (cd "$dir" && sha256sum --check --ignore-missing --strict SHA256SUMS)
    fi
    rpm --checksig --nosignature "$dir/$3"
    dnf -y install --setopt=install_weak_deps=False "$dir/$3"
}

# SuperAwesomeMagical Browser (Ladybird in the family's look, with Bitwarden built in), in place of Fedora's Firefox.
# Its package carries its own build of Ladybird; what that needs comes from Fedora.
BROWSER_TAG=${BROWSER_TAG:-$(/ctx/newest-release.sh 603Madison/SuperAwesomeMagicalBrowser)}
test -n "$BROWSER_TAG"
dnf -y remove firefox firefox-langpacks
install_release_rpm 603Madison/SuperAwesomeMagicalBrowser "$BROWSER_TAG" \
    "superawesomemagicalbrowser-${BROWSER_TAG#v}.x86_64.rpm"

# The Music and Email apps are built on Ubuntu 24.04, so they link OpenSSL 3; Fedora 45's own is
# OpenSSL 4, and its OpenSSL 3 libraries come separately.
dnf -y install --setopt=install_weak_deps=False openssl3-libs

# SuperAwesomeMagicalMusic, the desktop app for the Music server.
MUSIC_TAG=${MUSIC_TAG:-$(/ctx/newest-release.sh 603Madison/SuperAwesomeMagicalMusic)}
test -n "$MUSIC_TAG"
install_release_rpm 603Madison/SuperAwesomeMagicalMusic "$MUSIC_TAG" \
    "SuperAwesomeMagicalMusic-Desktop-$MUSIC_TAG-x86_64.rpm"

# SuperAwesomeMagicalEmail, once it has a release (the image picks up its first one by itself).
EMAIL_TAG=${EMAIL_TAG:-$(/ctx/newest-release.sh 603Madison/SuperAwesomeMagicalEmail)}
if [ -n "$EMAIL_TAG" ]; then
    install_release_rpm 603Madison/SuperAwesomeMagicalEmail "$EMAIL_TAG" \
        "SuperAwesomeMagicalEmail-Desktop-$EMAIL_TAG-x86_64.rpm"
else
    echo "SuperAwesomeMagicalEmail has no release yet; leaving it out."
fi

# SuperAwesomeMagicalOrchestrator's agent (sam-orchestrator): one sign-in for the family's apps, and
# this computer among the person's devices. Settings (Your account, Your devices) talks to it, and
# start-shell wakes it at sign-in. Left out while its repository shows no release (Settings then
# says so), and picked up by itself once it does.
ORCHESTRATOR_TAG=${ORCHESTRATOR_TAG:-$(/ctx/newest-release.sh 603Madison/SAM-DeviceOrchestrator)}
if [ -n "$ORCHESTRATOR_TAG" ]; then
    install_release_rpm 603Madison/SAM-DeviceOrchestrator "$ORCHESTRATOR_TAG" \
        "SuperAwesomeMagicalOrchestrator-Linux-$ORCHESTRATOR_TAG-x86_64.rpm"
else
    echo "SuperAwesomeMagicalOrchestrator has no release to be seen; leaving it out."
fi
rm -rf /tmp/apps

### Fonts: Lexend (the brand's typeface) and Material Symbols (the shell's icons) #################

fetch_font() {
    local url=$1 sha=$2 dest=$3
    install -d "$(dirname "$dest")"
    curl -fsSL --retry 5 -o "$dest" "$url"
    echo "$sha  $dest" | sha256sum -c -
}
fetch_font "https://raw.githubusercontent.com/google/fonts/$LEXEND_REV/ofl/lexend/Lexend%5Bwght%5D.ttf" \
    "$LEXEND_SHA256" "/usr/share/fonts/lexend/Lexend[wght].ttf"
curl -fsSL --retry 5 -o /usr/share/licenses/lexend-OFL.txt \
    "https://raw.githubusercontent.com/google/fonts/$LEXEND_REV/ofl/lexend/OFL.txt"
fetch_font "https://raw.githubusercontent.com/google/material-design-icons/$SYMBOLS_REV/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf" \
    "$SYMBOLS_SHA256" "/usr/share/fonts/material-symbols/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
curl -fsSL --retry 5 -o /usr/share/licenses/material-symbols-LICENSE \
    "https://raw.githubusercontent.com/google/material-design-icons/$SYMBOLS_REV/LICENSE"

### Our files #####################################################################################

# Copied as root-owned files whatever the build checkout's owner was.
cp -R --preserve=mode,timestamps --no-preserve=ownership "$FILES"/. /

# Caelestia's Hyprland config, with the few Arch-specific bits made right for Fedora.
git init -q /tmp/dots
git -C /tmp/dots fetch -q --depth 1 https://github.com/caelestia-dots/caelestia "$DOTS_REV"
git -C /tmp/dots checkout -q FETCH_HEAD
test "$(git -C /tmp/dots rev-parse HEAD)" = "$DOTS_REV"
dest=/usr/share/superawesomemagical/hypr/caelestia
install -d "$dest"
cp -R --no-preserve=ownership /tmp/dots/hypr/. "$dest/"
rm -f "$dest/hyprland.lua" # ours, one folder up, is the entry point
install -Dm644 /tmp/dots/LICENSE /usr/share/licenses/superawesomemagical/caelestia-dots/LICENSE

python3 - "$dest" <<'EOF'
import sys
from pathlib import Path

root = Path(sys.argv[1])
# (file, exact text in Caelestia's config, replacement). Each must match, so a dotfiles bump that
# changes these lines fails the build here instead of shipping a half-working desktop.
patches = [
    ("hyprland/execs.lua", 'hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")',
     'hl.exec_cmd("/usr/libexec/hyprpolkitagent")'),
    # No location agent is packaged for Fedora, so no location-based night light yet.
    ("hyprland/execs.lua", '    hl.exec_cmd("/usr/lib/geoclue-2.0/demos/agent")\n', ""),
    ("hyprland/execs.lua", '    hl.exec_cmd("sleep 1 && gammastep")\n', ""),
    # First sign-in setup (colours, wallpaper), then the shell.
    ("hyprland/execs.lua", 'hl.exec_cmd("caelestia shell -d")',
     'hl.exec_cmd("/usr/libexec/superawesomemagical/start-shell")'),
    # qtengine is Arch-only; Qt apps follow the light/dark setting through the portal instead.
    ("hyprland/env.lua", 'hl.env("QT_QPA_PLATFORMTHEME", "qtengine")\n', ""),
    # Tabbed window groups' titles in Lexend, the active one bold.
    ("hyprland/group.lua", 'font_family               = "JetBrains Mono NF",',
     'font_family = "Lexend", font_weight_active = "bold", font_weight_inactive = "medium",'),
]
for name, old, new in patches:
    path = root / name
    text = path.read_text()
    if text.count(old) != 1:
        sys.exit(f"patch for {name} no longer matches Caelestia's dotfiles: {old!r}")
    path.write_text(text.replace(old, new))
EOF

# Our colour schemes, offered next to Caelestia's own in the shell and `caelestia scheme`.
schemes=$(python3 -c 'import caelestia, pathlib; print(pathlib.Path(caelestia.__file__).parent / "data/schemes")')
for scheme in /usr/share/superawesomemagical/schemes/*/; do
    ln -sfn "${scheme%/}" "$schemes/$(basename "$scheme")"
done

# One terminal in the launcher, called Terminal: foot's client and server entries are for scripts.
desktop-file-edit --set-name=Terminal /usr/share/applications/foot.desktop
for entry in footclient foot-server; do
    desktop-file-edit --set-key=NoDisplay --set-value=true "/usr/share/applications/$entry.desktop"
done

# Only our session at the sign-in screen: the plain Hyprland ones have none of the setup.
rm -f /usr/share/wayland-sessions/hyprland*.desktop /usr/share/wayland-sessions/weston*.desktop

### Branding ######################################################################################

python3 - "$IMAGE_REF" <<'EOF'
import re
import sys
from pathlib import Path

path = Path("/usr/lib/os-release")
text = path.read_text()
version = re.search(r'^VERSION_ID=(.*)$', text, re.M).group(1).strip('"')
values = {
    "NAME": "SuperAwesomeMagicalLinux",
    "PRETTY_NAME": f"SuperAwesomeMagicalLinux {version}",
    "VARIANT": "SuperAwesomeMagical",
    "VARIANT_ID": "superawesomemagical",
    "DEFAULT_HOSTNAME": "superawesomemagical",
    "HOME_URL": "https://github.com/603Madison/SuperAwesomeMagicalLinux",
    "DOCUMENTATION_URL": "https://github.com/603Madison/SuperAwesomeMagicalLinux#readme",
    "SUPPORT_URL": "https://github.com/603Madison/SuperAwesomeMagicalLinux/issues",
    "BUG_REPORT_URL": "https://github.com/603Madison/SuperAwesomeMagicalLinux/issues",
    "IMAGE_ID": "superawesomemagicallinux",
    "LOGO": "superawesomemagical",
    "OSTREE_IMAGE": sys.argv[1],
}
for key, value in values.items():
    line = f'{key}="{value}"'
    text, n = re.subn(rf"^{key}=.*$", line, text, flags=re.M)
    if not n:
        text = text.rstrip("\n") + "\n" + line + "\n"
path.write_text(text)
EOF

# The boot splash: our mark and wordmark in Lexend on slate. Plymouth runs from the initramfs, so
# that's made again with the theme in it; the base's dracut config already keeps it generic and
# bootable from an ostree deployment.
python3 /ctx/plymouth.py /usr/share/plymouth/themes/spinner \
    /usr/share/plymouth/themes/superawesomemagical "/usr/share/fonts/lexend/Lexend[wght].ttf"
plymouth-set-default-theme superawesomemagical
# The kernel is the one directory in /usr/lib/modules with a kernel in it. Universal Blue's base can
# leave another behind when it swaps Fedora's newer kernel for its own (as its 2026-11-28 image did
# with 7.3.6): the kernel and its modules are gone, but depmod's index files and empty folders stay.
# Such a leftover goes; one that still holds modules stops the build, as that would be something new.
mapfile -t kernels < <(find /usr/lib/modules -mindepth 2 -maxdepth 2 -name vmlinuz -printf '%h\n')
test "${#kernels[@]}" -eq 1
kver=$(basename "${kernels[0]}")
for dir in /usr/lib/modules/*; do
    [ "$dir" = "/usr/lib/modules/$kver" ] && continue
    if find "$dir" -name '*.ko*' -print -quit | grep -q .; then
        echo "$dir has kernel modules but no kernel" >&2
        exit 1
    fi
    echo "Removing $dir, left over from a kernel that's no longer in the image"
    rm -rf "$dir"
done
DRACUT_NO_XATTR=1 dracut --force --reproducible --kver "$kver" "/usr/lib/modules/$kver/initramfs.img"
chmod 0600 "/usr/lib/modules/$kver/initramfs.img"

### System settings ###############################################################################

systemctl enable sddm.service tuned.service tuned-ppd.service

# The clock. Fedora's chrony puts a clock that's out right at once only in its first three updates;
# after that it eases it over, which takes hours when it's out by minutes (a hardware clock kept in
# local time, a long suspend). Put it right whenever it's more than a second out instead, as other
# desktops do, and ask Cloudflare's time servers (authenticated, with NTS) beside Fedora's pool.
python3 - <<'EOF'
import sys
from pathlib import Path

path = Path("/etc/chrony.conf")
text = path.read_text()
for old, new in [
    ("pool 2.fedora.pool.ntp.org iburst\n", "server time.cloudflare.com iburst nts\npool 2.fedora.pool.ntp.org iburst\n"),
    ("makestep 1.0 3\n", "makestep 1.0 -1\n"),
]:
    if text.count(old) != 1:
        sys.exit(f"/etc/chrony.conf no longer has {old!r}; fix the time patch in build.sh")
    text = text.replace(old, new)
path.write_text(text)
EOF
systemctl enable chronyd.service
systemctl set-default graphical.target
# The "update ready, restart?" notification, for everyone who signs in.
systemctl --global enable superawesomemagical-update-notify.timer
# Flathub only (Universal Blue sets it up); Fedora's own Flatpak remote would list most apps twice.
systemctl disable flatpak-add-fedora-repos.service

dconf update
fc-cache -f
gtk-update-icon-cache -f -t /usr/share/icons/hicolor 2>/dev/null || true

### Tidy up #######################################################################################

# Installed systems don't need the COPR switched on; the image already carries what it built.
sed -i 's/^enabled=1/enabled=0/' "$HYPR_REPO"
# bootc-image-builder, which makes the installer ISO, reads repos only from /etc/yum.repos.d, but
# Fedora 45 keeps its own in /usr/share/dnf5/repos.d. A same-named file in /etc overrides the one
# in /usr for dnf, so these copies change nothing else.
cp /usr/share/dnf5/repos.d/*.repo /etc/yum.repos.d/
# Stage 1's build leftovers that only compiling against libcava needs.
rm -rf /usr/include/cava /usr/lib64/pkgconfig/libcava.pc
# /run and /var aren't part of what an installed system takes from the image (bootc container lint
# flags them): runtime state goes, and tuned's folders are made at boot by tmpfiles.d instead.
rm -rf /tmp/dots /run/dnf /run/sddm /run/tuned \
    /var/lib/dnf/repos /var/log/dnf5.log* /var/log/hawkey.log \
    /var/cache/swcatalog /var/cache/ldconfig /var/lib/tuned /var/log/tuned
