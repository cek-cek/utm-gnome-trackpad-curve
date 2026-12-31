#!/usr/bin/env bash
# Nudge the live curve by a percentage and feel the difference immediately.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$here/lib.sh"

usage() {
  cat <<'EOF'
Usage:
  ./tune.sh all  PERCENT   scale the whole curve           (./tune.sh all +5)
  ./tune.sh slow PERCENT   scale the first two points      (./tune.sh slow -10)
  ./tune.sh mid  PERCENT   scale the points in between
  ./tune.sh fast PERCENT   scale the last two points       (./tune.sh fast -5)
  ./tune.sh show           print the live curve
  ./tune.sh undo           go back to the curve before the last change
                           (run it again to redo the change)
  ./tune.sh save           write the live curve to curve.conf

Points are counted after the leading 0.0. Steps of 2-5% are usually enough.
EOF
  exit "${1:-0}"
}

case "${1:-}" in
  -h | --help | help) usage 0 ;;
  show | undo | save | all | slow | mid | fast) ;;
  *) usage 1 ;;
esac

require_custom_profile
[ "$(gsettings get "$SCHEMA" accel-profile)" = "'custom'" ] ||
  die "the custom profile is not active; run ./install.sh first"

step=$(current_step)
read -r -a speeds <<<"$(current_speeds)"
[ -n "$step" ] && [ "${#speeds[@]}" -ge 2 ] || die "could not read the live curve: $(current_config)"

case "${1:-}" in
  show)
    print_curve "$step" "${speeds[@]}"
    ;;
  undo)
    [ -f "$PREVIOUS" ] || die "nothing to undo"
    before=$(cat "$PREVIOUS")
    current_config >"$PREVIOUS"
    gsettings set "$SCHEMA" custom-accel-config "$before"
    read -r -a speeds <<<"$(current_speeds)"
    print_curve "$(current_step)" "${speeds[@]}"
    ;;
  save)
    saved_step=$(fmt_num "$step")
    saved=""
    for v in "${speeds[@]}"; do
      n=$(fmt_num "$v")
      saved+="${saved:+ }$n"
    done
    sed -i "s/^POINTER_STEP=.*/POINTER_STEP=\"$saved_step\"/" "$here/curve.conf"
    sed -i "s/^POINTER_SPEEDS=.*/POINTER_SPEEDS=\"$saved\"/" "$here/curve.conf"
    echo "Saved to curve.conf. Re-draw the charts with: python3 tools/render_charts.py"
    ;;
  all | slow | mid | fast)
    pct=${2:-}
    [[ "$pct" =~ ^[+-]?[0-9]+(\.[0-9]+)?$ ]] || usage 1
    last=$((${#speeds[@]} - 1))
    case "$1" in
      all) from=1 to=$last ;;
      slow) from=1 to=$((last < 2 ? last : 2)) ;;
      fast) from=$((last - 1 > 1 ? last - 1 : 1)) to=$last ;;
      mid) from=3 to=$((last - 2)) ;;
    esac
    [ "$from" -le "$to" ] || die "this curve has no '$1' points"
    for ((i = from; i <= to; i++)); do
      speeds[i]=$(awk -v v="${speeds[i]}" -v p="$pct" 'BEGIN { printf "%.2f", v * (1 + p / 100) }')
    done
    accel_variant "$step" "${speeds[@]}" >/dev/null # validate before touching undo state
    mkdir -p "$STATE_DIR"
    current_config >"$PREVIOUS"
    apply_curve "$step" "${speeds[@]}"
    print_curve "$step" "${speeds[@]}"
    echo
    echo "Applied. ./tune.sh undo reverts this change; ./tune.sh save keeps it in curve.conf."
    ;;
esac
