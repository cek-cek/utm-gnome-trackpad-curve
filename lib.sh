# Shared helpers for install.sh, uninstall.sh and tune.sh. Sourced, not run.

SCHEMA=org.gnome.desktop.peripherals.mouse
STATE_DIR=${XDG_STATE_HOME:-$HOME/.local/state}/utm-gnome-trackpad-curve
BACKUP=$STATE_DIR/backup
PREVIOUS=$STATE_DIR/previous

die() {
  echo "error: $*" >&2
  exit 1
}

require_custom_profile() {
  command -v gsettings >/dev/null || die "gsettings not found; this needs a GNOME desktop"
  gsettings range "$SCHEMA" accel-profile 2>/dev/null | grep -qx "'custom'" ||
    die "this GNOME has no 'custom' accel-profile (it needs GNOME 51 or newer)"
}

# GVariant needs a decimal point in every element of an array of doubles:
# "14" would be read as an integer and rejected.
fmt_num() {
  awk -v x="$1" 'BEGIN {
    if (x !~ /^[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?$/) exit 1
    s = sprintf("%.6g", x); if (s !~ /[.e]/) s = s ".0"; print s
  }' || die "not a non-negative number: $1"
}

# accel_variant STEP SPEED... → the GVariant text gsettings expects.
accel_variant() {
  local step speeds="" sep="" v n
  # libinput accepts 2 to 64 points; GNOME silently ignores a curve outside that.
  [ "$#" -ge 3 ] && [ "$#" -le 65 ] || die "a curve needs 2 to 64 points, got $(($# - 1))"
  step=$(fmt_num "$1") || exit 1
  shift
  for v in "$@"; do
    n=$(fmt_num "$v") || exit 1
    speeds+="$sep$n"
    sep=", "
  done
  printf "{'pointer-step': <%s>, 'pointer-speeds': <[%s]>}" "$step" "$speeds"
}

current_config() { gsettings get "$SCHEMA" custom-accel-config; }
current_step() { current_config | sed -n "s/.*'pointer-step': <\([0-9.e+-]*\)>.*/\1/p"; }
current_speeds() { current_config | sed -n "s/.*'pointer-speeds': <\[\([^]]*\)\]>.*/\1/p" | tr -d ','; }

apply_curve() {
  local variant
  variant=$(accel_variant "$@") || exit 1
  gsettings set "$SCHEMA" custom-accel-config "$variant"
  gsettings set "$SCHEMA" accel-profile 'custom'
}

# The user's own value of a key, or nothing if it is at GNOME's default.
# Restoring "nothing" as a reset keeps future changes to GNOME's defaults working.
user_value() {
  if command -v dconf >/dev/null && [ -z "${GSETTINGS_BACKEND:-}" ]; then
    dconf read "/org/gnome/desktop/peripherals/mouse/$1"
  else
    gsettings get "$SCHEMA" "$1"
  fi
}

backup_once() {
  [ -f "$BACKUP" ] && return
  mkdir -p "$STATE_DIR"
  {
    printf 'accel-profile=%s\n' "$(user_value accel-profile)"
    printf 'custom-accel-config=%s\n' "$(user_value custom-accel-config)"
  } >"$BACKUP"
}

restore_key() { # KEY VALUE; an empty VALUE means GNOME's default
  if [ -n "$2" ]; then
    gsettings set "$SCHEMA" "$1" "$2"
  else
    gsettings reset "$SCHEMA" "$1"
  fi
}

# print_curve STEP SPEED... → table of finger speed, cursor speed and gain.
print_curve() {
  local step=$1
  shift
  printf '%s\n' "$@" | awk -v step="$step" '
    BEGIN { printf "%-14s %-14s %s\n", "finger speed", "cursor speed", "gain" }
    NR > 1 { x = (NR - 1) * step; printf "%-14.1f %-14.2f %.2fx\n", x, $1, $1 / x }'
}
