# RestifEye — Capability Sheet

*What the product does and why it's better. Read aloud in interviews, pitches, listings. One page. Not documentation — this is the retrieval index.*

## One-liner

Break reminders for Linux (Windows in testing) that read the room instead of nagging you.

## 60-second version

RestifEye reminds you to rest your eyes and move, on a schedule that adapts to what you're actually doing. If you're on a call, it waits. If you're watching a film, it holds. If you already got up and walked away, it counts that and doesn't ask again. And the break clock only runs while you're actually taking the break — switch to another window and it stops, so it can never tell you that you rested when you didn't. When a break is genuinely due it warns you thirty seconds ahead, then shows one illustrated exercise to do. It works properly on Wayland, where most break apps quietly stop detecting whether you're at the computer at all. Everything is stored on your machine — no account, no telemetry, no server.

## Feature inventory

*Exhaustive. Nothing here gets pruned for brevity — small features are exactly what gets forgotten.*

**Scheduling that adapts**
- Two independent break cycles — short eye breaks (20-20-20) and longer movement breaks — that merge when they'd otherwise collide within minutes of each other. *Non-trivial: two interleavable cycles sharing one screen, one budget per cycle.*
- Meeting deferral: microphone or camera in use, or Do Not Disturb on, postpones a break for the whole meeting by default — with an optional 15 / 30 / 60-minute limit in Settings. *Non-trivial: camera/mic state read from PipeWire (and Windows ConsentStore), DND from gsettings; if a long break becomes due during a long call, it absorbs the pending eye break on exit.*
- Media and presentation pause: breaks hold while something on screen must not be interrupted. *Non-trivial: built on idle inhibitors rather than audio — video players, fullscreen browser video, slide tools and games take one, background music does not, so a playlist can't suppress breaks all day. Timers are not reset on resume: two hours of video is still two hours of screen time.*
- Natural-break credit: walking away, locking the screen or suspending counts as the break you were about to be asked for. *Non-trivial: away spans remember whether they were a lock or an idle, and can never be backdated before the last break ended — otherwise sitting out a break gets credited twice.*
- 30-second pre-break warning, always, before anything takes the screen. *Non-trivial: the warning is taken back down by whatever ends it — the break starting, a snooze, a skip, a pause, a film starting, work hours closing, a settings change. It is reconciled against the engine's live state every second rather than fired off events, so it can never be left sitting in your notification tray after the moment it was about has passed.*
- Snooze with a strict budget, tracked separately per break kind. *Non-trivial: one shared counter let a 3-snooze budget stretch to 5 by interleaving the two cycles.*
- Skip with its own budget of consecutive skips, reset by any break actually taken.
- Work hours and work days: it only runs when you want it to, including overnight windows that cross midnight. One button resets the window back to all day. *Non-trivial: a start time equal to the end time is read as "all day", not as a zero-length window, so there is no way to narrow your hours into a state where the app silently stops working and you can't tell why.*
- Timed pause from the dashboard — 30 min / 1 h / 2 h / 3 h / indefinite — on the wall clock, so "2 hours" survives a suspend.
- Crash-safe: the schedule is snapshotted and restored, so a restart doesn't hand you a fresh 20 minutes.

**The break itself**
- 60 illustrated exercises, drawn in code rather than shipped as assets, themed light and dark: 10 for the eyes, 42 bodyweight movement exercises, and 8 opt-in weight-lifting (dumbbell) exercises, every one with its own looping animation. *Non-trivial: the figures are posed by joint angles, so the same skeleton draws a side stretch and a plank; nothing is a picture file, so it stays crisp at any size and adds nothing to the download.*
- Three intensity tiers with a user ceiling — seated only, standing stretches, or anything you would do at home in your own room (planks, push-ups, skipping, floor work) — plus an opt-in Weight-lifting toggle and an "All exercises" browser to preview animations, steps, and mute/unmute exercises. *Non-trivial: a squat is impossible in an open-plan office, and an overlay suggesting the impossible teaches people to dismiss overlays.*
- "Can't do this exercise" opts an exercise out permanently and swaps in another.
- Windowed or full-screen breaks, your choice; strict breaks are always full-screen.
- Strict mode with a logged 3-second hold-to-escape, once the snooze budget is gone.
- The break clock only runs while you are actually on the break screen. Switch to another window and it stops where it is, then picks up where it left off when you come back — so a break you worked through is never recorded as one you took. *Non-trivial: no Linux compositor lets an app grab your keyboard, so no break app can truly stop you leaving. Rather than pretend otherwise, RestifEye makes leaving pointless: the time is still owed. Walking away from the machine entirely, or locking it, still counts as rest, so the honest cases are never punished.*
- Tells you why a break is not ending: the screen says it is paused, and after ten seconds away a notification with a "Return to break" button explains it — because you cannot see the window you walked away from.
- A break started from the tray ends back in the tray — the window goes back to whatever it was doing.
- Optional sound, one mechanism, one setting.
- Subtle "RestifEye by XernAI · xernaitech.com" link on every break screen opening the XernAI site.

