#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${1:?Pass an installed simulator destination, e.g. platform=iOS Simulator,name=iPhone 17}"
xcodebuild -project RepVoice.xcodeproj -scheme RepVoice -destination "$1" CODE_SIGNING_ALLOWED=NO test
