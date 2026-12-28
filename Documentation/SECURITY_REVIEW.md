# Security and privacy — scoped source review

Performed in Linux: static preflight, portable input/state tests, project/manifest lint. No Apple-device audit, independent penetration test or signed-binary review was performed. No app is hacker-proof.

| Boundary | Controls in this revision | Remaining verification |
|---|---|---|
| Voice / camera | Explicit voice session; foreground camera requires explicit touch or voice consent; no raw media recording API; frame analysis in memory; camera stops when backgrounded or movement changes. Locked audio is opt-in and applies only to an active call. | Permission denial/revocation, audio/camera interruption, microphone indicator and background capture tests. |
| Generative AI | On-device Apple model, bounded prompt/context/session, guided generated schema and allowlisted proposal tools. Direct workout actions, confirmations, camera consent, safety response and history writes are not delegated to the model. | Adversarial natural prompts, malformed output, cancellation/timeout, hallucination and safety evaluation on actual model. |
| Local storage | Existing protected history path and legacy compatibility retained; validated Watch data and duplicate IDs. Preferences/templates and Watch draft use local UserDefaults; no secrets needed. | Confirm device file protection, lock-state availability, data backup policy and deletion behavior. No full storage encryption audit. |
| Watch sync | Explicit opt-in, bounded payload length, validated durations/reps/weights/names and IDs; no audio/video/transcript data. | Pair/unpair, disabled transfer, duplicate/replayed payload, corrupted data and privacy tests. |
| Apple Health | Explicit permission, local workout type/time, queued export and sync identifier, no fabricated measurements. | Authorization/signing and actual idempotency under retry; exported data deletion separate. |
| Dependencies / release | No new package/server; .gitignore retains secret/certificate exclusions; static scan no common embedded private keys/token patterns. | Audit signed binary, signing profiles, developer account, entitlement/privacy disclosure and license requirements. |

Static script `Verification/check-project.py` is a narrow pattern scan, not proof against vulnerabilities. Do not store API keys in source. Retain no user recordings or share private fitness transcripts for debugging. Validate and test with real devices before distribution.
