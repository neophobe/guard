#!/usr/bin/env bash
# Install Neophobe Guard from an unpacked binary release. Run from the unpacked
# directory as root: `sudo ./install.sh`.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "run as root: sudo ./install.sh"; exit 1; }
cd "$(dirname "$0")"

install -Dm755 np-guardd /usr/bin/np-guardd
install -Dm755 np-guard  /usr/bin/np-guard
[ -f np-guard-agent ] && install -Dm755 np-guard-agent /usr/bin/np-guard-agent
[ -f np-guard-gui ] && install -Dm755 np-guard-gui /usr/bin/np-guard-gui

install -Dm644 np-guardd.service /usr/lib/systemd/system/np-guardd.service
[ -f np-guard-agent.service ] && install -Dm644 np-guard-agent.service /usr/lib/systemd/user/np-guard-agent.service
if [ -f np-guard-gui ]; then
    install -Dm644 np-guard-gui.service /usr/lib/systemd/user/np-guard-gui.service
    install -Dm644 np-guard-gui.desktop /usr/share/applications/np-guard-gui.desktop
    install -Dm644 icons/np-guard.svg /usr/share/icons/hicolor/scalable/apps/np-guard.svg
    for icon in icons/np-guard-*.svg; do
        install -Dm644 "$icon" "/usr/share/icons/hicolor/scalable/status/${icon##*/}"
    done
    gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
fi

if [ ! -e /etc/np-guard/config.toml ]; then
    install -Dm644 config.toml /etc/np-guard/config.toml
else
    echo "/etc/np-guard/config.toml exists — left untouched"
fi

systemctl daemon-reload
systemctl enable --now np-guardd

echo
echo "Neophobe Guard installed. Start the prompt agent and the tray in your graphical session:"
echo "    systemctl --user enable --now np-guard-agent np-guard-gui"
echo "Then protect a path, e.g.:"
echo "    sudo np-guard protect /home/\$USER/vaults --program /usr/bin/keepassxc"
