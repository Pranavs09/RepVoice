# RepVoice — final acceptance and regression plan

**All items below are pending.** Do not mark passed until observed on the named platform. Source-level test evidence is separate. First test the original iPhone scheme in a simulator, then physical iPhone, then the integrated scheme and Watch. Use a disposable simulator for automated UI tests; do not erase personal workouts.

| ID | Check | Acceptance condition |
|---|---|---|
| D01 | Xcode RepVoice build and unit/UI tests | Clean build; resolve compiler warnings/errors; native tests pass. |
| D02 | Install over existing iPhone app | Same signing/team and bundle ID; old history/templates still readable. |
| D03 | Navigation, Back, settings | All five roots, true Back/dismiss, no lost active sets; settings persist. |
| D04 | Manual mode | Start without voice; no mic prompt/Resume call; log reps and kg/lb; rest, edit, undo, next, save; relaunch retains only saved results. |
| D05 | Short greeting | Name, target-muscle question; resuming doesn't restart dialogue. |
| D06 | Adaptive planning | Say arms, 20 minutes, dumbbells, first day; proposal fits known info; accept changes real plan; reject preserves prior work. Try sore legs and alternate phrasing. |
| D07 | Unavailable equipment | Bench occupied, machine free, confirm replacement; defer rack to later; keep logged sets/loads. |
| D08 | Conversation loops | Unclear answer during each stage, including first day; bounded clarification, no endless repeat. |
| D09 | AI support | Compatible Apple Intelligence on; genuine free-form answer and proposal. Toggle unavailable/offline model; honest basic fallback, no external network requirement. Test inference timeout. |
| D10 | Real voice | AirPods and phone speaker. One-tap call; log ten reps exactly once, what’s next advances, repeat current doesn't advance; stop ends mic. Try short and longer phrases, silence, interrupt audio, Bluetooth route changes. |
| D11 | Profile and history | Equipment, experience, time, style persist; previous weighted exercise advice matches actual entry; no invented prior load. |
| D12 | Form consent | Ask check my form; camera stays off until explicit start camera or touch; deny/allow permission; background/stop/new movement stops capture. |
| D13 | Five camera movements | Safely perform light comfortable squat, push-up, curl, shoulder press, lunge under suitable camera view. Compare counts with manual tally. Occlusion, another person, low confidence: no fabricated rep or safe-form certification. Record false positives/negatives. |
| D14 | Camera plus voice | Inline camera with AirPods. Spoken estimate/limited measured cue, no mic feedback loop, voice stop camera, no duplicate estimates or unconfirmed logging; manual review preserves current exercise identity. |
| D15 | Summary | Save workout with known rep totals; visual and spoken summary accurately matches saved entry; failed save never claims success. |
| D16 | Recovery dashboard | Logged groups and last-training labels only; no unsupported muscle recovery score or guarantee. |
| D17 | Library | Open instructions and illustrations offline; attribution visible; return to same workout. |
| D18 | Exam Prep | All agency selection changes correct snapshot, date, training plan, practice records; open each active session directly, save and return. Recovery day does not generate fake workout. |
| D19 | Full scheme | Install iOS/watchOS SDKs; review signing and capability prompts. RepVoiceFull builds and installs over same iPhone identity; embedded watch and widget present. |
| D20 | Health permission | Allow/deny/revoke; only recorded workout type/start/end exported, not invented calories/heart rate; repeat/retry and quick successive saves do not duplicate or silently drop. |
| D21 | Independent Watch | Start with phone disconnected, log two movements, different loads, undo selected, rest timer, restart Watch app, resume draft and save. Verify local history and no fictional sensor data. |
| D22 | Watch sync | Disabled: no import; enabled: sync multiple movements and weights exactly once on phone; repeated transfer dedup; optional Health export only if enabled. |
| D23 | Lock-screen rest | Enable notifications, optionally Live Activities in full build; start, cancel/restart, expire; one alert, no stale countdown after save/discard/relaunch. |
| D24 | Lock-screen voice beta | Opt-in and explicitly start call; lock phone, verify mic state, command + spoken reply, interrupt, unlock, stop. If iOS suspends/limits recognition or model, record failure; do not claim locked operation. Default opt-out must stop on background. |
| D25 | Security and privacy | No mic/camera before consent, no capture after stop, no raw file recording, no transcript persisted, no unapproved data writes, invalid model/Watch payload rejected, local history protected, data deletion works as described. |
| D26 | Performance/battery | Real iPhone 30 min manual, 30 min voice, 15 min form+voice; Instruments Time Profiler, Allocations, Energy Log, thermal state and battery. Record device/iOS, p50/p95 latency, peak memory, drain, count errors. Test interrupted/low-power use. Establish release thresholds with measured baselines. |
| D27 | Accessibility | VoiceOver labels, focus order, Dynamic Type largest sizes, contrast, reduce motion, small/large iPhone and iPad layout, manual alternative to voice/camera, Watch controls. |
| D28 | Release | Review current police source/RepDB license, privacy policy, icon/screenshots, metadata and Apple capabilities, no unresolved critical defects. Archive integrated scheme and perform App Store validation only with explicit user approval. |

For each row record build version, device/OS, steps, observed result, Pass/Fail/Not Run, severity, fix, and retest. Never mark a hardware test passed based on a portable unit test. No public submission or purchase without the owner's approval.
