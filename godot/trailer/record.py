# Records the trailer's shots (shots.py) with Godot's movie maker, one clip
# each, native 1920x1080 at 60fps, the game's music muted (the score is laid
# over in cut.py), three at once. Run from godot/trailer:  python record.py [names...]
import concurrent.futures, json, os, pathlib, queue, re, subprocess, sys, threading

GODOT = r"C:\Users\Kong\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
HERE = pathlib.Path(__file__).resolve().parent
GAME = HERE.parent / "game"
CLIPS = HERE / "clips"
MARKS = CLIPS / "marks.json"
sys.path.insert(0, str(HERE))
from shots import SHOTS  # noqa: E402

CLIPS.mkdir(exist_ok=True)
# The test captain every clip starts from (shots persist what they change, so
# one shot's outfit would carry into the next): kept in clips/, restored
# before each clip. The first run takes it from the screenshot rig's save.
SAVE_DIR = pathlib.Path(os.environ["APPDATA"]) / "Seas the Booty" / "shot_captains"
BASE = CLIPS / "baseline_captain.json"
BASE_NAME = next(SAVE_DIR.glob("*.json")).name
if not BASE.exists():
    BASE.write_bytes(next(SAVE_DIR.glob("*.json")).read_bytes())

want = set(sys.argv[1:])
JOBS = 3      # clips recorded at once (each with a captain folder of its own)
lock = threading.Lock()
marks = json.loads(MARKS.read_text()) if MARKS.exists() else {}
slots = queue.Queue()
for i in range(JOBS):
    slots.put(i)


def record(shot):
    name, mode, env = shot
    slot = slots.get()
    try:
        save = SAVE_DIR.parent / f"shot_captains_film{slot}"
        save.mkdir(parents=True, exist_ok=True)
        e = dict(os.environ)
        e.update({"FORCE_WINDOW": "1920x1080", "FILM_NOMUSIC": "1", "FILM_CLEAR": "1", "FILM_QUIET": "1", "CAPTAIN": "Anna", "SHOT_DIR": f"_film{slot}"})
        e.update(env)
        for k in [k for k, v in e.items() if v == ""]:
            del e[k]
        (save / BASE_NAME).write_bytes(BASE.read_bytes())
        out = CLIPS / f"{name}.avi"
        cmd = [GODOT, "--path", str(GAME), "--audio-driver", "Dummy", "--write-movie", str(out), "--fixed-fps", "60",
               "--log-file", str(CLIPS / f"{name}.log"), "-s", "tests/shot.gd", "--", str(CLIPS / f"{name}.png"), mode]
        try:
            r = subprocess.run(cmd, env=e, capture_output=True, text=True, timeout=600, encoding="utf8", errors="replace")
        except subprocess.TimeoutExpired:
            print(f"{name}: TIMED OUT", flush=True)
            return
        text = r.stdout + r.stderr
        errs = re.findall(r"SCRIPT ERROR.*(?:\n.*){0,2}", text)
        m = re.findall(r"MARK (\d+)", r.stdout)
        if not m:
            print(f"{name}: NO MARK\n{text[-1200:]}", flush=True)
            return
        start = int(m[-1]) / 60.0
        dur = float(env.get("MOVIE_S", "4"))
        got = {"start": start, "dur": dur}
        # Moments worth cutting on: seconds after the MARK.
        for w, f in re.findall(r"(STRUCK2?|FUSED|END) (\d+)", r.stdout):
            got[w.lower()] = round(int(f) / 60.0 - start, 3)
        got["dur"] = max(dur, got.get("end", dur))
        with lock:
            marks[name] = got
            MARKS.write_text(json.dumps(marks, indent=1))
        print(f"{name}: {got}" + (f"\n   {errs[0]}  (+{len(errs) - 1})" if errs else ""), flush=True)
    finally:
        slots.put(slot)


override = GAME / "override.cfg"
override.write_text("[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n")
try:
    with concurrent.futures.ThreadPoolExecutor(JOBS) as ex:
        list(ex.map(record, [s for s in SHOTS if not want or s[0] in want]))
finally:
    override.unlink(missing_ok=True)
