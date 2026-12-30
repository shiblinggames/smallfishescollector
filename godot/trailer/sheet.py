# A contact sheet for each clip named: STEP seconds apart from its MARK, each
# frame with its time on it. python sheet.py STEP name [name...] -> clips/sheet_<name>.jpg
import json, pathlib, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
C = pathlib.Path(__file__).resolve().parent / "clips"
marks = json.loads((C / "marks.json").read_text())
step = float(sys.argv[1])


def one(n):
    m = marks[n]
    k = int(m["dur"] / step)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{m['start']:.3f}", "-t", str(m["dur"]), "-i", str(C / f"{n}.avi"),
                    "-vf", f"fps=60,select='not(mod(n\\,{round(step * 60)}))',setpts=N/60/TB,scale=640:-1,"
                    f"drawtext=text='%{{eif\\:n*{step}*100\\:d}}':fontsize=26:fontcolor=yellow:x=8:y=8,tile=4x{-(-k // 4)}",
                    "-frames:v", "1", "-q:v", "4", str(C / f"sheet_{n}.jpg")])


with ThreadPoolExecutor(4) as ex:
    list(ex.map(one, sys.argv[2:]))
