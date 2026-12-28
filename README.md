# RepVoice

Privacy-first native SwiftUI fitness trainer for iPhone with optional Watch companion. Dark/lime design, no account, backend, paid AI API, or third-party packages.

## Features
- Home: greeting, coach or manual workout, plan, weekly goal, recent muscle groups
- Workouts: custom plans, built-in workouts, searchable RepDB exercise library
- Form: on-device camera movement checks (experimental, estimates only)
- Progress: history, records, muscle exposure, optional Health export
- Exam Prep: Canadian agency requirements snapshots — confirm official standards with recruiters
- Settings: goals, equipment, experience, coach style, rest, units, privacy

## AI and privacy
On-device Apple Foundation Models where available, with an offline local fallback for training commands. No raw camera/audio recordings, no external inference. Only preferences and workout data persist locally. Not medical advice.

## Architecture
SwiftUI + MVVM. Services: speech, Foundation Models, Vision/AVFoundation, HealthKit, WatchConnectivity, notifications, ActivityKit. Includes Watch companion and rest-timer widget, plus unit/UI tests.

## Run
Open `RepVoice.xcodeproj` in Xcode and run the RepVoice scheme. Use RepVoiceFull for HealthKit + Watch + widget.

## Credits
Exercise data and illustrations by RepDB (https://repdb.co) — see their data license before redistribution.
