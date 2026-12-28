# RepVoice

Privacy-first native SwiftUI fitness trainer for iPhone with optional Watch companion. Dark/lime design, no account, backend, paid AI API or third-party package. Current consolidated roadmap: [ROADMAP.md](ROADMAP.md). This is source-complete for the scoped development pass, with explicitly limited betas and pending Apple-device verification. Do not treat it as a certified release.

## Open the project

1. Extract this archive into a fresh folder. Keep your older project as backup.
2. Open `RepVoice.xcodeproj` in Xcode with the original iPhone SDK/deployment settings. Keep the same signing identity and bundle identifier to preserve installed history; do not delete the app.
3. **RepVoice** is the original iPhone scheme: core app, local AI/voice, form check, workout plans, Exam Prep and rest notifications. It does not force Watch SDK or new HealthKit signing capability.
4. **RepVoiceFull** builds the same iPhone source and bundle identity with the HealthKit entitlement and embedded RepVoiceWatch and RepVoiceRestWidget products. Select this scheme after the core build is stable and the iOS/watchOS SDKs and signing capabilities are available. Xcode may need approval for new Watch/widget identifiers or HealthKit capability; do not automatically purchase anything. Public distribution requires the applicable Apple Developer membership and review.
5. **RepVoiceWatch** is the independent Watch app run scheme. Pair a real watch or watchOS simulator for testing. The full target embeds the companion for distribution. Do not install both iPhone schemes as separate apps: they intentionally share the original bundle ID.

## App organization

- Home: short personalized greeting, coach or manual workout, plan, weekly goal and recent logged muscle groups.
- Workouts: saved custom plans, built-in workouts, searchable RepDB library.
- Form: five experimental, on-device movement checks. The active workout also exposes inline camera checks. Start explicitly, stop before leaving, review estimates before logging.
- Progress: actual history, records, recent muscle exposure, optional Health export.
- Exam Prep: 18 Canadian agencies, requirements snapshots and direct calendar workouts. Confirm all official standards with recruiters; training is not certified test preparation.
- Settings: preferred name, goals, equipment, experience, session length, coach style, rest, units, weekly goal, privacy, optional integrations. Background voice, notifications and Live Activities are opt-in.

## AI and privacy

Apple Foundation Models (compatible device and Apple Intelligence enabled) supplies bounded contextual, structured conversational suggestions. Validated local Swift workout tools handle real actions. The offline fallback still understands reviewed training commands and planning flows, but is not a general LLM. The call is turn-based and stops microphone recognition while speaking. Model inference can time out; the app then returns local guidance. Never treat a spoken suggestion as a confirmed action until the app shows that change. No raw camera/audio recordings or external inference. Only selected preferences and actual workout data persist. Camera measurements and recovery estimates are not medical advice or evidence of safe form.

## Architecture and verification

Models contain portable state machines, validation, plan generation, insights, form counting and Watch payloads. Views contain SwiftUI presentation. ViewModels coordinate sessions and Apple services. Repositories retain the existing local history/custom workout data formats. Services cover local speech, Foundation Models, Vision/AVFoundation, HealthKit, WatchConnectivity, UserNotifications and ActivityKit. Native targets and automated tests are in the same Xcode project. `.gitignore` excludes build artifacts and private signing materials.

- `bash Verification/verify-source.sh`: portable tests, Swift parser, project/static checks. The included run passed 448 checks. Requires Swift, Python 3 and plutil.
- On a Mac later: `bash Verification/run-apple-checks.sh 'platform=iOS Simulator,name=iPhone 17 Pro'` (adjust destination to installed simulator). Add `--full` to attempt the integrated target build. This does not modify signing. Physical testing requires Xcode and real devices.
- `Documentation/DEVICE_TEST_PLAN.md`: ordered acceptance checklist.
- `Documentation/SECURITY_REVIEW.md`: scoped static review, open release risks.
- `Documentation/APP_STORE_PREPARATION.md`: draft public metadata/privacy and review requirements.
- `Verification/portable-test-results.txt` and `Verification/source-preflight-results.txt`: actual source-check evidence. Older `UPDATE_*.md` and `VERIFICATION.md` are historical records; the current roadmap supersedes their status.

## Exercise content and integration references

Exercise data and unchanged illustrations by RepDB: https://repdb.co and https://github.com/RepDB/exercise-dataset . Review the data license at https://github.com/RepDB/exercise-dataset/blob/main/LICENSE-DATA.md before public release. Preserve attribution; do not distribute as a separate dataset or use the illustrations as generative-AI inputs. Official police-recruitment source links are in the app and `UPDATE_HOME_EXAM_CUSTOM.md`; they are dated offline snapshots.

Apple technical references used for the source update:
- Foundation Models sessions: https://developer.apple.com/documentation/foundationmodels/languagemodelsession
- Guided generation: https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation
- HealthKit capability: https://developer.apple.com/documentation/xcode/configuring-healthkit-access
- Watch target and embedding: https://developer.apple.com/documentation/technotes/tn3157-updating-your-watchos-project-for-swiftui-and-widgetkit
- Background audio: https://developer.apple.com/documentation/avfaudio/avaudiosession/category-swift.struct/playandrecord
- Live Activities: https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities
- App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