**The tray icon that reads the day**
- An expressive face whose colour *and* shape track how the day is going: seven moods, from "taking your breaks" to "several breaks skipped". *Non-trivial: colour is never the only signal — every mood changes the eyes or mouth too, for colour-vision deficiency and monochrome tray themes — and the tooltip says the mood in words.*
- Judged on a rolling 2-hour window, not day totals, so a bad morning doesn't colour the icon until midnight and a good afternoon can earn it back.
- Asymmetric hysteresis: praise instantly, warn slowly. A single skipped break never turns the icon red.
- Drawn at runtime at five panel sizes, with a short acknowledgement pulse on change — never an idle animation.
- Full tray menu (Open / Pause / Quit) implemented directly over D-Bus.
- Detects GNOME's missing status area and offers to install the required extension in one click.

**Insight**
- Fully local screen-time and work-pattern tracking, recorded every second.
- Tells work from watching: time with a video, call or slide deck on screen is counted separately from real hands-on work. *Non-trivial: detected from idle inhibitors, and typing during a video still counts as work — otherwise a background film would swallow a morning.*
- "Shape of your day": a 24-hour timeline of what each hour was actually made of — working, watching, idle, away. *Non-trivial: totals answer how much; only this answers when, so the late start, the lunch gap and the evening that ran on are visible without reading a number.*
- Deep-work runs: how many unbroken stretches passed 25 minutes, not just the single longest.
- Busiest hour, and how much work landed before 07:00 or after 22:00.
- Compares today with a typical recent day, over the hours that have actually finished on both sides. *Non-trivial: comparing a half-finished day with whole-day averages tells you you're behind every single morning.*
- Rests per hour actually at the machine — the number that says whether the schedule is being honoured, whatever the day's length.
- Weekly / monthly / yearly analytics: active time, idle, watching, away, at-computer, longest focus stretch, workday span.
- A rest score out of 100 for any week, month or year, broken into the four things that made it, with the one worth fixing next written out in plain words. *Non-trivial: it scores only resting — never how much you worked, because a long day is a fact about your job, not a failing.*
- Every figure compared with the same length of time before it, so you can see what is moving.
- A weekday-by-hour heatmap of when you are actually at the machine.
- Rule-based advice derived from your own rollups: late nights, screen time that is mostly video, days that never reach an unbroken 25 minutes, a start time that swings by hours, weekend work, and whether your break habits are improving or slipping. Capped at four suggestions — a page of a dozen failings is a page nobody acts on.
- Exercise log, break-compliance history.

**The Linux details nobody else got right**
- Wayland-native idle detection via Mutter's IdleMonitor, with a logind fallback.
- Single-instance: launching again presents the existing window instead of starting a second engine.
- Runs from the tray with autostart on by default — applied exactly once, never re-forced after you opt out.
- Ships as an AppImage with zero extra runtime dependencies (the tray and sound paths are hand-rolled rather than pulling in appindicator or an audio plugin), plus an RPM.
- Optional weekly update check against GitHub Releases. That is the only network call in the app.
- Settings shows the exact version and build you are running, read from the shipped bundle — so a bug report always carries the right version, and the update check compares against what is actually installed rather than a number someone forgot to bump.
- Upgrades that change the database are all-or-nothing and can be re-run safely. Killing the app mid-upgrade rolls back cleanly, and a database left half-upgraded by an older build repairs itself on the next launch instead of refusing to start — your history is never wiped to recover.
- If the app cannot start at all, it says so on screen with the error, the version and the database path, plus a Copy details button — rather than showing an empty window that tells you nothing.

