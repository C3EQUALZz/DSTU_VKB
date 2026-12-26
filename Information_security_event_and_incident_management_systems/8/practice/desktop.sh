#!/bin/bash
set -eu
cd "$HOME"
export DISPLAY=:8
export XAUTHORITY=$HOME/.Xauthority
touch "$XAUTHORITY"
xauth add :8 . "$(mcookie)"
Xvfb :8 -screen 0 1280x900x24 -nolisten tcp -auth "$XAUTHORITY" &
sleep 2
openbox &
mkdir -p profile8
cat > profile8/user.js <<'PREF'
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.aboutwelcome.enabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("browser.tabs.warnOnClose", false);
user_pref("pdfjs.defaultZoomValue", "page-width");
PREF
exec firefox-esr --no-remote --profile "$HOME/profile8" \
  "file://$HOME/brute_force_report.pdf"
