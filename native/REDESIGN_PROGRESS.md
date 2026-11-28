# Approved redesign progress

## Current release status — November 28, 2026

The redesign is now installed in place on the paired iPhone 16 Plus over
localNetwork (Wi-Fi). Project validation and all 59 package tests passed. The
signed device build completed for iPhone, widgets, Watch and Watch widgets;
strict deep codesign verification passed. Icon/video/native launch screen checks
passed. Installation and launch succeeded; the exact launched PID survived the
20-second deployment check. The approved opening animation was also observed
on a separate cold relaunch, and that process remained running. The viewer then
showed another app, so Today visual confirmation is still outstanding.

Installed application source checkpoint: 6848daff88af9ee1547b02e357e630f28d7029e5;
version 1.0 (1), stable bundle com.dailybriefing.7hl7y5sp24. No uninstall or data
reset. Logs are private/uncommitted under native/artifacts/iphone-deployment.

The first device build failed to spawn swift-frontend with Resource temporarily
unavailable. Its log is build-resource-limit.log. Added -jobs 2 to the reusable
deployment script; the retry succeeded. Current outcome: release-retry.log and
last-success.json. Earlier pending/interrupted records below are historical.

Remaining work concerns visual/interactive acceptance, provider integrations and
physical Watch verification, not installation. Do not claim comprehensive UI QA
from process survival. No app source changed during or after successful deployment.

## Task and baseline

Branch codex/native-daily-briefing, baseline a45b68e. Working tree was clean.
Approved package extracted unchanged under native/Design/Daily_Briefing_Codex_Package.
Read START_HERE.md, SPECIFICATION.md, ACCEPTANCE.md and inspected all five PNG
references. The MP4 reference is byte-identical to the approved bundled intro,
whose duration, first frame and playback were verified during the preceding task.

Specification overrides outdated five-tab docks and aviation-centric mockups.
No design approval is implied by implementation or installation.

## Existing functionality inventory

- Four targets: iPhone DailyBriefing, DailyBriefingWidgets, DailyBriefingWatch,
  DailyBriefingWatchWidgets. iOS 17 / watchOS 10 minimum. Team 7HL7Y5SP24.
- Stable bundle com.dailybriefing.7hl7y5sp24 and matching group, Watch identifiers
  and background task. Approved AppIcon, Opening.mp4, launch storyboard preserved.
- SwiftData history V1-to-V2 migration; checkpoints, interrupted-run recovery,
  corrupt/future payload preservation, backups, retention with pinned/recovery
  exceptions. Optional CloudKit container remains disabled pending configuration.
- Versioned preferences.v2, preferences.v1 migration, last-good/recovery originals,
  consent and source-version invalidation, annotation ledger for read/pin state.
- EventKit selected calendars/work calendar, read-only native event viewer,
  manual shift overrides, overnight and next-day targets, calendar/timezone refresh.
- Incomplete Apple Reminders retrieval. Add/edit/complete is new redesign work.
- Local notification scheduling, quiet hours, deduplication/replacement, notification
  taps, opportunistic BGAppRefresh. No deployed APNs/generation server.
- WeatherKit adapter exists but capability flag is false; RSS BBC and configurable
  topics; NOAA METAR/TAF; honest disconnected email/sports adapter boundaries.
- Optional consented HTTPS AI and health reporting. Keychain credentials scoped
  by HTTPS origin/service, update/read failures protected. No credentials touched.
- Speech play/pause/resume/next/stop, voice/rate, sharing, source links, section
  refresh, read/pin, searchable privacy-filtered archive and recovery controls.
- Home small/medium/large and Lock Screen circular/rectangular/inline WidgetKit,
  privacy gates and expiry timelines; shift Live Activity/Dynamic Island.
- WatchConnectivity cached privacy-filtered snapshot, Watch UI/complications.
- App Intents/Siri next appointment, open section and refresh; dailybriefing://
  routes schedule/weather/tasks/sports/etc. Existing destinations must survive.
- No HealthKit entitlement or implementation in Daily Briefing.
- Logbook has logbook://training, food, history, checkins, settings routes and its
  own sandbox/App Group JSON. No authorized cross-app habits export contract.
  Do not read another sandbox or broaden entitlements. Show unknown and open
  Logbook with fallback until a supported data-sharing contract exists.
- No FlightBridge authorized data adapter found in this repository or inspected
  local HQ Swift sources. Keep optional, disconnected and explicitly configured.

Baseline evidence: prior signed device build, all four targets and 47 package
tests passed; app installed in place on iPhone 16 Plus, Today visible and intro
cold-only behavior verified. Fresh baseline regression run is pending. Earlier
XCTest had stalled before first test; CoreDevice recording unsupported on phone.
Screenshots and Device Hub viewing work. Git CLI lacks push credentials; connected
GitHub app can publish SHA-verified blobs/tree and guarded branch update. Keep
local branch aligned only after identical-tree verification.

## Stages and current state

1. Inventory/package review complete. Baseline 47 package tests passed. Shared
   design system and exact Today geometry built successfully for all four
   simulator targets. Native capture: native/artifacts/redesign/stage1-today.png.
2. First Today screenshot compared to reference; corrections implemented for
   dock contrast, rail labels, compact durations, Workout artwork and default
   scale. A second build/capture is pending the shared Xcode queue.
3. Dashboard, library/resize/reorder, settings, themes, local artwork and detail
   routes implemented and connected. Selected dates use matching saved snapshots.
   New SwiftUI components are awaiting full Xcode compilation and visual QA.
