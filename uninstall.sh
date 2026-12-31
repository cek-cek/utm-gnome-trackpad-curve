#!/usr/bin/env bash
# Restore the mouse settings saved by the first install.sh run, or GNOME's
# defaults if there is no backup.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$here/lib.sh"

command -v gsettings >/dev/null || die "gsettings not found; this needs a GNOME desktop"

if [ -f "$BACKUP" ]; then
  profile=$(sed -n 's/^accel-profile=//p' "$BACKUP")
  config=$(sed -n 's/^custom-accel-config=//p' "$BACKUP")
  restore_key custom-accel-config "$config"
  restore_key accel-profile "$profile"
  echo "Restored the mouse settings from before install: accel-profile $(gsettings get "$SCHEMA" accel-profile)."
else
  gsettings reset "$SCHEMA" custom-accel-config
  gsettings reset "$SCHEMA" accel-profile
  echo "No backup found; reset the mouse acceleration settings to GNOME's defaults."
fi
rm -f "$BACKUP" "$PREVIOUS"
rmdir "$STATE_DIR" 2>/dev/null || true
