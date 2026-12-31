#!/usr/bin/env bash
# Apply the curve in curve.conf to GNOME's mouse settings for the current user.
# The settings in place before the first install are saved for uninstall.sh.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$here/lib.sh"
source "$here/curve.conf"

require_custom_profile
backup_once
# A curve tuned live but not saved stays one `./tune.sh undo` away.
if [ "$(gsettings get "$SCHEMA" accel-profile)" = "'custom'" ]; then
  current_config >"$PREVIOUS"
fi
# shellcheck disable=SC2086 # POINTER_SPEEDS is a space-separated list on purpose
apply_curve "$POINTER_STEP" $POINTER_SPEEDS

echo "Custom pointer curve applied (takes effect immediately):"
echo
# shellcheck disable=SC2086
print_curve "$POINTER_STEP" $POINTER_SPEEDS
echo
echo "Tune it with ./tune.sh, undo everything with ./uninstall.sh."
