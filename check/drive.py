#!/usr/bin/env python3
"""Tilawah Key's debug build in a simulator, tapped as a person would, and what the screen then says.
Each answer is a GitHub notice: words of the app's own screens, never its source.  UDID, APP and AXE in the environment."""
import json, os, re, subprocess, sys, time, traceback
UDID, APP, AXE = os.environ["UDID"], os.environ["APP"], os.environ["AXE"]
ID = "com.abdullahaziz.QuranPhoneLab"
failed, said = [], []


def run(*args, timeout=90):
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout)


def say(title, text):
    """Kept for the scenario's one notice: GitHub keeps ten a step."""
    said.append(f"{title}: {text[:700]}".replace("\n", " / "))


def tell(title):
    text = " ¦ ".join(said).replace("%", "%25"); said.clear()
    print(f"::notice title={title}::{text[:3800]}", flush=True)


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


STATUS = re.compile(r"^(Tilawah Key|\d+:\d\d( [AP]M)?|Cellular|No signal|SSID.*|\d+% battery power|Not charging|(Vertical|Horizontal) scroll bar.*|\d+%)$")
def words(nodes=None):
    return " | ".join(dict.fromkeys(t for n in (nodes or ui()) for t in (n["label"], n["value"]) if t and not STATUS.match(t)))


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
    """Allow on iOS's own question, which the tool sees as it sees the app; True once the question is gone."""
    n = wait(r"^Allow$", seconds)
    if not n: return False
    tap_at(n["x"] + n["w"] / 2, n["y"] + n["h"] / 2)
    for _ in range(20):
        if not find(r"^Don.t Allow$"): return True
        time.sleep(0.2)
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


