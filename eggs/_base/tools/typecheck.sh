#!/bin/sh
# Type check of the hatch system with real types. Usage: typecheck.sh [egg folder or paths...]; see typecheck.py
exec python "$(dirname "$0")/typecheck.py" "$@"
