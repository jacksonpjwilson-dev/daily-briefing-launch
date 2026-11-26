# Approved Daily Briefing media

DailyBriefing-approved.png is the exact supplied glass newspaper artwork.
The iPhone AppIcon is an opaque 1024 × 1024 square produced by a centered
941 × 941 crop of that 941 × 1672 image and proportional resampling. The entire
newspaper remains visible, with the existing blue background filling every
corner. The image has no manually applied rounded mask.

The exact approved MP4 is preserved and bundled as
../DailyBriefing/Resources/Opening.mp4. Its measured duration is 3.041667 seconds,
at 720 × 1264. OpeningFrame in the asset catalog is its extracted first frame.
Both the native launch screen and playback use a full-frame aspect-fit poster
over an aspect-fill background made from the same frame. This preserves the
newspaper on taller displays and fills unused space with matching artwork.

The video plays once per app process. Background interruption completes the
opening; foregrounding does not restart it. Decoder failure or a six-second
startup deadline dismisses the poster into the app. Playback ends naturally
at the supplied video's duration, followed by a 0.25-second fade into the app.
