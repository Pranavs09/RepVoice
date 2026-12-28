#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash Verification/run-portable-tests.sh | tee Verification/portable-test-results.txt
find RepVoice RepVoiceTests RepVoiceUITests WatchCompanion RestWidget -name '*.swift' -print0 | while IFS= read -r -d '' file; do swiftc -frontend -parse "$file"; done
printf '\nPASS: Swift parser for all application, Watch, widget and test files\n'
plutil -lint -- RepVoice.xcodeproj/project.pbxproj
python3 Verification/check-project.py
