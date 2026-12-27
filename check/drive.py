#!/usr/bin/env python3
"""Tilawah Key's debug build in a simulator, tapped as a person would, and what the screen then says.
Each answer is a GitHub notice: words of the app's own screens, never its source.  UDID, APP and AXE in the environment."""
import json, os, re, subprocess, sys, time, traceback
UDID, APP, AXE = os.environ["UDID"], os.environ["APP"], os.environ["AXE"]
ID = "com.abdullahaziz.QuranPhoneLab"
failed = []


def run(*args, timeout=90):
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout)


def say(title, text):
    print(f"::notice title={title}::{text[:900]}".replace("\n", " / "), flush=True)


def flat(node, out):
    if isinstance(node, list):
        for n in node: flat(n, out)
    elif isinstance(node, dict):
        f = node.get("frame") or {}
        out.append(dict(kind=node.get("type") or node.get("role_description") or "", label=(node.get("AXLabel") or node.get("title") or "").strip(),
                        value=str(node.get("AXValue") or "").strip(), x=f.get("x", 0), y=f.get("y", 0), w=f.get("width", 0), h=f.get("height", 0),
                        enabled=node.get("enabled", True)))
        flat(node.get("children") or [], out)
    return out


def ui():
    for _ in range(3):
        r = run(AXE, "describe-ui", "--udid", UDID)
        try: return flat(json.loads(r.stdout), [])
        except ValueError: time.sleep(1)
    return []


def words(nodes=None):
    return " | ".join(dict.fromkeys(t for n in (nodes or ui()) for t in (n["label"], n["value"]) if t))


def find(pattern, nodes=None, kind=None):
    for n in nodes if nodes is not None else ui():
        if re.search(pattern, n["label"] + (" = " + n["value"] if n["value"] else "")) and n["w"] > 0 and (kind is None or kind in n["kind"]):
            return n
    return None


def wait(pattern, seconds=10, kind=None):
    end = time.time() + seconds
    while time.time() < end:
        n = find(pattern, kind=kind)
        if n: return n
        time.sleep(0.4)
    return None


def tap_at(x, y):
    r = run(AXE, "tap", "-x", str(round(x)), "-y", str(round(y)), "--udid", UDID)
    if r.returncode: raise RuntimeError("tap refused: " + (r.stderr or r.stdout)[:120])


def tap(pattern, seconds=10, right=False, kind=None):
    n = wait(pattern, seconds, kind)
    if not n: raise RuntimeError(f"not on screen: {pattern} (it says: {words()[:300]})")
    tap_at(n["x"] + n["w"] - 34 if right else n["x"] + n["w"] / 2, n["y"] + n["h"] / 2)
    return n


