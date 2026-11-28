# Daily Briefing development

Keep native work on codex/native-daily-briefing. Preserve existing uncommitted
work and all app data, capabilities, scheduling and credential protections.

After application changes, conclude with `python3 ci/deploy-iphone.py` on this
Mac. It validates the generated project, runs native package tests, builds and
signs all four embedded targets with the existing Apple Developer team, installs
the update on the paired iPhone 16 Plus, launches it and verifies 20-second
process survival. Review the logs under native/artifacts/iphone-deployment.
Report each failed stage honestly. Fix build failures before deployment.
Simulator/UI QA can supplement deployment without blocking an otherwise valid
device build unless it identifies a failure that directly prevents deployment.

Use the paired phone over Wi-Fi when CoreDevice exposes a wireless connection,
with USB as fallback. The script uses the stable device identity on either
transport. Exit 75 means deployment is pending; report it and rerun when the phone
is available. Do not claim successful deployment from a build alone.

Keep com.dailybriefing.7hl7y5sp24 and its matching widget, Watch, App Group and
background-task identifiers stable so updates preserve data. Automatic signing
uses team 7HL7Y5SP24. Make durable project changes in native/generate_project.py
and regenerate checked-in output. Never strip entitlements to make signing pass.

Documentation-only changes skip deployment. The script skips identical app
sources after successful deployment. Use --initial only for an explicit initial
installation or requested reinstall. Install updates in place; never uninstall,
erase, reset data or change credentials. Physical Watch installation and real
provider integrations require their own verification. Keep private device logs,
profiles, credentials and build products out of commits.

Commit and push when authorized by the current task. Merges, production changes
and TestFlight uploads require separate authorization.

Use the shared cross-project lock at /tmp/codex-xcode-deployment.lock (override
with CODEX_XCODE_LOCK). The deployment script waits for this lock and existing
Xcode jobs for up to 15 minutes, then reports pending. Keep builds in this
project's DerivedData. Limit local Xcode builds to two jobs (`-jobs 2`), as
enforced by the deployment script, to avoid compiler process exhaustion. Never terminate another project's process or clear
global caches. Other projects must adopt the same lock to coordinate future jobs.

Approved Daily Briefing artwork is native/Artwork/DailyBriefing-approved.png.
The approved opening video is bundled unchanged at
native/DailyBriefing/Resources/Opening.mp4. Preserve these originals. Use opaque
square icon artwork without manually rounded corners. Ask the user before
assigning any of the other supplied icons to apps when their mapping is unclear.
