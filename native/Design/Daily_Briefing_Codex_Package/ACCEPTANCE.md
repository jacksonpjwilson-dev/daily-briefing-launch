# Acceptance and regression checklist

## Baseline (before edits)
- Record repository/branch/commit, dirty work and all app/extension/Watch targets, capabilities, storage, integrations, notification routes and user-facing features. Record tests and baseline failures; do not hide or weaken tests to pass.
- Capture existing screen and feature inventory, including existing scheduled briefing delivery, widget families, Watch workflows and opening video. Record exact known limitations and preservation approach.

## Visual acceptance
- Capture native iPhone screenshots of Today and Briefing, plus settings, event detail and widget edit mode. Compare Today side-by-side with reference 01 and Briefing with reference 02 style + written module list. No mockup device frames in app. Check narrow 18–20% rail, wide photographic event cards, no default landscape, matching sans-serif, glass, selected state, two-tab dock and top gear. Document deviations and rationale; seek owner review of screenshots before declaring visual approval.
- Test morning/midday/dusk/night and overcast fallback, presets, custom photo and event artwork, text legibility, Dynamic Type, VoiceOver, reduce motion, contrast and safe areas. Theme switching does not alter timeline coordinates or card layout.

## Functional tests
- Timeline fixture: 06:30–23:00, commute 09:22–10:00 (38m), work 10:00–14:30 (270m), workout 18:00–19:30 (90m), dinner 20:00–21:30 (90m). Verify work card height is 3x workout, identical workout/dinner heights, proportional gaps and alignment of all start markers. No wake/sleep cards, no hourly markers. At 09:41 progress inside commute, green fill only to dot; test before/after boundaries and foreground refresh. Test days with zero, 2–3, 5+ events, overlap, short event, overnight shift, DST/timezone and edit flows.
- Date strip shows 7 dates, past navigation, today jump, future limit +14 local days, no live progress on non-today. Commute road not a card, duration matches interval, no fabricated route/traffic, arrival buffer separate.
- Suggestion fits free slot; cannot overlap hard commitments or travel, accept/dismiss persists, no silent calendar writes, no duplicate events. Calendar read-only/edit permission paths tested.
- Briefing widgets show actual data or explicit unavailable state, detail routes work, add/remove/resize/reorder persists across relaunch, reset restores defaults, accessibility actions available. Test small/medium/large supported layouts and long labels.
- Habits: workout saved vs planned, food logging vs calorie adherence, supplement partial/full, sleep imported/manual, rest days and missing data. No duplicate records, stale state shown, date-specific values. Logbook deep link and fallback tested.
- FlightBridge: authorized shift-scoped records only; disconnected/stale/error states, no generic YKF substitution, no leakage of private operational info. Weather, mail, calendar and reminders test permission denied, revoked, offline, stale, failed sync, empty and connected paths. Never claim live connection from mocked tests.
- Appearance: per-instance/series/category artwork precedence, custom image persistence and deletion/missing-file fallback, theme persistence, no upload without consent.

## Existing features regression
- Compare feature inventory before/after; each previously working feature has passing check or documented blocker. Verify existing notification schedules, delivery and tap/deep-link behavior; don't duplicate scheduled notifications. Verify all existing WidgetKit families/configuration/timeline refresh/actions, Watch build/launch and existing sync/complications, background tasks, archive, audio, existing credentials and security boundaries. Verify Live Activities/App Intents/HealthKit only if present. Use physical device where simulator cannot validate entitlements/real accounts; explicitly state unverified items.
- Validate upgrade over installed app with existing data, bundle IDs and settings intact, no uninstall. Cold launch intro plays once, foreground resume doesn't replay; app icon unchanged. Check launch without immediate crash and basic interaction; longer-term stability separate.
- Run targeted unit/UI tests and existing suites; build all applicable targets and schemes. Report exact test counts, failures, baseline vs new regressions, CI and signed device results. No weakening assertions. Avoid declaring readiness solely from unsigned builds.

## Completion report
Provide: baseline inventory; implemented features; screenshots and comparison notes; integrations verified vs unavailable; tests/builds with exact outcomes; migration/preservation evidence; deployment status and build version; branch/commit/PR; remaining issues and owner decisions. If interrupted, persist this report and next steps in repo. Physical-device install is not a substitute for visual approval or full QA.
