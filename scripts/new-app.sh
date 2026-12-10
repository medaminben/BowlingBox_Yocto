#!/bin/sh
# Generates meta-<name>/ for a buildkit-rust app; see new_app.py.
exec python3 "$(dirname "$0")/new_app.py" "$@"
