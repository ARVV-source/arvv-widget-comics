#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Removes the widget from the desktop and uninstalls it.
set -euo pipefail
qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
  'desktops().forEach(d => d.widgets("terreverte.widget.comics").forEach(w => w.remove()));'
kpackagetool6 -t Plasma/Applet -r terreverte.widget.comics