4. Explicit local blocks, native EventKit editor, reminder CRUD, suggestions with
   review/dismiss, move/resize handles, MapKit routes/buffers implemented. All
   saves require user action. Validate interactive paths before deployment.
5. Expanded package suite passed 59 tests, including recovery/version, explicit
   durations, deadlines, stable series and grid ordering. No redesign deployment yet. Implementation checkpoint 4e5810e is published with acceptance explicitly pending.

## Resume exactly here

The full stage 2 build compiled new screens without source errors, but Xcode
returned 75 / BUILD INTERRUPTED. Its log is stage2-interrupted-build.log; the
original passing build is stage1-build-passed.log. The incremental retry wrapper
was canceled while waiting (only our Python wrapper; no Xcode process killed).
The required python3 ci/deploy-iphone.py detected the iPhone over localNetwork,
then waited 15 minutes for existing Xcode jobs and EXITED 75: PENDING, another
project is still using Xcode. Log: native/artifacts/redesign/stage2-deployment.log.
Logbook FullSuite was still active. No Daily Briefing job remains running.
Signed build, signing verification, install and launch were NOT reached. Local
Swift package runs need escalated compiler cache access; sandbox-only invocation
failed before tests. stage2-tests.log holds 59 passing tests.

Check that Logbook has released Xcode before starting ONE incremental build
under the shared lock with RedesignSimulator DerivedData and jobs=2. Capture Today,
Briefing, Settings, event detail, dashboard edit mode; compare native screenshots
with approved references. Verify permissions/offline/persistence/interactive
editing, suggestions and dates. Run final package tests and signed deployment
via python3 ci/deploy-iphone.py, inspect exact logs/process survival, commit/push
scoped changes excluding private logs/artifacts/DerivedData. Never deploy a
known uncompilable or temporary placeholder screen. Keep originals unchanged.

Dashboard/event settings are additive through preferences.v2 merge defaults.
Planner nested schema is version 1; unknown versions use existing recovery path.
Series artwork now uses stable calendarItemIdentifier with legacy fallback.
No calendar, reminder or app data has been erased or reset. Artwork prompts and
substitutions are documented in native/Artwork/PlannerPhotos.md. DEBUG-only
-planner-preview is in-memory and does not seed real events.

Remaining integration blockers: no Logbook sharing contract/registered route
verified, no authorized FlightBridge feed, WeatherKit disabled in existing
capability configuration, real mail/sports providers disconnected. Keep these
states honest. Watch installation/real provider checks need physical verification.

## Acceptance / known decisions

- Timeline requires actual minutes with 270:90 = 3:1 card heights even where
  canonical image geometry differs. Narrow rail 18–20%, real gaps, endpoints only.
- Default remains abstract blue. Two tabs only. Existing archive/settings/provider
  screens remain reachable from the gear and module detail routes.
- New data storage must be additive and retain existing preferences/history.
- Do not present mockup fixture or missing habits/FlightBridge data as live.
- Owner screenshot review is required before declaring final visual approval.

## Continuation checkpoint — Nov 27

Stage 1 simulator build succeeded for all four targets. Baseline 47 and stage 1
54 package tests passed. Native screenshot stage1-today.png captured from the
dedicated Daily Briefing QA simulator; a launch command timed out at 120 seconds
but the process subsequently launched and screenshot succeeded. Treat that
timeout as environment latency, not an observed application crash.

Screenshot corrections implemented: Workout category matching, white dock
labels/dark glass, selected-date contrast, compact event duration labels, rail
time fitting, default scale and miniature car artwork. These await a new capture.

New dashboard, event/reminder editors, settings hierarchy, module details and
artwork controls exist and are now connected to the shell. Regenerated project
contains 173 objects. Build is in progress under shared lock. No deployment or
commit of this redesign yet. Approved icon/video remain unchanged.

Remaining acceptance work: compile/fix new views; selected-date source isolation;
permission revocation and reminder edits; actual suggestions UI and confirmed
move/resize gestures; recurring-series artwork identity; travel cancellation;
unit/regression tests; screenshots Today/Briefing/settings/event/edit mode and
comparison; signed deployment and process survival; commit/push. Missing Logbook
sharing contract and FlightBridge provider remain explicit unavailable states.

## Simulator smoke invocation after a successful build

The smoke script now honors CODEX_XCODE_LOCK, waits for other Xcode jobs (15 min
maximum, pending=75), supports DAILY_BRIEFING_SIMULATOR_ID,
DAILY_BRIEFING_SIMULATOR_APP, DAILY_BRIEFING_LAUNCH_ARGUMENTS and
DAILY_BRIEFING_SIMULATOR_ARTIFACTS. Use the dedicated Daily Briefing Local QA
simulator and the RedesignSimulator app bundle; never reuse Logbook's simulator.
Python AST and Swift frontend syntax checks passed. These do not replace Xcode
type checking or UI verification. Preserve stage1-build-passed.log as baseline.

## Latest outcome and next work

Implementation checkpoint published and local branch aligned to identical tree:
4e5810e0837c91731335f0f9e9a5d395024007b5. This document-only follow-up records the
queue result and does not require another deployment. No app source changed
after the checkpoint's 59-test result and partial compilation.

Next: obtain a full successful incremental simulator build; capture corrected
Today, Briefing, settings, detail and edit mode; verify taps, date-specific content,
local data entry/persistence and offline relaunch; inspect compact commute-module
labels and historical/current audio wording during visual QA. Confirm source
permission revocation and native edits. Run separate Watch scheme if needed,
then rerun the existing deployment workflow when Xcode is free. Do not rerun an
identical queue against the same still-active Logbook job without a state change.
No new XCTest UI run was started; manual UI results remain separate and pending.
