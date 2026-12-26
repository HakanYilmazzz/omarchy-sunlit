#!/bin/bash
# Prints the coordinates of the time zone's main city, read from the system's
# own time zone files: latitude <tab> longitude <tab> zone.
# Prints nothing for a zone without a place, such as UTC.
dir=/usr/share/zoneinfo
zone=$(readlink -f /etc/localtime)
zone=${1:-${zone#"$dir"/}}
# An old name (Asia/Calcutta) is a link to the current one.
target=$(awk -v zone="$zone" '$1 == "L" && $3 == zone { print $2; exit }' "$dir/tzdata.zi" 2>/dev/null)

for name in "$zone" "$target"; do
  [[ -n $name ]] || continue
  for table in zone.tab zone1970.tab; do
    LC_ALL=C awk -F'\t' -v zone="$name" '
      # ±DDMM or ±DDMMSS, and one more digit of degrees for longitude.
      function degrees(text, digits,   sign, value) {
        sign = substr(text, 1, 1) == "-" ? -1 : 1
        text = substr(text, 2)
        value = substr(text, 1, digits) + substr(text, digits + 1, 2) / 60 + substr(text, digits + 3, 2) / 3600
        return sign * value
      }
      !/^#/ && $3 == zone {
        match(substr($2, 2), /[+-]/)
        printf "%.4f\t%.4f\t%s\n", degrees(substr($2, 1, RSTART), 2), degrees(substr($2, RSTART + 1), 3), zone
        found = 1
        exit
      }
      END { exit !found }' "$dir/$table" 2>/dev/null && exit 0
  done
done
exit 0