def crash(since):
    """The newest crash report of the app since then: why it stopped and the functions it was in."""
    import glob
    for _ in range(20):
        files = [f for f in glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/QuranPhoneLab*.ips")) if os.path.getmtime(f) > since]
        if files: break
        time.sleep(3)
    if not files:
        r = run("xcrun", "simctl", "spawn", UDID, "log", "show", "--last", "4m", "--style", "compact", "--predicate",
                'process == "QuranPhoneLab" AND (eventMessage CONTAINS "RPC timeout" OR eventMessage CONTAINS[c] "terminating app" OR eventMessage CONTAINS "Fatal error")', timeout=240)
        lines = [l for l in r.stdout.splitlines() if "QuranPhoneLab" in l]
        return "no crash report; its log: " + (" // ".join(l[-220:] for l in lines[-3:]) or "nothing")
    text = open(max(files, key=os.path.getmtime), errors="replace").read()
    try: body = json.loads(text[text.index("\n") + 1:])
    except ValueError: return "a report that cannot be read"
    images = body.get("usedImages", [])
    def names(frames): return " < ".join(f"{(images[f['imageIndex']].get('name') or '?')[:16]}:{f.get('symbol', '?')[:70]}" for f in frames[:14])
    e, t = body.get("exception", {}), body.get("termination", {})
    asi = " ".join(x for v in (body.get("asi") or {}).values() for x in v)
    threads, at = body.get("threads", []), body.get("faultingThread", 0)
    last = body.get("lastExceptionBacktrace")
    return f"{e.get('type')} {e.get('signal')} {t.get('indicator', '')} | {asi[:500]} | {names(last) if last else names(threads[at]['frames']) if threads else ''}"


def check(name, ok, detail=""):
    if not ok: failed.append(name)
    say(("PASS " if ok else "FAIL ") + name, detail or "-")


def scenario(f):
    try: f()
    except Exception as e:  # noqa: BLE001
        failed.append(f.__name__); say("STOPPED", f"{type(e).__name__}: {e} @ {traceback.extract_tb(e.__traceback__)[-1].lineno} :: {words()[:500]}")
    tell(f.__name__)


def first_tap(button):
    """On a new install. The simulator's audio service times out at times on these machines and takes the app with it: again then."""
    for go in range(1, 5):
        fresh(); since = time.time(); launch("-designOpen", "read")
        tap(button, 25); began = time.time(); asked = allow(); n = wait(r"^(Stop|Pause)", 12); alive = running()
        why = "" if alive else crash(since)
        if n or "_ReportRPCTimeout" not in why: break
        say(f"go {go}", "the simulator's audio service timed out")
    check(f"the first tap on {button[1:]} starts", bool(asked and n), f"iOS asked: {asked}; then {n['label'] if n else 'nothing'} after {time.time() - began:.0f} s; running: {alive}; {why} {'' if n else words()[:160]}")
    if n: time.sleep(3); tap(r"^(Stop|Pause)"); time.sleep(3); check("still running after listening", running())


def audio():
    """Is it the simulator? The same start on a new install, asked and answered, and with the microphone allowed before the app opens."""
    for how in ("asked", "allowed before", "asked", "allowed before", "asked", "allowed before"):
        fresh(); since = time.time()
        if how != "asked": run("xcrun", "simctl", "privacy", UDID, "grant", "microphone", ID)
        launch("-designOpen", "read"); tap(r"^Read Set Amount", 25); asked = allow() if how == "asked" else None; n = wait(r"^Pause", 12); alive = running()
        why = "" if alive else crash(since)
        cause = "audio service timed out" if ("_ReportRPCTimeout" in why or "RPC timeout" in why) else why[:600]
        say(how, f"{'listening' if n else 'not listening'}, {'running' if alive else 'gone: ' + cause}")


def microphone_freely(): first_tap(r"^Read Freely")
def microphone_set(): first_tap(r"^Read Set Amount")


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
    launch("-designOpen", "reminders"); n = wait(r"^Daily reminder", 15); x, y = n["x"] + n["w"], n["y"] + n["h"] / 2
    for how in ((x - 60, x - 12), (x - 45, x - 2)):
        run(AXE, "swipe", "--start-x", str(int(how[0])), "--start-y", str(int(y)), "--end-x", str(int(how[1])), "--end-y", str(int(y)), "--duration", "0.4", "--udid", UDID); time.sleep(2)
        if find(r"^(Don.t Allow|When)"): break
    say("switch", f"{n['kind']} {n['x']:.0f},{n['y']:.0f} {n['w']:.0f}x{n['h']:.0f}"); asked = allow(6); time.sleep(2)
    say("reminders on", f"iOS asked: {asked}; {words()[:300]}")
    tap(r"^When"); time.sleep(1); tap(r"After Maghrib"); time.sleep(2)
    said = words(); check("reminders: a time for Maghrib", bool(re.search(r"7:00.?PM", said)), said[:400])
    launch("-designOpen", "settings", pause=12); said = words(); check("Settings says the same", bool(re.search(r"After Maghrib · 7:00.?PM", said)), said[:300])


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
    launch("-designOpen", "progress", lang="ar", region="ar_SA"); wait("^ديسمبر", 30); n = ui(); said = words(n)
    check("arabic: khatm 0%", "الختمة ١: ٠٪" in said and "·" not in said, said[:200])
    title, last, weeks = find("^ديسمبر", n), find("٢٧ ديسمبر", n) or find("٢٦ ديسمبر", n), find("^الأسابيع", n)
    above = [k for k in n if title and k["y"] + k["h"] <= title["y"] + 1 and k["h"] < 60 and k["w"] > 40]
    if title and last and weeks:
        top = title["y"] - max((k["y"] + k["h"] for k in above), default=0); foot = weeks["y"] - (last["y"] + last["h"])
        check("arabic: the calendar whole", top > 34 and foot > 34, f"{top:.0f} pt above the month's name, {foot:.0f} pt below the last week")
    else: check("arabic: the calendar whole", False, f"title {bool(title)} last {bool(last)} weeks {bool(weeks)}: {said[:400]}")
    launch("-designOpen", "read", lang="ar", region="ar_SA", pause=12); before = words()
    run(AXE, "swipe", "--start-x", "70", "--start-y", "420", "--end-x", str(int(wpt()) - 60), "--end-y", "420", "--duration", "0.5", "--udid", UDID); time.sleep(2); after = words()
    page = lambda t: int(m.group(1)) if (m := re.search(r"صفحة (\d+)", t)) else 0
    check("arabic: a finger moving right brings the next page", page(before) > 0 and page(after) == page(before) + 1, f"page {page(before)}, then {page(after)}")
    launch(lang="ar", region="ar_SA"); say("arabic home", words()[:300])


def french():
    launch("-designOpen", "reading", lang="fr", region="fr_FR"); n = ui(); one, custom = find("^1 page", n, "Button") or find("^1 page", n), find("^Personnalisé", n)
    check("french: Personnalisé over two columns", bool(one and custom and custom["w"] > 1.9 * one["w"]), f"1 page {one and one['w']:.0f} pt, Personnalisé {custom and custom['w']:.0f} pt" if one and custom else words(n)[:300])
    launch("-designOpen", "settings", lang="fr", region="fr_FR"); said = words(); check("french: 24-hour times", bool(re.search(r"\b\d\d:\d\d\b", said)) or "Désactivé" in said, said[:300])
    launch("-designOpen", "progress", lang="fr", region="fr_FR"); wait("(?i)décembre", 25); said = words(); check("french: Décembre", "Décembre" in said, said[:260])


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["microphone_freely", "microphone_set", "amount", "hifdh_amount", "reminders", "blocking", "arabic", "french"]
    for name in wanted: scenario(globals()[name])
    say("RESULT", "all passed" if not failed else f"{len(failed)} not: " + ", ".join(failed)); tell("result")
    sys.exit(1 if failed else 0)
