#!/usr/bin/env bash
# Run later on a Mac, simulator first. This script never modifies signing.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${1:?Pass an installed iPhone simulator destination, e.g. platform=iOS Simulator,name=iPhone 17 Pro}"
if ! command -v xcodebuild >/dev/null; then echo 'Xcode is required.'; exit 2; fi
mkdir -p Verification/AppleTestResults
stamp=$(date +%Y%m%d-%H%M%S)
xcodebuild -project RepVoice.xcodeproj -scheme RepVoice -destination "$1" CODE_SIGNING_ALLOWED=NO -resultBundlePath "Verification/AppleTestResults/RepVoice-$stamp.xcresult" test | tee "Verification/AppleTestResults/RepVoice-$stamp.log"
# Full scheme includes the embedded watch and Live Activity targets. Requires
# installed iOS AND watchOS SDKs. No paid membership or device registration is initiated.
if [[ "${2:-}" == "--full" ]]; then
  xcodebuild -project RepVoice.xcodeproj -scheme RepVoiceFull -destination "$1" CODE_SIGNING_ALLOWED=NO build | tee "Verification/AppleTestResults/RepVoiceFull-$stamp.log"
fi
