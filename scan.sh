#!/bin/bash
# Prints one line per monitor that answers on DDC/CI:
# bus <tab> connector <tab> model <tab> current <tab> maximum
# or the word "missing" when ddcutil is not installed.
command -v ddcutil >/dev/null || { echo missing; exit 0; }
ddcutil --skip-ddc-checks detect --brief 2>/dev/null | awk '
  /^Display/ { bus = ""; connector = "" }
  /I2C bus:/ { bus = $NF; sub(/^.*\/i2c-/, "", bus) }
  /DRM connector:/ { connector = $NF; sub(/^card[0-9]+-/, "", connector) }
  /Monitor:/ {
    sub(/^[ \t]*Monitor:[ \t]*/, ""); split($0, part, ":")
    if (bus != "") print bus "\t" connector "\t" part[2]
  }' | {
  while IFS=$'\t' read -r bus connector model; do
    {
      read -r _ _ _ current maximum < <(ddcutil --bus "$bus" --skip-ddc-checks getvcp 10 --brief 2>/dev/null | grep '^VCP 10 C ')
      [[ $current =~ ^[0-9]+$ && $maximum =~ ^[1-9][0-9]*$ ]] &&
        printf '%s\t%s\t%s\t%s\t%s\n' "$bus" "$connector" "$model" "$current" "$maximum"
    } &
  done
  wait
} | sort -n
