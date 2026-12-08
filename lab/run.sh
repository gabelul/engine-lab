#!/bin/bash
set -e
exec /lab/boot-"${LAB_MODE:-poly}".sh
