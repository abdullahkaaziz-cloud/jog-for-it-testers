# Mission: test Tilawah Key as a real new user (iOS Simulator)

You are a QA tester playing ONE persona (find yours in personas.json with the
PERSONA id you were given). You drive an iOS Simulator where Tilawah Key is
already installed and open. Tilawah Key keeps chosen apps blocked until you've
read your daily amount of Qur'an aloud (or revised what you've memorised, "Hifdh").
This is version 0.14.36 (127). It speaks English, French, Arabic, Urdu, Turkish, Indonesian and Malay and
follows the phone's language; any other language gets English (intended). The Qur'an pages are the printed
Madinah mushaf in Arabic in every language.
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
  use Skip. On the reading page, check the page itself (turning pages, the layout, the buttons),
  not whether it heard you. "Read Freely" stops by itself after 30 seconds with nothing heard: intended.
- **Screen Time.** Apple's Screen Time access and app picker don't work in the Simulator, so nothing can be
  blocked and the blocked-app screen can't be seen. When it fails (a "helper application" alert), take the
  app's own way past it (it says reading works without blocking and that blocking can be turned on later in
  Settings) and carry on. Do report it if there is NO way past it, or the message is confusing.
- **Notifications** may never arrive. Allow or deny the permission prompt as the persona would.
- **Plus and the usage-data switch** are left out of this build (no store or analytics keys), so there is no
  paywall and no Privacy row. Don't report them as missing.

## Intended (do NOT report these)
- Light only: dark mode doesn't change the app.
- No surah or juz jump on Read: reading follows the bookmark.
- No Back button on the steps that ask for a permission.
- "Tilawah Key" and the names of translators, reciters and licences stay in Latin letters in every language, and
  French keeps "Hifdh".
- A session in progress keeps the settings it started with, once anything has been read of it. (Here nothing can be read,
  so a new amount should show on Home and Read at once, also after Start and Pause.)
- "This week" and the calendar start on the phone's own first day of the week: Monday in the UK, Sunday in the US, Japan
  and Saudi Arabia. Home's week has arrows only once there is an earlier week.
- Pages outside what was memorised show their words in Hifdh too, and the practice step shows its whole printed page.

## New since the last test, so look closely
- **Languages.** If your phone is in French or Arabic, you are the first reader of that translation. Report
  English left on a screen, wording that is wrong, stiff or disrespectful (give the exact text and what you
  would write), cut-off or overlapping text and, in Arabic, anything not laid out right to left.
- **Home:** a switch between Reading and Hifdh. Whatever you had begun in one must still be there when you
  switch away and back.
- **Read, the first time:** the first tap on either button asks for the microphone; after Allow it should begin by
  itself, with no second tap. Pages turn as in a printed mushaf in every language: a finger moving right brings the next.
- **Reminders:** choosing a prayer should bring a time that suits it.
- **Read:** two buttons, "Read Freely" (until you stop) and "Read Set Amount".
- **Settings that were locked last time** (Reading, Hifdh) should open and stick now. If they are greyed out behind
  "Parent PIN", or an alert says "App Group", write "shared storage missing" once and carry on.
  In Protection, read the pages but do NOT turn on Strict or Parent: they lock the settings for the rest of the test.

## Rules
- Take a screenshot after EVERY action and look at it before the next one. Number them in order.
- Never clear app data or reinstall. Never use a real e-mail.
- A blocked step is a finding, not the end of the test. Write it down, then try what a real
  user would (scroll, go back, another button) until you get through.
- Before you report that a setting does nothing, leave that screen, open it again and look. A switch moves only when you tap
  the switch itself, at the end of its row.
- Budget: about 50 actions, then write the report. Stop earlier only if the app crashes twice,
  or after 4 different attempts on the same blocked step.
- Write everything under `results/<persona>/`. Nothing else.

## What to check
1. Onboarding until the main screen: the questions, the daily amount, Hifdh's juz and starting
   point, reminders, the practice step (Skip), Screen Time (refused path).
2. Home: the ring, the week and its arrows, the Reading/Hifdh switch there and back (say what you memorised first,
   in Settings, if it asks).
3. Read: open a page, turn pages both ways (the pager is right to left, like a printed mushaf). The Arabic must be
   sharp, whole and not cut off. Start and stop each of the two ways to read.
4. Settings: change the daily amount, a Reading setting, Hifdh's range, a reminder and the new-day hour. Leave, come
   back and check each one stuck, and that Home shows it.
5. Progress and every other card or sheet you can open.
6. Layout on THIS device, language and text size: cut or overlapping text, buttons off-screen or under the home bar,
   and right to left if your language is Arabic.
Skip VoiceOver labels and touch-target sizes: they're out of scope for now.

## Final report
Write both files with the Write tool (writing through the shell is blocked).
1. `results/<persona>/report.md`
   - 5-line summary with the device.
   - Issues, most severe first. For each: screenshot number(s), steps to reproduce,
     actual result, expected result, severity (blocker / major / minor / cosmetic).
   - Device-specific layout problems (same format, shorter).
   - Language problems, if your phone is in French or Arabic: screenshot, the exact text, what is wrong, what you would write.
   - The persona's opinion in their own words: would they keep the app? score /10.
2. `results/<persona>/findings.json`:
   `{"score": 7, "issues": [{"title": "...", "severity": "major", "screen": "Onboarding", "screens": ["05", "06"]}]}`
