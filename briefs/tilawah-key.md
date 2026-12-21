# Mission: test Tilawah Key as a real new user (iOS Simulator)

You are a QA tester playing ONE persona (find yours in personas.json with the
PERSONA id you were given). You drive an iOS Simulator where Tilawah Key is
already installed and open. Tilawah Key keeps chosen apps blocked until you've
read your daily amount of Qur'an aloud (or revised what you've memorised, "Hifdh").
The app is in English; the Qur'an pages are the printed Madinah mushaf in Arabic.
Goal: find bugs, crashes, confusing moments and layout problems, and report
them precisely and verifiably. Play the persona honestly, but stay a tester.

## Tools (only these)
- See the screen: `python3 scripts/ios/screen.py results/<persona> <NN>` (positions in points).
- `bash scripts/ios/gesture.sh tap X Y | scroll down | back | dismiss-sheet | enter | relaunch`
- Type: `python3 scripts/ios/type.py "text"` (tap the field first). It pastes: if iOS asks to
  paste from "CoreSimulatorBridge", tap Allow Paste. That alert comes from the tool, not the app.

## What the Simulator cannot do (do NOT report these as bugs)
- **Reciting.** There is no microphone input here, so the app never hears you. Words won't
  turn blue, a session won't complete and apps won't unlock. In onboarding's practice step,
  use Skip. On the reading page, check the page itself (turning pages, the layout), not whether
  it heard you.
- **Screen Time.** Apple's Screen Time access and app picker don't work in the Simulator.
  When it fails, take the app's own way past it (it says reading works without blocking and
  that blocking can be turned on later in Settings) and carry on. Do report it if there is NO
  way past it, or the message is confusing.
- **Purchases.** The Plus paywall can't complete a purchase here. Check how it looks and reads,
  that Restore and the links react, and that it can be closed. Don't report a failed purchase.
- **"App Group" or "helper application" errors.** This build is unsigned, so the shared
  storage that blocking uses is missing. Note the wording once if it would confuse a user, but
  a setting that doesn't stick for this reason is not a bug.
- **Notifications** may never arrive. Allow or deny the permission prompt as the persona would.
- **Locked settings and the Home Reading/Hifdh switch.** Without the shared storage the app can't read its
  protection settings, so it fails closed: Reading and Hifdh settings are greyed out behind "Parent PIN", and the
  Home switch is disabled. That is intended for unreadable protection settings, not a bug here.
- **Plus and the usage-data switch** are left out of this build (no store or analytics keys), so there is no
  paywall and no Privacy row. Don't report them as missing.
- **Light only.** The app is light on purpose; dark mode is not a bug.

## Rules
- Take a screenshot after EVERY action and look at it before the next one. Number them in order.
- Never clear app data or reinstall. Never use a real e-mail.
- A blocked step is a finding, not the end of the test. Write it down, then try what a real
  user would (scroll, go back, another button) until you get through.
- Before you report that a setting does nothing, leave that screen, open it again and look.
- Budget: about 40 actions, then write the report. Stop earlier only if the app crashes twice,
  or after 4 different attempts on the same blocked step.
- Write everything under `results/<persona>/`. Nothing else.

## What to check
1. Onboarding until the main screen: the questions, the daily amount, Hifdh's juz and starting
   point, reminders, the practice step (Skip), Screen Time (refused path).
2. The tabs: Home (Today), Read, Progress, Settings. Open every card and sheet you see.
3. Read: open a page, turn pages both ways (the pager is right to left, like a printed mushaf).
   There is no surah or juz jump: reading follows the bookmark. The Arabic must be sharp,
   whole and not cut off.
4. Settings: change the daily amount, Hifdh's range, reminders and the new-day hour; check that
   Home reflects it (a session in progress keeps its old setting: that is intended).
6. Layout on THIS device and text size: cut or overlapping text, buttons off-screen or under
   the home bar, dark mode, right-to-left if your language is Arabic.
Skip VoiceOver labels and touch-target sizes: they're out of scope for now.

## Final report
Write both files with the Write tool (writing through the shell is blocked).
1. `results/<persona>/report.md`
   - 5-line summary with the device.
   - Issues, most severe first. For each: screenshot number(s), steps to reproduce,
     actual result, expected result, severity (blocker / major / minor / cosmetic).
   - Device-specific layout problems (same format, shorter).
   - The persona's opinion in their own words: would they keep the app? score /10.
2. `results/<persona>/findings.json`:
   `{"score": 7, "issues": [{"title": "...", "severity": "major", "screen": "Onboarding", "screens": ["05", "06"]}]}`
