#!/usr/bin/env bash
# codemd lives in utilities/. The shared installer is one directory up.
exec "$(cd "$(dirname "$0")/.." && pwd)/install-gnatformat.sh" "$@"
