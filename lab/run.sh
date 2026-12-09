#!/bin/bash
set -e
if [ "$#" -gt 0 ]; then exec "$@"; fi
case "${LAB_MODE:-v6}" in
  v6|poly) exec /lab/boot-v6.sh ;;
  *) exec /lab/boot-"$LAB_MODE".sh ;;
esac