**Windows (Microsoft Store, v0.4.0)**
- Installs from the Microsoft Store into the Start menu, updates itself, uninstalls from Settings; no installer, no warning screens.
- 15-day free trial run by the Microsoft Store itself (no card, and it cannot be restarted by reinstalling, because it belongs to the Microsoft account), then one payment to keep it ($29.99, launch sale $19.99). *Non-trivial: the app reads its own Store licence, so a trial that ends while RestifEye sits in the taskbar corner stops the reminders on time, even offline; the user's whole history stays readable.*
- A Buy button on the dashboard and in Settings opens Microsoft's own purchase window and shows the Store's price in the buyer's currency, with the sale price when one is on.
- Settings → About credits XernAI and opens xernaitech.com, so people can find the other XernAI apps.

**Windows (test build, v0.2.0)**
- The same app on Windows 10/11: one shared engine, screens and data; only the platform layer is new, and the Linux build still ships the same libraries and links the same system libraries as before. *Non-trivial: every OS-specific call sat behind an interface from day one, so the port is twelve small adapters rather than a rewrite.*
- Knows you are away from the last keyboard or mouse input, from a screen lock (Win+L), and from sleep and wake.
- Waits for meetings by reading which apps have the microphone or camera open — the same record behind the Windows privacy indicator — for Store apps and ordinary programs alike.
- Holds breaks during full-screen video, full-screen games and presentation mode, using the same signal Windows uses to hold back its own notifications. *Non-trivial: its own full-screen break would read as "a film is playing"; it recognises itself and never pauses its own break.*
- The tray face, drawn at the exact pixel size Windows uses at every display scale from 100% to 300%, with Open / Pause / Quit; comes back by itself if Explorer restarts.
- The 30-second warning as a Windows notification with Start now / Snooze / Skip, and a "Break paused" notice that stays on screen until acted on.
- A break can take the foreground even when another app is in front, so the break clock starts straight away. *Non-trivial: Windows normally refuses this to background apps and just flashes the taskbar.*
- On Windows a full-screen break stays in front through Alt+Tab, and the break keeps counting as long as it still fills the screen; uncovering the screen (Win+D, minimising) holds the clock, as on Linux. *Non-trivial: the check is "is our window the one at the centre of the screen", not "do we have the keyboard".*
- Starts with Windows, respects being switched off in Task Manager, and re-points itself when a newer copy is unpacked somewhere else.
- One copy per user: launching again shows the running window.
- Sounds from your own Windows sound scheme; silent if you silenced them.
- A plain daily log in `%APPDATA%\RestifEye\logs` (every component that started or failed, every break phase), so a bug report is one paste.
- Built, tested and smoke-run on Windows by CI on every push, and delivered only to a private repo — no Windows tools needed on the tester's machine.

## Competitive edge

*Checked against public docs, July 2026. Say "last I checked" when quoting these — they move.*

| | RestifEye | Stretchly | Workrave | Safe Eyes |
|---|---|---|---|---|
| Wayland idle detection | Mutter IdleMonitor + logind fallback | Electron idle; weak on Wayland | X11-era, effectively unsupported | Yes — `ext-idle-notify` (Smart Pause) |
| Waits for meetings | Mic/camera **and** DND, full meeting (optional limit) | Manual postpone; pauses on DND | No | Fullscreen-window rule only |
| Waits for video / presentations | Any app holding an idle inhibitor | No | No | Fullscreen active window |
| Credits a break you already took | Yes — logged as taken (idle, lock, suspend) | No | Idle resets the timer | Smart Pause stops the timer |
| Can it count a break you worked through? | No — the clock stops when you switch away | Yes | Yes | Yes |
| Ambient status without a window | 7-mood expressive tray face | Static icon | Static icon | Static icon |
| Illustrated exercises | 60 (52 + 8 opt-in weights), 3 tiers | Text ideas | Basic figures | Text instructions |
| Local-only, no telemetry | Yes | Yes | Yes | Yes |
| Runtime dependencies | None (AppImage) | Electron | GTK | Python + GTK |

