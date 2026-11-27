# Redesign verification record — in progress

This is a working evidence record, not final acceptance or visual approval.
Branch: codex/native-daily-briefing. Baseline: a45b68e.

## Completed evidence

- Baseline native package suite: 47 passed.
- Expanded native package suite: 59 passed, zero failures
  (native/artifacts/redesign/stage2-tests.log).
- Generated project: four targets, 173 PBX objects, reproducible generation and
  plist/scheme/source-membership validation passed.
- New SwiftUI files pass Swift frontend syntax parsing.
- Stage 1 all-target simulator build passed; original log retained as
  stage1-build-passed.log. First native Today capture retained as stage1-today.png.
- Stage 2 build compiled the new SwiftUI screens without reported source errors,
  then Xcode exited 75 with BUILD INTERRUPTED and operation stacks. Full log:
  stage2-interrupted-build.log. This is not a passing build or observed app crash.
- Device Hub listed the paired iPhone 16 Plus and dedicated Daily Briefing QA
  simulator. Deployment attempt detected transport localNetwork, then exited 75 after its
  full 15-minute Xcode wait: PENDING, another project is still using Xcode.
  Signed compilation, signing checks, install and launch were not reached.

## Implemented, awaiting interactive acceptance

- Exactly two destinations, compact glass dock, gear/date chooser, seven dates,
  local +14-day limit and saved historical-date selection.
- Exact elapsed-minute timeline with narrow rail, overlap lanes, wake/sleep
  endpoints, single current-day progress dot and photographic event cards.
- Local block editing/deletion, confirmed move/resize handles, native calendar
  editor with explicit Save, recurring-series artwork identity, permission guards.
- Reminders add/edit/complete/search, explicit duration estimates, read-only and
  revoked-access handling. No automatic reminder writes.
- Suggestions bounded by routine, future deadlines, quiet hours, busy time,
  actual travel and separate buffers; review/edit/accept/dismiss; deduplication.
- Two-column module grid, library previews, add/remove/resize/reorder/reset,
  accessible actions, persisted configuration and empty state.
- Settings hierarchy, Essentials/Immersive themes, private local photo import,
  crop/position/darkness/saturation/blur/tint/icon and artwork precedence.
- Real MapKit route estimates from explicitly entered addresses, mode/buffer,
  cancellation protection and explicit unknown/error/overlap states.
- Existing source, audio, archive, notification, credential, privacy, recovery,
  WidgetKit, Watch, App Intent and Live Activity controls remain reachable.

## Visual comparison

Reference 01 is canonical; timing geometry and two-tab/gear requirements override
its approximations. Stage 1 screenshot showed incorrect Workout artwork, dimmed
preview dates, dark dock labels, missing compact-card times and Sleep under dock.
Corrections are implemented, but need a new native capture. Work height remains
exactly 3x a 90-minute event; gaps are actual elapsed time rather than mockup pixels.
Generated bundled event photography approximates the reference because standalone
mockup photos were not supplied; see Artwork/PlannerPhotos.md. The default is an
abstract blue gradient, never the optional scenic themes. Owner review remains
required before declaring visual approval.

## Outstanding checks

- Full successful stage 2 simulator and signed device builds.
- New Today/Briefing/Settings/event detail/dashboard-edit screenshots and direct
  visual comparison; Dynamic Type, VoiceOver, contrast and reduced-motion checks.
- Manual taps, dates, local save/edit/relaunch persistence, denied/revoked source
  paths, offline relaunch, suggestions and dashboard configuration persistence.
- Cold-only intro and in-place upgrade checks on the updated physical app.
- Actual installation, launch and 20-second process survival, then branch publish.
- XCTest UI startup remains separate from manual evidence; no new UI suite has
  been claimed as passing.

## Integration and device limitations

Logbook has no verified shared habits export contract, and its app-link registration
needs verification. Habits remain unknown, never fabricated completion. FlightBridge
has no authorized workplace feed. Existing WeatherKit capability remains disabled;
mail/sports providers remain disconnected. Real accounts, notifications/background
execution, Watch installation/transfer/complications and long-term stability require
separate physical verification. Do not imply these passed from core unit tests.

## Preservation

Stable bundle/team/App Group/Watch identifiers, entitlements, approved icon,
Opening.mp4 and native launch screen remain unchanged. Existing preferences merge
additively; unknown nested planner versions and invalid dates use recovery instead
of being discarded. No uninstall, simulator erase, credential change, production
change, global cache clearing or unrelated-process termination performed.

## Published checkpoint / deployment outcome

Implementation: 4e5810e0837c91731335f0f9e9a5d395024007b5 on
codex/native-daily-briefing, published through the GitHub connector with exact
file-tree SHA verification and clean local-branch alignment. No merge or
production change. The current application on the phone was not replaced by
this redesign attempt. Updated physical-iPhone readiness is unconfirmed until
signed build and launch succeed. Deployment log:
native/artifacts/redesign/stage2-deployment.log (exit 75).

No Daily Briefing build/deployment remains running. Another project's Logbook
FullSuite held the Xcode slot. Resume after that job finishes; preserve the
shared lock and do not terminate it or reset simulators.
