# Installing Neophobe Guard

Two supported ways to install: build from this checkout (recommended for now),
or grab a prebuilt **binary package** from the GitHub Releases page. There's no
AUR package published yet.

Whichever you pick, you end up with the same binaries, systemd units, and
`/etc/np-guard/config.toml`. See [USAGE.md](USAGE.md) for what to do next and
[CONFIGURATION.md](CONFIGURATION.md) for the config reference.

## Quick local install (from source)

On your own machine, one script builds and installs everything — the hardened
desktop build (session check + graphical agent):

```sh
./tools/install-local.sh                # hardened desktop (default)
./tools/install-local.sh --lightweight  # daemon + CLI only, no GTK/agent
```

It builds release binaries, installs them to `/usr/bin`, drops the systemd
units and a default `/etc/np-guard/config.toml` (an existing one is left
untouched), and enables the daemon. It uses `sudo` for the root-owned parts and
prints the remaining steps (enable the user agent, protect a path).

Prerequisites for the hardened build: a Rust toolchain plus the system
libraries `libsystemd`, `gtk4`, and `gtk4-layer-shell`. On Arch:

```sh
sudo pacman -S --needed rust systemd gtk4 gtk4-layer-shell libadwaita
```

## Manual build

If you'd rather run the steps yourself.

**Hardened desktop:**

```sh
cargo build --release -p np-guardd --features session-hardening
cargo build --release -p np-guard-cli -p np-guard-agent -p np-guard-gui

sudo install -Dm755 target/release/np-guardd       /usr/bin/np-guardd
sudo install -Dm755 target/release/np-guard        /usr/bin/np-guard
sudo install -Dm755 target/release/np-guard-agent  /usr/bin/np-guard-agent
sudo install -Dm755 target/release/np-guard-gui    /usr/bin/np-guard-gui
sudo install -Dm644 packaging/np-guardd.service      /usr/lib/systemd/system/np-guardd.service
sudo install -Dm644 packaging/np-guard-agent.service /usr/lib/systemd/user/np-guard-agent.service
sudo install -Dm644 packaging/np-guard-gui.service   /usr/lib/systemd/user/np-guard-gui.service
sudo install -Dm644 packaging/np-guard-gui.desktop   /usr/share/applications/np-guard-gui.desktop
sudo install -Dm644 packaging/icons/np-guard.svg     /usr/share/icons/hicolor/scalable/apps/np-guard.svg
for icon in packaging/icons/np-guard-*.svg; do
    sudo install -Dm644 "$icon" "/usr/share/icons/hicolor/scalable/status/${icon##*/}"
done
sudo install -Dm644 packaging/config.toml           /etc/np-guard/config.toml
```

**Lightweight / headless** (servers, CI — no `libsystemd`, no GTK, no prompt
agent):

```sh
cargo build --release -p np-guardd -p np-guard-cli
sudo install -Dm755 target/release/np-guardd /usr/bin/np-guardd
sudo install -Dm755 target/release/np-guard  /usr/bin/np-guard
sudo install -Dm644 packaging/np-guardd.service /usr/lib/systemd/system/np-guardd.service
sudo install -Dm644 packaging/config.toml      /etc/np-guard/config.toml
```

With no agent, `mode = "ask"` has nobody to prompt and falls back to
`on_no_agent` (default `deny`). Use `block` or `watch` instead, and keep
`require_agent_session = false` (the session check is a no-op without the
feature; leaving it `true` just logs a startup warning).

## Binary package

Prebuilt binaries are attached to each [GitHub
Release](https://github.com/neophobe/guard/releases). Download the archive,
unpack it, and run the bundled installer:

```sh
tar xf np-guard-0.6.0-x86_64-linux.tar.zst
cd np-guard-0.6.0-x86_64-linux
sudo ./install.sh
```

It installs the binaries, units, and default config, then enables the daemon
(the same end state as the manual build).

## Enable and protect paths

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now np-guardd

# graphical session, no sudo: prompt agent + tray
systemctl --user enable --now np-guard-agent np-guard-gui

sudo np-guard protect /home/YOU/vaults --program /usr/bin/keepassxc
sudo np-guard preset apply browsers        # curated packs; `np-guard preset list`
sudo sysctl kernel.yama.ptrace_scope=1    # recommended companion hardening
```

The agent unit starts with `graphical-session.target`. Some compositors
(e.g. plain **Sway**, other wlroots setups without a session manager) never
activate that target, so the agent silently stays down and every `ask` falls
back to `on_no_agent` (blocked, no prompt). Start it from the compositor
config instead, e.g. for Sway:

```
exec systemctl --user start np-guard-agent
exec systemctl --user start np-guard-gui
```

Check with `systemctl --user status np-guard-agent np-guard-gui`. Changes made in
the tray's manager window go through `pkexec`, which needs a polkit
authentication agent in your session. GNOME and KDE bring one; on Sway install
e.g. `polkit-gnome` (`sudo pacman -S polkit-gnome`) and add `exec
/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1` to the config.

## AUR (later)

PKGBUILDs live under `packaging/aur/` but are **not published** to the AUR yet.
To build a local Arch package from them: `cd packaging/aur/np-guard-git &&
makepkg -si`. This may be published later.
