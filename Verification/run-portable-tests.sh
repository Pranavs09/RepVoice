#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bin="$(mktemp -t repvoice-tests.XXXXXX)"
trap 'rm -f "$bin"' EXIT
swiftc RepVoice/Models/*.swift Verification/main.swift -o "$bin"
"$bin" "$PWD/RepVoice"
