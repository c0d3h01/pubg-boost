#!/bin/sh
# Self-check: set_node/set_gov save originals and boost_off restores them.
set -e
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export MODDIR=$T BOOST_LIB=1
. "$(dirname "$0")/../service.sh"
mkdir -p "$T/gpu" && echo "msm-adreno-tz" > "$T/gpu/governor" && echo "msm-adreno-tz performance" > "$T/gpu/available_governors"
echo 0 > "$T/touch"
set_node "$T/touch" 1; set_node "$T/touch" 1   # second write must not overwrite saved original
set_gov "$T/gpu/governor" performance
set_gov "$T/gpu/governor" bogus                 # unavailable governor is ignored
[ "$(cat "$T/touch")" = 1 ] && [ "$(cat "$T/gpu/governor")" = performance ]
boost_off
[ "$(cat "$T/touch")" = 0 ] && [ "$(cat "$T/gpu/governor")" = msm-adreno-tz ] && [ ! -f "$STATE" ]
echo PASS