def allow(seconds=8):
    """The lowest, right-most button of iOS's question, by its blue letters."""
    from PIL import Image
    end = time.time() + seconds
    while time.time() < end:
        run("xcrun", "simctl", "io", UDID, "screenshot", "/tmp/shot.png")
        im = Image.open("/tmp/shot.png").convert("RGB"); w, h = im.size
        small = im.resize((w // 3, h // 3))
        blue = [(x, y) for y in range(small.height // 4, small.height * 3 // 4) for x in range(small.width)
                if (lambda p: p[2] > 200 and p[0] < 110 and 80 < p[1] < 190)(small.getpixel((x, y)))]
        if len(blue) > 60:
            low = max(y for _, y in blue)
            line = sorted(x for x, y in blue if y > low - 12)
            gap = max(range(1, len(line)), key=lambda i: line[i] - line[i - 1])
            if line[gap] - line[gap - 1] > 40: line = line[gap:]
            scale = 3 * wpt() / w
            tap_at(sum(line) / len(line) * scale, (low - 4) * scale)
            return True
        time.sleep(0.5)
    return False


_w = None
def wpt():
    global _w
    if _w is None: _w = max((n["w"] for n in ui()), default=393) or 393
    return _w


def fresh():
    run("xcrun", "simctl", "terminate", UDID, ID); run("xcrun", "simctl", "uninstall", UDID, ID)
    r = run("xcrun", "simctl", "install", UDID, APP)
    if r.returncode: raise RuntimeError("install: " + r.stderr[:200])
    run("xcrun", "simctl", "privacy", UDID, "reset", "all", ID)


def launch(*args, lang="en", region="en_US", pause=6):
    run("xcrun", "simctl", "terminate", UDID, ID); time.sleep(1)
    r = run("xcrun", "simctl", "launch", UDID, ID, *args, "-AppleLanguages", f"({lang})", "-AppleLocale", region)
    if r.returncode: raise RuntimeError("launch: " + r.stderr[:200])
    time.sleep(pause)


def running():
    return ID in run("xcrun", "simctl", "spawn", UDID, "launchctl", "list").stdout


def check(name, ok, detail=""):
    if not ok: failed.append(name)
    say(("PASS " if ok else "FAIL ") + name, detail or "-")


def scenario(f):
    try: f()
    except Exception as e:  # noqa: BLE001
        failed.append(f.__name__); say("STOPPED " + f.__name__, f"{type(e).__name__}: {e} @ {traceback.extract_tb(e.__traceback__)[-1].lineno} :: {words()[:500]}")


def microphone():
    fresh(); launch("-designOpen", "read")
    tap(r"^Read Freely"); asked = allow()
    began = time.time(); n = wait(r"^(Stop|Pause)", 12)
    check("microphone: the first tap starts", bool(asked and n), f"iOS asked: {asked}; then {n['label'] if n else 'nothing'} after {time.time() - began:.1f} s; {words()[:200] if not n else ''}")
    if n: time.sleep(2); tap(r"^(Stop|Pause)"); time.sleep(2)
    check("still running after listening", running())


def amount():
    # The microphone is allowed by now: a set amount begun and paused with nothing read.
    launch("-designOpen", "read"); say("read page before", words()[:400])
    tap(r"^Read Set Amount"); n = wait(r"^Pause", 12)
    if not n: raise RuntimeError("did not begin")
    time.sleep(1); tap(r"^Pause"); time.sleep(3)
    say("paused with nothing read", words()[:400])
    launch("-designOpen", "reading"); tap(r"^1½ pages"); time.sleep(2)
    n = find(r"(Goal saved|Saved for the next)"); check("amount: Settings says it applies", bool(n and "Goal saved" in n["label"]), n["label"] if n else words()[:300])
    tap(r"^Home$"); time.sleep(2); home = words(); check("amount: Home follows", "1½ pages" in home, home[:260])
    tap(r"^Read$"); time.sleep(2); page = words()
    check("amount: the reading page follows", "1½ pages" in page, page[:300]); check("no settings message on the reading page", "Goal saved" not in page and "Saved for the next" not in page, page[:200])


def hifdh_amount():
    launch("-designHifdh", "30", "-designOpen", "read"); say("hifdh page", words()[:300])
    tap(r"^Start( session)?$", 8); n = wait(r"^Pause", 12)
    if not n: raise RuntimeError("the revision did not begin")
    time.sleep(1); tap(r"^Pause"); time.sleep(3)
    launch("-designOpen", "hifdh"); n = wait(r"^2½ pages", 8)
    if not n:
        run(AXE, "swipe", "--start-x", "200", "--start-y", "650", "--end-x", "200", "--end-y", "250", "--duration", "0.6", "--udid", UDID); time.sleep(1)
    tap(r"^2½ pages"); time.sleep(2); say("hifdh settings", words()[:500])
    tap(r"^Home$"); time.sleep(2); home = words(); check("hifdh: a new amount before anything is recited", "2½ pages" in home, home[:260])


def reminders():
    launch("-designOpen", "reminders"); tap(r"^Daily reminder", right=True); asked = allow(6); time.sleep(2)
    say("reminders on", f"iOS asked: {asked}; {words()[:300]}")
    tap(r"^When"); time.sleep(1); tap(r"After Maghrib"); time.sleep(2)
    said = words(); check("reminders: a time for Maghrib", bool(re.search(r"7:00.?PM", said)), said[:400])
    launch("-designOpen", "settings"); said = words(); check("Settings says the same", bool(re.search(r"After Maghrib · 7:00.?PM", said)), said[:300])


def blocking():
    launch("-designOpen", "settings"); tap(r"^App blocking"); time.sleep(2); say("app blocking", words()[:400])
    tap(r"^Apps and websites"); time.sleep(2); said = words()
    check("a new lock offers the day's hour", "until 4:00" in said and "1 minute" not in said, said[:300])
    tap(r"^Daily reading lock"); time.sleep(2)
    for _ in range(3):
        said = words()
        if "Start blocking" in said: break
        run(AXE, "swipe", "--start-x", "200", "--start-y", "650", "--end-x", "200", "--end-y", "250", "--duration", "0.6", "--udid", UDID); time.sleep(1.5)
    check("the daily lock says nothing of minutes", "a minute before" not in said, said[-500:])


def arabic():
    launch("-designOpen", "progress", lang="ar", region="ar_SA"); n = ui(); said = words(n)
    check("arabic: khatm 0%", "الختمة ١: ٠٪" in said and "·" not in said, said[:200])
    title, last, weeks = find("^ديسمبر", n), find("٢٧ ديسمبر", n) or find("٢٦ ديسمبر", n), find("^الأسابيع", n)
    above = [k for k in n if title and k["y"] + k["h"] <= title["y"] + 1 and k["h"] < 60 and k["w"] > 40]
    if title and last and weeks:
        top = title["y"] - max((k["y"] + k["h"] for k in above), default=0); foot = weeks["y"] - (last["y"] + last["h"])
        check("arabic: the calendar whole", top > 34 and foot > 34, f"{top:.0f} pt above the month's name, {foot:.0f} pt below the last week")
    else: check("arabic: the calendar whole", False, f"title {bool(title)} last {bool(last)} weeks {bool(weeks)}: {said[:400]}")
    launch("-designOpen", "read", lang="ar", region="ar_SA"); before = words()
    run(AXE, "swipe", "--start-x", "70", "--start-y", "420", "--end-x", str(int(wpt()) - 60), "--end-y", "420", "--duration", "0.5", "--udid", UDID); time.sleep(2); after = words()
    check("arabic: a finger moving right brings the next page", "صفحة ٢" in after, f"before: {before[:90]} // after: {after[:120]}")
    launch(lang="ar", region="ar_SA"); say("arabic home", words()[:300])


def french():
    launch("-designOpen", "reading", lang="fr", region="fr_FR"); n = ui(); one, custom = find("^1 page", n, "Button") or find("^1 page", n), find("^Personnalisé", n)
    check("french: Personnalisé over two columns", bool(one and custom and custom["w"] > 1.9 * one["w"]), f"1 page {one and one['w']:.0f} pt, Personnalisé {custom and custom['w']:.0f} pt" if one and custom else words(n)[:300])
    launch("-designOpen", "settings", lang="fr", region="fr_FR"); said = words(); check("french: 24-hour times", bool(re.search(r"\b\d\d:\d\d\b", said)) or "Désactivé" in said, said[:300])
    launch("-designOpen", "progress", lang="fr", region="fr_FR"); said = words(); check("french: Décembre", "Décembre" in said, said[:260])


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["microphone", "amount", "hifdh_amount", "reminders", "blocking", "arabic", "french"]
    for name in wanted: scenario(globals()[name])
    say("RESULT", "all passed" if not failed else f"{len(failed)} not: " + ", ".join(failed)); sys.exit(1 if failed else 0)
