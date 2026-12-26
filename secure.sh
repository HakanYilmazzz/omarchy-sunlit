#!/bin/bash
# Makes the settings directory and file readable by their owner only, since
# the settings can hold a location: secure.sh <file> [create]
# With "create" both are made when missing, so that nothing is ever written
# to a file others can read. Without it, only an existing file is tightened.
umask 077
file=$1
[[ -e $file || ${2:-} == "create" ]] || exit 0
mkdir -p "$(dirname "$file")" && chmod 700 "$(dirname "$file")" &&
  { [[ -e $file ]] || : >"$file"; } && chmod 600 "$file"
