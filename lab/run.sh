#!/bin/bash
set -e
if [ "$#" -gt 0 ]; then exec "$@"; fi
case "${LAB_MODE:-poly}" in
  poly) exec /lab/boot-poly-v5.sh ;;
  *) exec /lab/boot-"$LAB_MODE".sh ;;
esac
