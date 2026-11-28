# Daily Briefing — Codex implementation handoff

Implement the approved native iOS redesign described in SPECIFICATION.md and verify against ACCEPTANCE.md. Read all three documents and visual-references/ before editing. This is an in-place upgrade, not a new app. The owner expects close visual fidelity, feature preservation, and deployment to their existing iPhone.

## Execution order
1. Audit the actual repository, AGENTS.md, current branch and dirty changes; preserve unrelated work. Inventory all targets, entitlements, integrations, data stores/migrations, deep links, notifications, scheduled briefings, widgets, Watch capabilities, launch animation and deployment scripts. Record baseline builds/tests and known failures. Inspect actual implementation rather than assuming a feature exists from this document.
2. Establish a shared design system and implement Today using reference 01. Verify screenshot and exact time geometry before proceeding.
3. Implement Briefing, widget detail routes, customization and settings. Preserve existing services and connect new features using supported contracts. Do not invent data or credentials.
4. Add intelligent planning, adaptive appearance and artwork persistence; implement available integrations, expose honest unavailable states for blocked ones. Migrate existing data safely and preserve existing functionality.
5. Run regression tests and visual comparisons, then build/sign/install over the existing app using the existing deployment workflow. Commit and push relevant changes, excluding secrets. Report precise results and remaining limitations.

Work in reviewable increments. Do not spend time redesigning unrelated functionality. If usage is interrupted, record completed work and next steps in a repository handoff file. Do not ask the owner for routine implementation choices; ask only for genuinely blocking permissions, unavailable assets or consequential product decisions. Never silently remove a feature to get a green build.

## Reference priority
- 01-approved-today.png: canonical visual reference, except sample clock/geometry inaccuracies and the old five-tab dock. Replace the dock with Today/Briefing only; top-right gear replaces the menu. Keep all other approved visual traits.
- 02-briefing-style-reference.png: glass visual language only; its aviation/Crew content and extra top tabs are superseded by the written Briefing requirements.
- 03-earlier-briefing-layout.png: right-hand screen is a secondary layout reference; no mountain header or duplicate navigation. Left screen is obsolete.
- 04/05: optional theme appearance references, NOT alternative layout dimensions. Preserve the canonical narrow rail and wide events. Default remains abstract, not photographic.
- 06: supplied original intro video reference; preserve current approved icon and intro behavior, do not replace without reason.

Mockups contain fictional sample data and visual approximations. Written timing, navigation, content and integration rules supersede conflicts. Do not rasterize a mockup into an app screen. Build native interactive controls and reproduce the design with actual layout and licensed/bundled artwork; extract no device bezel or screenshot text into assets.