Honest read: Safe Eyes is the closest competitor and is genuinely good on Wayland idle. The gap is *situational awareness* — it pauses on a fullscreen window; RestifEye reads mic, camera, DND and idle inhibitors, credits breaks you took by walking away, and never resets a timer just because you watched something. The second gap is honesty about the break itself: every one of these apps runs the break countdown on the wall clock, so alt-tabbing back to work still earns you a completed break. RestifEye's clock stops when you do.

## Numbers

- **361 automated tests** (89 added for the Windows and Store work, all running on Linux against fakes), `flutter analyze --fatal-infos` clean, pure-Dart engine core testable with no compositor, database or window.
- **1 Hz** deterministic engine tick; monotonic clock for all interval maths, wall clock only where wall clock is the right answer.
- **60** exercises across 3 intensity tiers (10 eye, 42 bodyweight movement, 8 opt-in weight-lifting); **7** tray moods; **5** rendered icon sizes (22–64 px).
- Break clock held to **5 s per tick** at most while you are away, so a suspend cannot add hours to a break; a **10-second** hold before the "break paused" notice.
- **2-hour** mood horizon; **3-sample** escalation hysteresis; **no limit** default meeting deferral (optional 15/30/60-min cap); **30-second** pre-break warning.
- **Zero** network calls except an optional weekly update check. **Zero** runtime dependencies in the AppImage.
- Screen activity recorded at **1-second** resolution, aggregated into daily rollups with a **24-slot** hourly profile.
- **25 minutes** is the deep-work threshold; **07:00–22:00** the window outside which screen time is flagged as late.
- Rest score over **4** weighted components; **7** new advice rules; **4** suggestions shown at most.

## Hardest problem solved

The app crashed, intermittently, only when a break ended — and only after a change that had nothing obviously to do with crashing.

Two coredumps told the same story: `wl_proxy_get_version`, called from `gdk_wayland_window_get_egl_surface`, from `gdk_cairo_draw_from_gl`, inside GTK's draw handler. GTK was painting the app's GL texture into a window whose Wayland surface had already been destroyed. On Wayland, hiding a window frees that surface immediately — so anything the toolkit still had queued to draw was writing into freed memory.

The change that introduced it was innocuous: a break that started from the tray should end back in the tray, so the window now hides itself when a break finishes. The reason it only crashed *there* is that break end is the one moment where a frame is guaranteed to be in flight — the exercise illustration animates continuously, and dropping full-screen a step earlier adds a resize burst on top. The same hide had existed for months on the "close to tray" path and never crashed once, because an idle app has nothing queued to draw.

The fix was to stop treating the hide as an action and start treating it as a desire: it is held until the renderer reports no scheduled frame, and retried on the next one-second tick if it is not. Crashes dropped from routine to about one a fortnight.

They did not stop. Four weeks later, two more coredumps with identical stacks — and the interesting part is *why the fix was right and still insufficient*. The signal it waited on, `hasScheduledFrame`, reports whether the framework intends to build another frame. But the crash happens two stages further down, in the toolkit's frame clock, drawing a frame the rasteriser had already handed over. The flag goes quiet while that frame is still travelling. No amount of polling helps, because nothing on the framework side can see the toolkit's paint queue at all — the honest conclusion was that the question was unanswerable, not that it had been asked badly.

So the second fix stopped asking. The hide now waits out three consecutive quiet one-second ticks — roughly three seconds, against a pipeline that empties in about two frames — and is never performed on the same tick that decided it. Reading the window plugin's source during that work turned up a second hazard for free: it resizes the window *after* unmapping it, which re-queues toolkit work on something that no longer exists. The same wait defuses that too.

The part worth defending in an interview is the fix that was rejected. There is a provably correct version: unmap from a low-priority idle callback in the C runner, below the toolkit's redraw priority, so queued paints must finish first. It was turned down because it is untestable C whose failure mode — a window that never comes back from the tray — is worse than the once-a-fortnight crash it prevents. Correctness is not the only axis.

The confirming detail: the last break in the database completed at 23:21:56, and the coredump is stamped 23:21:56.

## 10-second answer

I built a break reminder for Linux that actually knows when you're busy — it waits through meetings and films, credits the breaks you already took by walking away, and tells you how your day is going through a face in the system tray.
