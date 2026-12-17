#!/usr/bin/env bash
# Install gnatformat when it is not already on PATH.
#
# codemd's --gnatformat option shells out to this executable. The binary
# crate gnatformat_bin is the supported install: it is a prebuilt release,
# so CI does not compile libadalang. `alr install` places it in
# $HOME/.alire/bin, which is not on PATH until the caller adds it.
#
# Pinned to the release the codemd tests were written against. Bump the pin
# deliberately; a newer formatter can change listing output.
set -euo pipefail

GNATFORMAT_VERSION="${GNATFORMAT_VERSION:-26.0.0}"

if command -v gnatformat >/dev/null 2>&1; then
  echo "gnatformat already on PATH: $(command -v gnatformat)"
  gnatformat --version
  exit 0
fi

if ! command -v alr >/dev/null 2>&1; then
  echo "gnatformat is not on PATH and alr is not available to install it." >&2
  echo "Install Alire, then re-run $0" >&2
  echo "or install gnatformat yourself and put it on PATH." >&2
  exit 1
fi

echo "Updating the Alire index"
alr --non-interactive index --update-all

echo "Installing gnatformat_bin=${GNATFORMAT_VERSION}"
alr --non-interactive install "gnatformat_bin=${GNATFORMAT_VERSION}"

bindir="${HOME}/.alire/bin"
if [[ ! -x "${bindir}/gnatformat" ]]; then
  echo "alr install finished but ${bindir}/gnatformat is missing" >&2
  exit 1
fi

echo "Installed ${bindir}/gnatformat"
"${bindir}/gnatformat" --version
echo "Add it to PATH: export PATH=\"${bindir}:\$PATH\""
