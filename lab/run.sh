#!/bin/bash
set -e
if [ "$#" -gt 0 ]; then exec "$@"; fi
exec /lab/boot-"${LAB_MODE:-poly}".sh
