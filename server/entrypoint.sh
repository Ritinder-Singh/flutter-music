#!/bin/sh
set -e

# Ensure runtime directories exist before the server starts.
# On first run these will be empty; Docker volume mounts may not pre-create them.
mkdir -p "${LIBRARY_PATH:-/music}"
mkdir -p "${DATA_PATH:-/data}"

exec "$@"
