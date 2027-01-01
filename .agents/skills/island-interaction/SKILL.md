---
name: island-interaction
description: Design or debug Tide Island's morph animation, keyboard and pointer behavior, color scheme/wallpaper browsing, locale, typography, and rendering performance.
---

# Island visual and input behavior

The target is a single Dynamite-inspired pill, not a separate dock/menu.
Overview is horizontal: clock/date left, workspaces center, media right.
Below, labeled Search/Wallpaper/Theme/Timer/Controls route to internal
pages. Responsive stacked labels and a mini workspace target fit compact
outputs without changing the overview 612×134 target. CC is taller and scrollable. Use current tokens/theme, not invented
pixel-perfect claims; previews measured from video are only estimates.

Capture dots appear only for active known mic/camera/screen resources, using
contrast-adjusted green/red/amber and accessible kind names; no allocated
placeholder when inactive. Existing clock/timer and fixed reserve must fit;
clamp narrow outputs without overlap. Hover active dots opens overview even
when optional peek is enabled; active-only rows show safe application.name
when native unlock gate confirms, otherwise localized generic text. Details
clear on leave/lock/ambiguity; dots remain DND-independent. Use existing
morph/no extra popup and preserve explicit page/notification/OSD priority.

## Morph, input and priority

- One outer clip and one clock; keep page geometry target-sized, reveal
  inside the moving clip. Don't bind the same animated property to its
  own geometry; animate progress/position/size/radius reversibly.
- Width/height envelope fixed; only pill animates. Align Region.item
  and top-corner/radius properties with clipping pill (including notch).
  Never capture clicks outside. Real compositor acceptance is separate.
- Retarget motion from the current rendered pose if keys/wheel arrive
  during an animation. Never queue stale transitions, snap to a prior
  index, block input waiting for an animation, or animate a hidden page.
  Keep selected identity independent of presentation-only animation.
  Esc/back and opening another mode cancel or hide animation safely;
  previews never become backend writes through animation completion.
- Carousel motion uses one continuous cursor and a bounded virtual pool (seven slots).
  Visible identity must remain stable while travelling; recycle a slot
  only when it is out of sight. Keep logical wrap/selection independent
  of the finite presentation for tiny lists. Derive size, position and
  emphasis from distance to current cursor; keep edge fog stationary.
  Release undisplayed imagery and do not allocate per full list entry.
  Wallpaper refresh may prepend the newly applied native current image or
  shrink/reorder the list. Reconcile focus by path and calculate its fresh
  index from the new model; a stale derived binding can lag the change signal.
  Rebase the virtual cursor only on changed path order/count (or opening);
  identical-order metadata refresh must not disrupt ordinary glide. Preserve
  deliberate later preview while an earlier commit is pending; apply path only.
- Hover opens collapsed→expanded (optional peek). Leave debounces; if
  narrow explicit destination leaves the click outside, protect through
  Theme.motion+32ms and then entry grace (default 3s); settled entry
  restores ordinary 850ms panel leave. Unentered unpinned panels should
  not get permanently stuck. Pin persists across explicit pages, clears
  on collapse.
- Launcher, theme and wallpaper browsers are keyboard-driven and must
  remain open while selecting by keyboard/scroll rather than triggering
  pointer-leave dismissal. Use OnDemand focus for deliberate interactive pages, None
  when resting/hover/OSD/banner. Esc/back/focus loss are dismissal routes,
  never an exclusive keyboard grab. Hover-only overview has no keyboard
  focus; explicit global open-page shortcuts enter controlled pages.
  Launcher tools are Tab/Space/Enter accessible; native handoffs marked ↗.
  Picker Back/settled Esc returns to its actual parent (launcher or overview),
  or collapsed for direct desktop shortcuts; overview return outside uses bounded entry grace.
  Escape must work during destination
  reveal and after; workspace arrow activity and successful notification-preview switch keyboard
  activity in Control Center postpone normal idle dismissal without making
  either panel permanently open or prolonging the notification lease. Keep workspace UUID/app ID
  stable across asynchronous model changes; no implicit replacement target.
