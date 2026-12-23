#!/usr/bin/env bash
# Build Neophobe Guard from this checkout and install it on the local machine.
#
# Default: hardened desktop build (session-hardening + graphical agent + tray).
# --lightweight: daemon + CLI only, no libsystemd, no GTK, no agent, no tray.
#
# Uses sudo for the root-owned bits (binaries, system unit, /etc/np-guard).
# The existing /etc/np-guard/config.toml is never overwritten.
set -euo pipefail

LIGHTWEIGHT=0
[[ "${1:-}" == "--lightweight" ]] && LIGHTWEIGHT=1

REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
export PATH="$HOME/.cargo/bin:$PATH"

echo "==> building release binaries"
if [[ "$LIGHTWEIGHT" == 1 ]]; then
    cargo build --release -p np-guardd -p np-guard-cli
else
    cargo build --release -p np-guardd --features session-hardening
    cargo build --release -p np-guard-cli -p np-guard-agent -p np-guard-gui
fi

echo "==> installing binaries to /usr/bin (sudo)"
sudo install -Dm755 target/release/np-guardd /usr/bin/np-guardd
sudo install -Dm755 target/release/np-guard  /usr/bin/np-guard
[[ "$LIGHTWEIGHT" == 0 ]] && sudo install -Dm755 target/release/np-guard-agent /usr/bin/np-guard-agent
[[ "$LIGHTWEIGHT" == 0 ]] && sudo install -Dm755 target/release/np-guard-gui /usr/bin/np-guard-gui

echo "==> installing systemd units + default config (sudo)"
sudo install -Dm644 packaging/np-guardd.service /usr/lib/systemd/system/np-guardd.service
if [[ "$LIGHTWEIGHT" == 0 ]]; then
    sudo install -Dm644 packaging/np-guard-agent.service /usr/lib/systemd/user/np-guard-agent.service
    sudo install -Dm644 packaging/np-guard-gui.service /usr/lib/systemd/user/np-guard-gui.service
    sudo install -Dm644 packaging/np-guard-gui.desktop /usr/share/applications/np-guard-gui.desktop
    sudo install -Dm644 packaging/icons/np-guard.svg /usr/share/icons/hicolor/scalable/apps/np-guard.svg
    for icon in packaging/icons/np-guard-*.svg; do
        sudo install -Dm644 "$icon" "/usr/share/icons/hicolor/scalable/status/${icon##*/}"
    done
    sudo gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
fi
if [[ ! -e /etc/np-guard/config.toml ]]; then
    sudo install -Dm644 packaging/config.toml /etc/np-guard/config.toml
else
    echo "    /etc/np-guard/config.toml exists — left untouched"
fi

echo "==> enabling and (re)starting the daemon (sudo)"
sudo systemctl daemon-reload
sudo systemctl enable np-guardd
sudo systemctl restart np-guardd   # picks up the new binary on re-install too

# A running prompt agent lost its daemon connection on the restart above and
# may be an older binary — restart it too (user service, no sudo). First-time
# installs get the enable hint below instead.
if [[ "$LIGHTWEIGHT" == 0 ]] && systemctl --user is-active --quiet np-guard-agent 2>/dev/null; then
    echo "==> restarting the user prompt agent"
    systemctl --user daemon-reload
    systemctl --user restart np-guard-agent
fi
# Same for a running tray, so a re-install picks up the new binary.
if [[ "$LIGHTWEIGHT" == 0 ]] && systemctl --user is-active --quiet np-guard-gui 2>/dev/null; then
    echo "==> restarting the tray"
    systemctl --user daemon-reload
    systemctl --user restart np-guard-gui
fi

cat <<EOF

Neophobe Guard installed.

EOF
if [[ "$LIGHTWEIGHT" == 0 ]]; then
cat <<EOF
Start the prompt agent and the tray in your graphical session (no sudo):
    systemctl --user daemon-reload
    systemctl --user enable --now np-guard-agent np-guard-gui
EOF
else
cat <<EOF
Lightweight build: no prompt agent. Use mode = "block" or "watch" (ask mode
will always fall back to on_no_agent = "deny").
EOF
fi
cat <<EOF

Protect a path and check status:
    sudo np-guard protect /home/$USER/vaults --program /usr/bin/keepassxc
    sudo np-guard status

Recommended companion hardening:
    sudo sysctl kernel.yama.ptrace_scope=1
EOF