- Explicit page/pin/active hover/handoff wins over passive transients;
  OSD wins over the pending current notification, whose TTL keeps running.
  Notification preview is icon + native summary/body, not a visible app
  label or guessed sender. PlainText; title one line, body up to two,
  both use the actual idle clock display font, 15 logical px, DemiBold and
  0.35px letter spacing; TextMetrics inherit the rendered label fonts.
  Follow system font/scaling.
  Height 78 px, TextMetrics width 248–560 capped by screen. Do not measure
  animated/laid-out width (binding loop). Generic cue if content unavailable.
  Click history, dismiss preview not native notification. Clear content
  immediately on dismissal/unsafe, expiry restores base without held-hover
  reopen. No additional window, keyboard capture, actions or URL activation.
- Handoff: collapse and clear focus, wait morph, open allowlisted Noctalia
  panel. Cancel stale queued request if user intentionally reopens.

## Keyboard-first selectors

For a theme/wallpaper browsing redesign, focus navigation and wheel/keys
are selection or preview only. Arrow navigation should keep current item
visible. Commit only on explicit Enter or an Apply control; Escape/back/
focus loss cancels preview and leaves effective Noctalia settings intact.
Don't silently write on index, focus, hover, scroll or model-load changes.
Distinguish local preview state from actual confirmed Noctalia state; load
real swatches/photos, and preserve existing external Noctalia fallback.
Any temporary palette preview is local to the Island, fades between
presentation roles, and is withdrawn on cancel; never overwrite live
palette files. Sync actual selection/readback on external Noctalia
theme/wallpaper updates without accidentally committing the selected
preview. Effective source can differ from configured generator because
a wallpaper favorite may override the scheme; trust actual readback
after external changes/commit, don't rewrite favorites to force a match.
Carousel fade is a spatial, fog-like gradient at the viewport edges,
not reduced opacity on the whole neighboring card or on the selected
image. Keep the center/selected image opaque and legible; fade only the
edge-local region, using the live palette surface or a verified mask.
Don't conflate this with a local palette color transition. Check a solid
swatch at center vs edge in rendered pixels, and distinguish software
preview clip fallback from native compositor behavior.
Power actions are distinct:
irreversible choices require explicit confirmation.

## Locale and palette

- Use I18n.tr/format/digits/date/clock for every UI/accessibility string,
  calendar, numeric, calculator and timer rendering. Honor LC_ALL,
  LC_MESSAGES/LANGUAGE/LANG, LC_TIME and LC_NUMERIC; en_US→English,
  vi_VN→Vietnamese, unknown language→English with regional formats.
  Keep user's 24h HH:mm preference. Don't hardcode a locale in Theme.
- Theme reads generated Noctalia Qt6ct/QColor roles and KDE scheme from
  XDG config/data locations, watches file changes and tolerates atomic
  rewrites using last valid palette; SystemPalette fallback if absent.
  Every UI role (surface/card/stroke/text/accent/alert/media) derives
  from live roles/contrast; only a user-selected accent override differs.
  Wallpaper-generated scheme updates automatically with Noctalia's
  generated files; named scheme stays until user changes it.
- Qt6 palette vector declared order is WindowText, Button, Light, Midlight,
  Dark, Mid, Text, BrightText, ButtonText, Base, Window, Shadow, Highlight,
  HighlightedText, Link, LinkVisited, AlternateBase, NoRole, ToolTipBase,
  ToolTipText, PlaceholderText, Accent. Preserve parsed positions and
  KColorScheme active section; don't overwrite it with inactive Header.
- Builtin dots are exact documented Noctalia scheme values; current
  role dots live; wallpaper-generated dots come from local preview
  output, unavailable means empty not guessed colors. Theme preview
  must not persist anything until commit.
- Installed font fallback only; in-repo vector glyphs without installed
  icon/Pua fonts. Use meaningful small labels ≥12 logical px and body/label
  tokens 14/13; preserve size hierarchy and compact spacing. Do not
  fetch restricted fonts or font packs.

## Performance hot paths

Keep image sources and delegates only when shown (retain through outgoing
fade), run progress refresh/animations only visible and active. Release
hidden wallpaper thumbnails. Countdown recomputes deadline and sleeps
to next second boundary, not continuous 200ms ticks. Prewarm native
DesktopEntries once at shell construction; coalesce valuesChanged via
Qt.callLater, filter/sort snapshot only when launcher active. This fixed
the measured cold ~320ms callback gap; don't reintroduce per-entry sort.

Measure animation cadence without capture first; VFR/video capture
overhead is separate. QtTest synthetic input and frame samples verify
logic/geometry, not physical compositor FPS. Don't optimize by dropping
features, blocking interaction or changing user-selected animation
without evidence. See [island-test-release](../island-test-release/SKILL.md).
