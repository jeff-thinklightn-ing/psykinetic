#!/usr/bin/env python3
"""tools/heavy_job.py's gate (decision 394): its decision with made-up
memory numbers, the estimate update, the newest-first stop, and a take and
release through a state folder of its own (HEAVY_JOBS_DIR), never the real
one.
  python tests/heavy_job_test.py
"""
import atexit
import contextlib
import datetime
import io
import json
import os
import re
import shutil
import sys
import tempfile
import time

sys.dont_write_bytecode = True  # No __pycache__ left in tools/.
STATE = tempfile.mkdtemp(prefix="heavy_job_test_")
os.environ["HEAVY_JOBS_DIR"] = STATE
# 394 amended (59): the gate reads the land lock's freeze; never the real one here (a cut's freeze
# let an import past the local suite in 49's rows). The rows that want one make their own.
os.environ["PSYKINETIC_LAND_LOCK"] = os.path.join(STATE, "no_land.lock")
# TASK 95: never this checkout's .godot, and no real Godot. The gate reads a saturn import's mark in the
# working folder (978 amended (3)) and imports here first: maps' landing of 6e9199b0f (12-20) ran a real
# Godot import from the --visible row while its checkout's mark stood, and that Godot's crash at its exit
# (0xC0000005, read as exit 5) failed the row. The test's own unmarked checkout, and GODOT_PATH unset; the
# rows that want a mark or a Godot set their own.
UNMARKED = os.path.join(STATE, "unmarked_checkout")
os.makedirs(os.path.join(UNMARKED, ".godot"), exist_ok=True)
os.environ["HEAVY_JOB_TEST_CHECKOUT"] = UNMARKED
os.environ.pop("GODOT_PATH", None)
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
import heavy_job as gate  # noqa: E402
# main's GATE_REVISION as this code's, unless a check sets another (394 amended (43)).
os.environ["HEAVY_JOB_MAIN_REVISION"] = str(gate.GATE_REVISION)
# The cut runs land.sh with LAND_LOCAL=1, and this test inherited it: the swap's takes (394
# amended (33)) then waited as local suites against the faked memory for ever (the v0.1.214
# cut, 11-13). The checks set it themselves where they mean it.
os.environ.pop("LAND_LOCAL", None)
# Never ask saturn from a test (394 amended (33)): a take of suite asks the
# checkout's own tools/remote_tests.sh kind, which reaches saturn. Stubbed
# here as "saturn does not answer"; the swap's own checks set their own.
gate.PROBE_COMMAND = [sys.executable, "-c", "print('suite')"]
# Nor for a scene (978): no tree is named, and its probe stubbed as "saturn does not answer".
gate.JOBS_PROBE = [sys.executable, "-c", "import sys; sys.exit(8)"]
# The real line names every tree since the switch-on: the test's own figure names none.
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = ""
# Nor clear this checkout's stray files (394 amended (35)): on for its own checks only.
gate.STRAY_CHECK = False

real_boot_time = gate.boot_time
gate.boot_time = lambda: 0.0  # Entries made up as hours old stay after this machine's boot.

failed = 0


def check(ok, what):
    global failed
    print("  %s  %s" % ("PASS" if ok else "FAIL", what))
    if not ok:
        failed += 1


suite = {"ram_gb": 4.0, "gpu_gb": 0.0, "gpu": False}
mesh = {"ram_gb": 9.0, "gpu_gb": 12.0, "gpu": True}
comfy = {"ram_gb": 6.0, "gpu_gb": 10.0, "gpu": True}


def running(ram, using, gpu=False, started=0.0):
    return {"ram_gb": ram, "using_gb": using, "gpu": gpu, "started": started}


print("== the gate ==")
check(gate.decide(suite, [], True, 30.0, None)[0], "room: 30 GB free for 4 + 8")
ok, why = gate.decide(suite, [], True, 11.0, None)
check(not ok and "wanted" in why, "11 GB free is not 4 + 8: %s" % why)
check(gate.decide(suite, [], True, 12.0, None)[0], "exactly 4 + 8 free starts")
ok, why = gate.decide(suite, [], False, 60.0, None)
check(not ok and "queue" in why, "not at the head: waits however much is free")
ok, why = gate.decide(suite, [running(3, 1), running(3, 1), running(3, 1)], True, 60.0, None)
check(not ok and "3 heavy" in why, "three running: waits (%s)" % why)
ok, why = gate.decide(mesh, [running(6, 6, gpu=True)], True, 60.0, 20.0)
check(not ok and "GPU job" in why, "never two GPU jobs: %s" % why)
check(gate.decide(mesh, [running(4, 4)], True, 60.0, 20.0)[0], "a GPU job beside a CPU one")
ok, why = gate.decide(comfy, [], True, 60.0, 8.0)
check(not ok and "GPU free" in why, "8 GB GPU free is not 10: %s" % why)
check(gate.decide(comfy, [], True, 60.0, None)[0], "no GPU known: only RAM counts")
# A job just started has taken little yet: what it is still owed counts.
ok, why = gate.decide(suite, [running(9, 1)], True, 18.0, None)
check(not ok and "owed" in why, "18 free but 8 owed to a mesh just started: waits (%s)" % why)
check(gate.decide(suite, [running(9, 9)], True, 20.0, None)[0], "the mesh at its estimate: nothing owed, 20 free starts")
check(gate.reserved_gb([running(9, 12)]) == 0.0, "a job past its estimate owes nothing (not less)")

print("== a kind's cap, and commit ==")
capped = dict(suite, kind="suite", max_running=1)
other = dict(running(4, 4), kind="suite")
ok, why = gate.decide(capped, [other], True, 60.0, None)
check(not ok and "at most 1" in why, "one suite running: a second waits, room or not (%s)" % why)
check(gate.decide(capped, [dict(running(2, 2), kind="godot_import")], True, 60.0, None)[0], "a suite beside an import")
check(gate.decide(dict(suite, kind="godot_import"), [other], True, 60.0, None)[0], "an import beside a suite (no cap)")
bench_row = dict(suite, kind="bench", excludes=["suite"])
ok, why = gate.decide(bench_row, [other], True, 60.0, None)
check(not ok and "never beside" in why, "a bench waits while a suite runs (%s)" % why)
ok, why = gate.decide(dict(capped, excludes=["bench"]), [dict(running(2, 2), kind="bench")], True, 60.0, None)
check(not ok and "never beside" in why, "and a suite while a bench runs (%s)" % why)
check(gate.decide(bench_row, [dict(running(2, 2), kind="godot_import")], True, 60.0, None)[0], "a bench beside an import")
check("suite" in gate.KINDS["bench"]["excludes"] and "bench" in gate.KINDS["suite"]["excludes"], "the kinds say so both ways")
# A landing whose Godot tests run on saturn (suite_remote): a kind of its own, sized for the parts left here.
remote_row = dict(gate.KINDS["suite_remote"], kind="suite_remote")
check("suite_remote" in gate.KINDS["bench"]["excludes"] and "bench" in remote_row["excludes"], "a bench and a saturn landing's local parts never together, both ways")
check(gate.out_of_reach(dict(gate.KINDS["suite_lean3"]), [], 12.5) and not gate.out_of_reach(remote_row, [], 12.5),
    "12.5 GB free: a lean suite is out of reach, a saturn landing's local parts are not")
check("variant_of" not in remote_row and "lean" not in remote_row, "and the suite's estimate never learns from it")
check(remote_row.get("remote") and gate.limit_seconds(dict(remote_row, runs_s=[415.0])) == remote_row["max_minutes"] * 60.0,
    "its limit is fixed, not three short runs' median: saturn's own timeouts sum past that")

print("== going past those that wait on their own kind ==")
import_row = dict(suite, kind="godot_import")
queued_suite = dict(capped, excludes=["bench"])
check(gate.may_pass(import_row, [queued_suite], [other]), "an import goes past a suite waiting for the suite running")
check(not gate.may_pass(dict(capped, excludes=["bench"]), [queued_suite], [other]), "a second suite does not go past the first")
check(not gate.may_pass(bench_row, [queued_suite], [other]), "nor a bench (it excludes suites)")
check(not gate.may_pass(import_row, [dict(suite, kind="trellis_mesh", gpu=True)], [other]),
	"nor anything past a job waiting for memory (first come for that)")
check(gate.may_pass(import_row, [], [other]), "first in the queue: its turn")
# art-gen's mesh job at the head wanting 28.9 + 8 GB with 32 GB free and
# nothing running held ten landings for half an hour (release, 2026-10-18).
mesh = dict(suite, kind="trellis_mesh", ram_gb=28.9, gpu=True)
check(gate.out_of_reach(mesh, [], 32.0) and gate.may_pass(capped, [mesh], [], 32.0),
	"a job out of reach even with nothing running is gone past by one that fits")
check(not gate.out_of_reach(mesh, [dict(running(6, 6), kind="suite")], 32.0) and not gate.may_pass(import_row, [mesh], [dict(running(6, 6), kind="suite")], 32.0),
	"but not when the running jobs' memory would make room: then first come again")
check(gate.out_of_reach(mesh, [], 60.0, 20.0), "out of reach on commit too")
ok, why = gate.decide(suite, [], True, 60.0, None, 5.0)
check(not ok and why.startswith("commit"), "60 GB RAM free but 5 GB commit: waits, saying commit (%s)" % why)
check(gate.decide(suite, [], True, 60.0, None, 4.0 + gate.COMMIT_MARGIN_GB)[0], "commit at the estimate plus its margin starts")
check(gate.decide(suite, [], True, 60.0, None, None)[0], "no commit known: RAM alone")

print("== stopping: the newest job, under the margin ==")
older, newer = running(4, 4, started=10.0), running(9, 9, started=20.0)
check(not gate.should_stop(older, [older, newer], 5.0), "under the margin, the older job keeps on")
check(gate.should_stop(newer, [older, newer], 5.0), "the newest stops")
check(not gate.should_stop(newer, [older, newer], 9.0), "above the margin, nothing stops")
check(gate.should_stop(newer, [older, newer], 30.0, gate.COMMIT_STOP_GB - 0.5), "RAM to spare but free commit under COMMIT_STOP_GB: the newest stops (394 amended (16))")
check(not gate.should_stop(older, [older, newer], 30.0, gate.COMMIT_STOP_GB - 0.5), "and the older keeps on")
check(not gate.should_stop(newer, [older, newer], 30.0, gate.COMMIT_STOP_GB + 0.5), "above it, nothing stops")
check(gate.short_of_memory(30.0, 1.0) == "commit" and gate.short_of_memory(5.0, 1.0) == "RAM" and gate.short_of_memory(30.0, None) == "",
	"what it is short of is named, RAM first; no commit known, RAM alone")
lean3 = dict(suite, ram_gb=7.2, commit_gb=6.1)
check(gate.decide(lean3, [], True, 15.9, None, 13.3)[0], "today's baseline (15.9 GB RAM, 13.3 GB commit free): a lean suite starts (394 amended (16))")

print("== estimates ==")
check(gate.updated_estimate(4.0, 6.0) == 6.0, "a higher peak: up to it at once")
check(gate.updated_estimate(4.0, 2.0) == 3.6, "a lower peak: down a fifth of the way")

print("== take and release, a state folder of its own ==")
gate.POLL_SECONDS = 0.05
gate.WATCH_SECONDS = 0.2
gate.MARGIN_GB = -1e9  # The gate's room is not what this part tests.
gate.COMMIT_MARGIN_GB = -1e9
check(gate.take("test", "suite", os.getpid()) == 0, "take")
entries = gate._entries("running")
check(len(entries) == 1 and entries[0]["tree"] == "test", "running: one, test's")
check(gate.release("test", "suite") == 0 and not gate._entries("running"), "released: none running")
dead = {"tree": "gone", "kind": "bench", "pid": 999999, "queued": time.time(), "started": time.time(),
    "ram_gb": 3.0, "gpu": False}
with gate.StateLock():
    gate._write(gate._path("running", "gone-bench-999999.json"), dead)
    check(not gate._entries("running"), "a running entry whose process is gone is dropped")
old_take = {"tree": "forgot", "kind": "suite", "pid": os.getpid(), "queued": time.time() - 7200,
    "started": time.time() - gate.TAKE_STALE_SECONDS - 60, "ram_gb": 6.0, "gpu": False, "watched": False}
with gate.StateLock():
    gate._write(gate._path("running", "forgot-suite-1.json"), old_take)
    check(not gate._entries("running"), "a take held past TAKE_STALE_SECONDS is dropped, its shell alive or not")
    gate._write(gate._path("queue", "forgot-suite-1.json"), old_take)
    check(len(gate._entries("queue")) == 1, "a take waiting its turn that long is kept")
    gate._write(gate._path("queue", "dead-suite-1.json"), dict(old_take, tree="dead", waiter=999999))
    check(len(gate._entries("queue")) == 1, "a queued take whose waiter is gone (a stopped landing) is dropped")
    gate._retried(os.remove, gate._path("queue", "forgot-suite-1.json"))
    gate._write(gate._path("running", "forgot-suite-1.json"), dict(old_take, adopted_by=os.getpid()))
    check(len(gate._entries("running")) == 1, "a take that old is kept while a run inside it lives (a slow landing)")
    gate._retried(os.remove, gate._path("running", "forgot-suite-1.json"))

print("== an id reused, an entry from before a reboot (394 amended (8)) ==")
me = gate.started_at(os.getpid())
fresh = {"tree": "mine", "kind": "suite", "pid": os.getpid(), "pid_since": me, "queued": time.time(), "started": time.time(),
    "ram_gb": 6.0, "gpu": False, "watched": True}
with gate.StateLock():
    gate._write(gate._path("running", "mine-suite-1.json"), fresh)
    check(len(gate._entries("running")) == 1, "a live id with its own start time is kept")
    if me is not None:
        gate._write(gate._path("running", "mine-suite-1.json"), dict(fresh, pid_since=me - 1))
        check(not gate._entries("running"), "the same id with another start time (reused by a new process) is dropped")
        gate._write(gate._path("queue", "mine-suite-1.json"), dict(fresh, waiter=os.getpid(), waiter_since=me + 1))
        check(not gate._entries("queue"), "and a queued entry whose waiter's id was reused")
    gate._write(gate._path("running", "mine-suite-1.json"), {k: v for k, v in fresh.items() if k != "pid_since"})
    check(len(gate._entries("running")) == 1, "an entry with no start time (an older heavy_job.py) by its id alone")
    gate.boot_time = lambda: fresh["queued"] + 1  # The machine started after it was queued.
    check(not gate._entries("running"), "an entry queued before the machine started is dropped")
    gate.boot_time = lambda: 0.0
    for folder in ("running", "queue"):
        for name in os.listdir(gate._path(folder)):
            gate._retried(os.remove, gate._path(folder, name))
if os.name == "nt":
    booted = real_boot_time()
    check(0 < time.time() - booted < 365 * 86400, "the machine's start read (%.1f h ago)" % ((time.time() - booted) / 3600))

print("== a soak (394 amended (8)) ==")
table = gate.kinds()
soak_row = dict(table["soak"], kind="soak")
suite_running = dict(running(6, 6), kind="suite")
check(gate.decide(soak_row, [suite_running], True, 60.0, None)[0], "a soak starts beside a suite")
check(gate.decide(dict(table["suite"], kind="suite"), [dict(running(2, 2), kind="soak")], True, 60.0, None)[0],
    "and a suite beside a soak")
ok, why = gate.decide(soak_row, [dict(running(1, 1), kind="bench")], True, 60.0, None)
check(not ok and "never beside" in why, "never beside a bench (%s)" % why)
ok, why = gate.decide(dict(table["bench"], kind="bench"), [dict(running(2, 2), kind="soak")], True, 60.0, None)
check(not ok and "never beside" in why, "nor a bench beside a soak (%s)" % why)
ok, why = gate.decide(soak_row, [dict(running(2, 2), kind="soak")], True, 60.0, None)
check(not ok and "at most 1" in why, "one soak at a time (%s)" % why)
check(gate.may_pass(soak_row, [dict(table["suite"], kind="suite")], [suite_running]),
    "a soak goes past a suite waiting for the suite running")
check(gate.limit_seconds(dict(table["soak"], runs_s=[60.0, 60.0, 60.0])) == 180 * 60.0,
    "its limit is 180 minutes, whatever its runs took")
check(gate.limit_seconds(table["soak"], expect_minutes=600) == 36000.0, "--expect over that")

print("== a scene (394 amended (17)) ==")
scene_row = dict(table["scene"], kind="scene")
check(gate.decide(scene_row, [suite_running], True, 60.0, None)[0], "a scene starts beside a suite")
check(gate.decide(dict(table["suite"], kind="suite"), [dict(running(1, 1), kind="scene")], True, 60.0, None)[0],
    "and a suite beside a scene")
check(gate.decide(scene_row, [suite_running, dict(running(1, 1), kind="scene")], True, 60.0, None)[0],
    "two scenes at once")
ok, why = gate.decide(scene_row, [dict(running(1, 1), kind="scene"), dict(running(1, 1), kind="scene")], True, 60.0, None)
check(not ok and "at most 2" in why, "not three (%s)" % why)
ok, why = gate.decide(scene_row, [dict(running(1, 1), kind="bench")], True, 60.0, None)
check(not ok and "never beside" in why, "never beside a bench (%s)" % why)
ok, why = gate.decide(dict(table["bench"], kind="bench"), [dict(running(1, 1), kind="scene")], True, 60.0, None)
check(not ok and "never beside" in why, "nor a bench beside a scene (%s)" % why)
with gate.StateLock():
    gate._write(gate._path("kinds.json"), {"bench": {"ram_gb": 1.2, "gpu_gb": 0.0, "gpu": False, "excludes": ["suite"]}})
check("soak" in gate.kinds()["bench"]["excludes"], "a kinds.json from before the soak still keeps a bench from one")
check("scene" in gate.kinds()["bench"]["excludes"], "and from a scene")
gate._retried(os.remove, gate._path("kinds.json"))

print("== a windowed Godot off-screen and silent, or refused (664 amended (2)) ==")
G = "/c/Users/jequi/Godot/Godot_v4.7.2-stable_win64.exe"
check(gate.unseen_problem(["/usr/bin/timeout", "900", G + "_console.exe", "--headless", "--path", ".", "--scene", "x.tscn"]) is None,
    "a headless one passes")
check(gate.unseen_problem(["/usr/bin/timeout", "400", G, "--log-file", "a.log", "--audio-driver", "Dummy", "--position", "4000,4000",
    "--path", ".", "--scene", "res://tools/map_bench.tscn", "--", "--map=wilds"]) is None, "map_bench as perf's benches start it passes")
why = gate.unseen_problem([G, "--audio-driver", "Dummy", "--path", ".", "--", "--position", "4000,4000", "--map=wilds"])
check(why is not None and "--position" in why and "after it" in why and gate.OFF_SCREEN in why,
    "--position after the first -- (terrain's, 00:02) is refused, saying what to add: %s" % why)
why = gate.unseen_problem(["C:\\Users\\jequi\\Godot\\Godot_v4.7.2-stable_win64.exe", "--path", "."])
check(why is not None and "--position or --audio-driver" in why, "a bare windowed one, a Windows path: both named (%s)" % why)
check(gate.unseen_problem(["bash", "tools/clip.sh", "x", "out"]) is None, "a script is not looked into (godot_log_check reads the repo's)")
check(gate.unseen_problem(["python", "-B", "tools/x.py", "--", "godot"]) is not None, "a Godot anywhere in the line is read")
code = gate.main(["run", "perf", "scene", "--", G, "--path", "."])
check(code == 2, "heavy_job run refuses it before queueing (exit %s)" % code)
# TASK 95: a working folder whose saturn mark stands is not read; the scene runs alone, no import first.
marked_cwd = os.path.join(STATE, "marked_cwd")
os.makedirs(os.path.join(marked_cwd, ".godot"), exist_ok=True)
with open(os.path.join(marked_cwd, gate.SATURN_IMPORT_MARK), "w") as handle:
    handle.write("treeabc shadef 2026-12-20T14:32:22\n")
here = os.getcwd()
said = io.StringIO()
os.chdir(marked_cwd)
try:
    with contextlib.redirect_stderr(said):
        code = gate.main(["run", "perf", "scene", "--", sys.executable, "-c", "pass"])
finally:
    os.chdir(here)
check(code == 0 and "imported on saturn" not in said.getvalue() and gate.saturn_import_mark(marked_cwd) is not None,
    "a working folder with a saturn import's mark standing: not read, the scene alone (TASK 95) (%s)" % code)
check(gate._test_env("HEAVY_JOB_TEST_CHECKOUT") == UNMARKED and "GODOT_PATH" not in os.environ,
    "the test's own unmarked checkout, and no Godot to start")
code = gate.main(["run", "perf", "scene", "--visible", "--", sys.executable, "-c", "pass"])
check(code == 0, "--visible is taken as an option (exit %s)" % code)
code = gate.main(["run", "perf", "scene", "--expect", "300", "--", sys.executable, "-c", "pass"])
check(code == 2 and not gate._entries("queue"), "a scene with --expect 300 is refused before it queues: a soak (394 amended (32)) (%s)" % code)
code = gate.main(["run", "perf", "scene", "--expect", "20", "--", sys.executable, "-c", "pass"])
check(code == 0, "--expect 20 runs (%s)" % code)
# 394 amended (31): never queue at the gate holding the land lock.
check(gate.lock_owned("perf", "perf") and gate.lock_owned("psykinetic-release", "release") and gate.lock_owned("items-cast", "items")
    and not gate.lock_owned("ui-design", "ui") and not gate.lock_owned("maps", "perf") and not gate.lock_owned("perf", ""),
    "the lock's owner matched by holds_lock's rules")
held_lock = os.path.join(STATE, "held.lock")
os.makedirs(held_lock, exist_ok=True)
real_memory_nq = gate._memory
gate._memory = lambda: (60.0, 60.0)
for owner, tree, want in (("perf", "perf", gate.NO_QUEUE_CODE), ("release", "psykinetic-release", gate.NO_QUEUE_CODE),
        ("maps", "perf", 0)):
    with open(os.path.join(held_lock, "owner"), "w") as handle:
        handle.write(owner + "\n")
    code = gate.main(["run", tree, "scene", "--no-queue-under-lock", held_lock, "--", sys.executable, "-c", "pass"])
    check(code == want and not gate._entries("queue"),
        "%s's run, the lock %s's: exit %s, never queued (%s)" % (tree, owner, want, code))
gate.take("perf", "scene", os.getpid())
with open(os.path.join(held_lock, "owner"), "w") as handle:
    handle.write("perf\n")
code = gate.main(["run", "perf", "scene", "--no-queue-under-lock", held_lock, "--", sys.executable, "-c", "pass"])
check(code == 0, "holding the lock inside its own take: it runs in the take (%s)" % code)
gate.release("perf", "scene")
check(gate.main(["run", "perf", "scene", "--no-queue-under-lock", os.path.join(STATE, "no.lock"), "--", sys.executable, "-c", "pass"]) == 0,
    "no lock held: it runs as before")
gate._memory = real_memory_nq
shutil.rmtree(held_lock, ignore_errors=True)

print("== a take beaten while its tree waits on the land lock (394 amended (31)) ==")
import subprocess  # noqa: E402


def old_take(tree, pid=None, beat=None):
    entry = {"tree": tree, "kind": "suite", "pid": pid, "queued": time.time() - 7200,
        "started": time.time() - gate.TAKE_STALE_SECONDS - 60, "ram_gb": 6.0, "gpu": False, "watched": False}
    if pid:
        entry["pid_since"] = gate.started_at(pid)
    if beat is not None:
        entry["beat"] = beat
    gate._write(gate._path("running", "%s-suite-1.json" % tree), entry)


def takes():
    return {each["tree"]: each for each in gate._entries("running")}


with gate.StateLock():
    old_take("waiting", beat=time.time() - 60)
    check("waiting" in takes(), "a take past TAKE_STALE_SECONDS, beaten a minute ago, is kept")
    old_take("waiting")
    check("waiting" not in takes(), "unbeaten, it is dropped as before")
def young_take(tree, pid=None):
    entry = {"tree": tree, "kind": "suite", "pid": pid, "queued": time.time(), "started": time.time() - 60,
        "ram_gb": 6.0, "gpu": False, "watched": False}
    if pid:
        entry["pid_since"] = gate.started_at(pid)
    gate._write(gate._path("running", "%s-suite-1.json" % tree), entry)


for tree in ("psykinetic-release", "items-cast", "ui-design"):
    young_take(tree)
check(gate.beat("release", "suite") == 0 and "beat" in takes()["psykinetic-release"],
    "release's lock beats psykinetic-release's take (holds_lock's rules, 748 amended (8))")
check(gate.beat("items", "suite") == 0 and "beat" in takes()["items-cast"], "items' lock beats its side worktree's take")
check(gate.beat("ui", "suite") == 1 and "beat" not in takes()["ui-design"],
    "ui's lock never beats ui-design's, a tree of its own (it beat: %s)" % [t for t, e in takes().items() if "beat" in e])
young_take("renamed", os.getpid())
check(gate.beat("release", "suite") == 0 and "beat" in takes()["renamed"],
    "a take whose holder is this process's ancestor comes before psykinetic-<owner>")
check(gate.beat("nobody", "suite") == 0, "and is found whatever its name")
for tree in list(takes()):
    gate._retried(os.remove, gate._path("running", "%s-suite-1.json" % tree))
check(gate.beat("release", "suite") == 1, "no take held: exit 1")
gate._write(gate._path("running", "maps-suite_remote-1.json"), {"tree": "maps", "kind": "suite_remote", "pid": None,
    "queued": time.time(), "started": time.time() - 60, "ram_gb": 2.0, "gpu": False, "watched": False})
gate._write(gate._path("running", "maps-scene-1.json"), {"tree": "maps", "kind": "scene", "pid": None,
    "queued": time.time(), "started": time.time() - 60, "ram_gb": 1.0, "gpu": False, "watched": False})
check(gate.main(["beat", "maps"]) == 0 and "beat" in gate._read(gate._path("running", "maps-suite_remote-1.json"))
    and "beat" not in gate._read(gate._path("running", "maps-scene-1.json")),
    "with no kind named, any landing's take is beaten (a remote landing's suite_remote), never a scene")
gate._retried(os.remove, gate._path("running", "maps-suite_remote-1.json"))
gate._retried(os.remove, gate._path("running", "maps-scene-1.json"))

# tools/land_lock.sh itself: a frozen lock is never beaten, and says so with exit 3.
shell = shutil.which("sh") or next((p for p in (r"C:\Program Files\Git\bin\sh.exe", r"C:\Program Files\Git\usr\bin\sh.exe")
    if os.path.exists(p)), None)
if shell is None:
    print("  SKIP  land_lock.sh's beat: no sh here")
else:
    repo = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    lock = os.path.join(STATE, "land.lock")
    lock_env = dict(os.environ, PSYKINETIC_LAND_LOCK=lock.replace("\\", "/"), HEAVY_JOBS_DIR=STATE)
    def try_lock(what):
        done = subprocess.run([shell, "tools/land_lock.sh", "take", "probe", what], cwd=repo, env=lock_env,
            capture_output=True, text=True, timeout=60)
        return done.returncode, done.stdout + done.stderr
    def hold_lock(owner, what):
        shutil.rmtree(lock, ignore_errors=True)
        os.makedirs(lock)
        for name, value in (("owner", owner), ("what", what), ("taken", str(int(time.time()))), ("since", str(int(time.time())))):
            with open(os.path.join(lock, name), "w") as handle:
                handle.write(value + "\n")
    probe = {"tree": "probe", "kind": "suite", "pid": None, "queued": time.time(), "started": time.time() - 600,
        "ram_gb": 6.0, "gpu": False, "watched": False}
    gate._write(gate._path("running", "probe-suite-1.json"), probe)
    hold_lock("release", "main frozen for v0.1.212")
    code, said = try_lock("a landing")
    check(code == 3 and "main frozen" in said and "requeue" in said and "beat" not in takes().get("probe", {}),
        "a take tried against a frozen lock: exit 3, told to requeue, its gate take not beaten (%s, %s)" % (code, said.strip()))
    hold_lock("builder", "859: builder spot tool")
    code, said = try_lock("a landing")
    check(code == 1 and "beat" in takes().get("probe", {}), "held by a landing: exit 1, and its gate take beaten (%s)" % code)
    shutil.rmtree(lock, ignore_errors=True)
    gate._write(gate._path("running", "probe-suite-1.json"), probe)
    code, said = try_lock("a landing")
    check(code == 0 and "beat" in takes().get("probe", {}), "free: taken, and beaten (%s)" % code)
    shutil.rmtree(lock, ignore_errors=True)
    # 394 amended (73): inside saturn's quiet window the land lock answers as a freeze, exit 3.
    lock_env["HEAVY_JOB_TEST_QUIET_NOW"] = "02:30"
    code, said = try_lock("a landing")
    check(code == 3 and "saturn's quiet window 02:05-03:05" in said and "requeue" in said and not os.path.isdir(lock),
        "a take inside saturn's quiet window: exit 3, as a freeze, told to requeue, nothing held (%s, %s)" % (code, said.strip()))
    done = subprocess.run([shell, "tools/land_lock.sh", "take", "psykinetic-release", "main frozen for the cut"], cwd=repo,
        env=dict(lock_env, PSYKINETIC_QUIET_PASS="cut:Jeff"), capture_output=True, text=True, timeout=60)
    with open(lock + ".log") as handle:
        lock_log = handle.read()
    check("quiet window" not in done.stdout + done.stderr and "psykinetic-release (main frozen for the cut): saturn's quiet window passed: "
        "PSYKINETIC_QUIET_PASS=cut on Jeff's word" in lock_log,
        "release's take with its pass is not refused by the window, and the lock's log says whose word (%s)" % done.returncode)
    shutil.rmtree(lock, ignore_errors=True)
    lock_env.pop("HEAVY_JOB_TEST_QUIET_NOW")
    gate._retried(os.remove, gate._path("running", "probe-suite-1.json"))

    print("== the land lock's order (394 amended (36)) ==")
    waiters_dir = lock + ".waiters"
    def try_as(tree, what="a landing"):
        done = subprocess.run([shell, "tools/land_lock.sh", "take", tree, what], cwd=repo, env=lock_env,
            capture_output=True, text=True, timeout=60)
        shutil.rmtree(lock, ignore_errors=True)
        return done.returncode, done.stdout + done.stderr
    def waiter(tree, since, last, unfed=None):
        os.makedirs(waiters_dir, exist_ok=True)
        record = {"since": since, "last": last}
        if unfed is not None:
            record["unfed_since"] = unfed
        gate._write(os.path.join(waiters_dir, tree + ".json"), record)
    now = time.time()
    gate._write(gate._path("running", "probe-suite-1.json"), dict(probe, started=now - 60))
    waiter("older", now - 600, now - 10)
    code, said = try_as("probe")
    check(code == 1 and "older is ahead of you" in said, "a free lock, an older live waiter: exit 1, naming it (%s, %s)" % (code, said.strip()))
    check(os.path.exists(os.path.join(waiters_dir, "probe.json")), "the refused try is recorded beside the lock")
    waiter("older", now - 600, now - 160)
    code, said = try_as("probe")
    check(code == 0, "the older waiter silent for 160 s: the younger gets in (release's test) (%s, %s)" % (code, said.strip()))
    check(not os.path.exists(os.path.join(waiters_dir, "probe.json")), "in: its waiting record gone")
    waiter("older", now - 600, time.time())
    code, said = try_as("probe", "main frozen for v0.1.212")
    check(code == 0, "release's freeze takes a free lock past a live waiter (%s)" % code)
    os.remove(os.path.join(waiters_dir, "older.json"))
    # A saturn take first in line whose reservation doesn't fit.
    gate._write(gate._path("running", "probe-suite-1.json"), dict(probe, kind="suite_remote", started=now - 900,
        ram_gb=9999.0, lock_wait=True))
    code, said = try_as("probe")
    check(code == 1 and "no room yet" in said, "the first saturn waiter with no room: exit 1, the lock kept (%s, %s)" % (code, said.strip()))
    record = gate._read(os.path.join(waiters_dir, "probe.json")) or {}
    check("unfed_since" in record, "and its wait for room is recorded")
    check(not os.path.isdir(lock), "nobody took the lock unreserved")
    code, said = try_as("younger")
    check(code == 1 and "probe is ahead of you" in said and "waited" in said,
        "a younger one inside the 3 minutes: refused, told the head waits for room (%s, %s)" % (code, said.strip()))
    record["unfed_since"] = time.time() - 200
    record["last"] = time.time()
    gate._write(os.path.join(waiters_dir, "probe.json"), record)
    code, said = try_as("younger")
    check(code == 0, "after 3 minutes without room, a younger one that fits passes it (%s, %s)" % (code, said.strip()))
    with open(gate._path("heavy_jobs.log")) as handle:
        check("\tpassed\tyounger\t" in handle.read(), "the pass is in the gate's log")
    code, said = try_as("probe")
    check(code == 1 and "no room yet" in said, "the head still gets no lock unreserved")
    gate._retried(os.remove, gate._path("running", "probe-suite-1.json"))
    shutil.rmtree(waiters_dir, ignore_errors=True)
    try:
        os.remove(lock + ".log")
    except OSError:
        pass

print("== the guard: older gate code's check skips a take new code holds (394 amended (37)) ==")


def pre31_stale(entry):
    """c89bb21fa^'s _entries check of a running entry, as it was: older gate
    code still run from checkouts that predate 394 amended (31)."""
    pid = entry.get("pid")
    stale = bool(pid) and not gate.alive(pid, entry.get("pid_since"))
    if not entry.get("watched") and not gate.alive(entry.get("adopted_by"), entry.get("adopted_since")):
        stale = stale or time.time() - entry.get("started", entry["queued"]) > gate.TAKE_STALE_SECONDS
    return stale


def held_file(tree):
    return next((name for name in os.listdir(gate._path("running")) if name.startswith(tree + "-")), None)


def aged(tree, **more):
    """[tree]'s take made 31 minutes old (and [more] set), as written."""
    name = held_file(tree)
    entry = gate._read(gate._path("running", name))
    entry.update(dict({"started": time.time() - gate.TAKE_STALE_SECONDS - 60}, **more))
    gate._write(gate._path("running", name), entry)
    return entry


holder = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
gate.take("pidded", "suite_remote", holder.pid)
entry = aged("pidded")
check(entry.get("gate") == gate.GATE_REVISION and entry.get("checkout") == gate.CHECKOUT,
    "a take carries the gate's revision and its checkout (%s, %s)" % (entry.get("gate"), entry.get("checkout")))
check(entry.get("guard") and entry.get("adopted_by") == holder.pid, "its --pid named as its guard")
check(not pre31_stale(entry), "older code's check skips it, 31 minutes old, while its holder lives")
with gate.StateLock():
    check(held_file("pidded") is None or not any(each["tree"] == "pidded" for each in gate._entries("running")),
        "new code drops it, unbeaten 31 minutes: the guard is no adoption to the beats")
gate.take("pidded", "suite_remote", holder.pid)
entry = aged("pidded", beat=time.time() - 60)
with gate.StateLock():
    check(any(each["tree"] == "pidded" for each in gate._entries("running")), "beaten a minute ago, new code keeps it")
holder.kill()
holder.wait()
check(pre31_stale(entry), "its holder dead: older code drops it, as it should")
gate.release("pidded", "suite_remote")

# A run adopts the take, then gives it back: the guard returns, no gap.
holder = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
gate.take("adopt", "suite_remote", holder.pid)
check(gate.run("adopt", "suite_remote", [sys.executable, "-c", "pass"]) == 0, "a run inside the take")
entry = gate._read(gate._path("running", held_file("adopt")))
check(entry.get("guard") and entry.get("adopted_by") == holder.pid and not pre31_stale(dict(entry, started=0.0)),
    "the run ended: its guard is back on the holder (%s, %s)" % (entry.get("guard"), entry.get("adopted_by")))
gate.release("adopt", "suite_remote")
holder.kill()
holder.wait()

# Older code's entries, and an unbeaten landing take (394 amended (38), the
# coordinator's three ages): one with no revision stands for both pre-31 and
# 31-36 code (the same on disk) and is counted, never named; one with a lower
# revision is named and logged once; one from this code is neither.
def seeded(name, tree, **more):
    gate._write(gate._path("queue", name), dict({"tree": tree, "kind": "scene", "pid": None, "waiter": os.getpid(),
        "waiter_since": gate.started_at(os.getpid()), "queued": time.time()}, **more))
seeded("0000000000000000001-oldie-1.json", "oldie")
seeded("0000000000000000002-lower-1.json", "lower", gate=gate.GATE_REVISION - 1, checkout="C:/dev/psykinetic-trees/lower")
seeded("0000000000000000003-current-1.json", "current", gate=gate.GATE_REVISION, checkout=gate.CHECKOUT)
gate._write(gate._path("running", "stuck-suite_remote-1.json"), gate.guard({"tree": "stuck", "kind": "suite_remote", "pid": None,
    "queued": time.time() - 700, "started": time.time() - 700, "ram_gb": 1.7, "gpu": False, "watched": False,
    "gate": gate.GATE_REVISION, "checkout": "C:/dev/psykinetic-trees/stuck"}, os.getpid(), gate.started_at(os.getpid())))
with open(gate._path("heavy_jobs.log"), "a") as handle:  # 37's own note of an unrevised entry, as it wrote them.
    handle.write("%s\told_gate\tearly\tscene\tqueue, pid 1, its checkout unknown (written before 394 amended (37)); rebase it\n"
        % time.strftime("%Y-%m-%dT%H:%M:%S"))
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.status()
    gate.status()
said = said.getvalue()
named = [line for line in said.splitlines() if line.startswith("on older gate code:")]
check(len(named) == 2 and all("lower scene (queued), pid %d, gate revision %d of main's %d, C:/dev/psykinetic-trees/lower"
    % (os.getpid(), gate.GATE_REVISION - 1, gate.GATE_REVISION) in line for line in named),
    "status names only the entry of a known lower revision, with its checkout (%s)" % named[:1])
check(not any("oldie" in line or "current" in line for line in named), "nor one with no revision, nor one of this code")
check("written before 394 amended (37), gate revision unknown: 1 (a count only" in said,
    "an unrevised entry is counted, with no claim of harm")
since = time.strftime("%H:%M", time.localtime(gate._read(gate._path("running", "stuck-suite_remote-1.json"))["started"]))
check(("unbeaten: stuck suite_remote held 12 min, since %s, no beat" % since) in said and "C:/dev/psykinetic-trees/stuck" in said,
    "status names a landing take 10 minutes unbeaten: whose, since when, and its checkout (the coordinator's ask)")
with open(gate._path("heavy_jobs.log")) as handle:
    logged = handle.read()
check(logged.count("\told_gate\tlower\t") == 1 and logged.count("\tunbeaten\tstuck\t") == 1
    and "\told_gate\toldie\t" not in logged and "\told_gate\tcurrent\t" not in logged,
    "the lower one and the unbeaten take each logged once; the unrevised and the current not at all")
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.summary(datetime.date.today().isoformat())
by_tree = dict(re.findall(r": (old_gate|unbeaten) by tree: (.*)", said.getvalue()))
check("lower 1" in by_tree.get("old_gate", "") and "early" not in by_tree.get("old_gate", "")
    and "stuck 1" in by_tree.get("unbeaten", ""),
    "the summary counts them by tree, leaving out 37's notes of unrevised entries (%s)" % by_tree)
for name in ("0000000000000000001-oldie-1.json", "0000000000000000002-lower-1.json", "0000000000000000003-current-1.json"):
    gate._retried(os.remove, gate._path("queue", name))
gate._retried(os.remove, gate._path("running", "stuck-suite_remote-1.json"))

if shell is not None:
    # The case that bit (the coordinator's): a take made by `heavy_job.sh take`, a
    # process that ends at once, from a script that then waits on the land lock.
    # Its own free memory (394 amended (50)): a take is a process of its own and would read the PC's,
    # and wait past the 60 s below when the PC is short (buildings' landing, 11-13 21:36).
    # HEAVY_JOB_TEST_SHORTCALL_GB sets it for the proof that an absent take is a plain FAIL.
    env = dict(os.environ, HEAVY_JOBS_DIR=STATE, HEAVY_JOB_TEST_FREE_GB=os.environ.get("HEAVY_JOB_TEST_SHORTCALL_GB", "64"))
    script = subprocess.Popen([shell, "-c", "sh tools/heavy_job.sh take shortcall suite_remote && echo taken && read line"],
        cwd=repo, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    start = time.time()
    while held_file("shortcall") is None and time.time() - start < 60 and script.poll() is None:
        time.sleep(0.2)
    time.sleep(1.0)  # `take` itself gone.
    entry = aged("shortcall") if held_file("shortcall") else {}
    guard_by = entry.get("adopted_by")
    if not entry:
        # 394 amended (50): no take to read is a failed check, never a KeyError that ends the test.
        check(False, "a take by a short process: none written in 60 s (the take waited or failed); its three checks not run")
        script.kill()
        script.wait()
    else:
        check(entry.get("guard") and gate.alive(guard_by, entry.get("adopted_since")) and script.pid in gate.ancestors(guard_by),
            "a take by a short process names the waiting script's shell, alive (%s, under %s)" % (guard_by, script.pid))
        check(not pre31_stale(entry), "older code skips it, 31 minutes old, while that script lives")
        subprocess.run(["taskkill", "/PID", str(guard_by), "/T", "/F"] if os.name == "nt" else ["kill", str(guard_by)],
            capture_output=True)
        script.kill()
        script.wait()
        time.sleep(0.5)
        check(pre31_stale(entry), "and drops it once the script has died")
    if held_file("shortcall"):
        gate._retried(os.remove, gate._path("running", held_file("shortcall")))

    # release's case: a refused try against a held lock beats a suite_remote take.
    gate._write(gate._path("running", "probe-suite_remote-1.json"), {"tree": "probe", "kind": "suite_remote", "pid": None,
        "queued": time.time(), "started": time.time() - 600, "ram_gb": 1.7, "gpu": False, "watched": False})
    hold_lock("buildings", "734 amended (7): the temple furnished")
    code, said = try_lock("a landing")
    check(code == 1 and "beat" in (gate._read(gate._path("running", "probe-suite_remote-1.json")) or {}),
        "a refused try beats its tree's suite_remote take (release's case, 11-12) (%s)" % code)
    # A beat that fails is told, not dropped into /dev/null.
    lock_env["HEAVY_JOB_BEAT_BREAK"] = "1"
    code, said = try_lock("a landing")
    del lock_env["HEAVY_JOB_BEAT_BREAK"]
    with open(gate._path("heavy_jobs.log")) as handle:
        failed_beats = [line for line in handle if "\tbeat_failed\tprobe\t" in line]
    check(code == 1 and len(failed_beats) == 1 and "HEAVY_JOB_BEAT_BREAK" in failed_beats[0],
        "a failed beat is logged as beat_failed with its error (%s, %s)" % (code, failed_beats[:1]))
    shutil.rmtree(lock, ignore_errors=True)
    # With the lock's order on (394 amended (36)) a try runs lock_turn, which beats first: a
    # beat that fails costs the landing nothing; the free lock is still its.
    shutil.rmtree(lock + ".waiters", ignore_errors=True)
    lock_env["HEAVY_JOB_BEAT_BREAK"] = "1"
    code, said = try_lock("a landing")
    del lock_env["HEAVY_JOB_BEAT_BREAK"]
    owner = open(os.path.join(lock, "owner")).read().strip() if os.path.isdir(lock) else ""
    with open(gate._path("heavy_jobs.log")) as handle:
        failed_beats = [line for line in handle if "	beat_failed	probe	" in line]
    check(code == 0 and owner == "probe" and len(failed_beats) >= 2,
        "a free lock still goes to a try whose beat fails, the fault logged (%s, %s, %s)" % (code, owner, said.strip()[-120:]))
    shutil.rmtree(lock, ignore_errors=True)
    gate._retried(os.remove, gate._path("running", "probe-suite_remote-1.json"))
    try:
        os.remove(lock + ".log")
    except OSError:
        pass

print("== a bench that cannot start holds nobody (394 amended (45); before it, backfill only, 18) ==")
runs = {"suite": dict(table["suite"], runs_s=[450.0, 500.0, 460.0]), "suite_lean3": dict(table["suite_lean3"], runs_s=[1000.0]),
    "scene": dict(table["scene"], runs_s=[40.0, 70.0, 10.0]), "bench": dict(table["bench"], runs_s=[300.0])}
backfill_runs = runs
now = 10000.0
bench_queued = dict(table["bench"], kind="bench", tree="environment")
suite_at = lambda started, **more: dict(running(6, 6), kind="suite", started=started, **more)
scene_long = gate.backfill_length(runs["scene"])
check(scene_long == 87.5, "a scene counts on its longest run times 1.25: %s s" % scene_long)
check(gate.backfill_length(runs["scene"], expect_minutes=3) == 180.0, "or its --expect")
check(gate.backfill_length(dict(table["scene"], runs_s=[])) is None, "no runs recorded: none")
check(gate.bench_passable(bench_queued, [suite_at(now - 100)]), "a bench with a suite running cannot start: passable")
check(not gate.bench_passable(bench_queued, []) and not gate.bench_passable(scene_row, [suite_at(now - 100)]),
    "not with nothing it excludes running, and only a bench")
check(gate.may_pass(scene_row, [bench_queued], [suite_at(now - 100)]),
    "a scene goes past a bench a suite keeps out, even without the kinds and the clock (before 45: never)")
ok, past, why = gate.passes(scene_row, [bench_queued], [suite_at(now - 100)], 60.0, None, runs, now, scene_long)
check(ok and not past, "as if it weren't there: no backfill, nothing due")
check(gate.decide(scene_row, [suite_at(now - 100)], ok, 60.0, None)[0], "and starts beside the suite")
for started, runs_given, length, what in ((now - 400, runs, scene_long, "the suite due in 60 s"),
        (now - 470, runs, scene_long, "the suite past its median"), (now - 100, {"scene": runs["scene"]}, scene_long, "no suite runs"),
        (now - 100, runs, None, "no runs of its own")):
    check(gate.passes(scene_row, [bench_queued], [suite_at(started)], 60.0, None, runs_given, now, length)[0],
        "past it with %s too (each held it before 45)" % what)
ok, past, _ = gate.passes(scene_row, [bench_queued], [suite_at(now - 300, estimate="suite_lean3")], 60.0, None, runs, now, scene_long)
check(ok and not past, "and beside a lean suite")
# The bench waits on memory, not kind: first come first served still.
ok, _, _ = gate.passes(scene_row, [bench_queued], [], 60.0, None, runs, now, scene_long)
check(not ok, "a bench that may start, or waits on memory, lets nobody past")
second = dict(table["bench"], kind="bench", tree="b")
check(gate.passes(second, [bench_queued], [suite_at(now - 100)], 60.0, None, runs, now, 10.0)[0]
    and not gate.decide(second, [suite_at(now - 100)], True, 60.0, None)[0],
    "a second bench is not held by the first in the queue, but waits on the suite itself")
check(not gate.passes(second, [bench_queued], [], 60.0, None, runs, now, 10.0)[0], "and behind it once it may start")
soak_at = dict(running(2, 2), kind="soak", started=now - 100)
ok, _, why = gate.passes(dict(table["suite"], kind="suite"), [bench_queued], [soak_at], 60.0, None, runs, now,
    gate.backfill_length(runs["suite"]))
check(ok, "a suite goes past a bench a soak keeps out (before 45: it waited, no soak runs) (%s)" % why)
mesh_head = dict(table["trellis_mesh"], kind="trellis_mesh", ram_gb=1e12)
ok, _, _ = gate.passes(scene_row, [mesh_head, bench_queued], [suite_at(now - 100)], 60.0, None, runs, now, scene_long)
check(ok, "an out-of-reach head ahead is passed as before, the bench too")
# 394 amended (21): a soak held only by the queue (behind a bench waiting on the
# suite) held every scene and import behind it, 2026-11-04 10:00. Since 45 the
# bench holds nobody, the soak first among them: it starts, and the rest wait on it as a head.
soak_queued = dict(soak_row, tree="economy")
import_queued = dict(table["godot_import"], kind="godot_import")
check(gate.passes(soak_row, [bench_queued], [suite_at(now - 100)], 60.0, None, runs, now, 600.0)[0],
    "the soak behind the bench goes past it")
ok, past, _ = gate.passes(scene_row, [bench_queued, soak_queued], [suite_at(now - 100)], 60.0, None, runs, now, scene_long)
check(not ok, "a scene behind the soak waits for the soak, now a head, to start")
check(gate.passes(scene_row, [bench_queued, soak_queued], [suite_at(now - 100), soak_at], 60.0, None, runs, now, scene_long)[0],
    "a scene goes past a soak the cap holds, and the bench")
check(gate.may_pass(import_queued, [bench_queued, soak_queued], [suite_at(now - 100), soak_at], 60.0),
    "an import too, without the clock")
check(not gate.passes(scene_row, [bench_queued, dict(runs["scene"], kind="scene", tree="items")], [suite_at(now - 100)], 60.0,
    None, runs, now, scene_long)[0], "a scene still waits behind a scene that may start")
ok, _, _ = gate.passes(dict(soak_row, tree="b"), [bench_queued, soak_queued], [suite_at(now - 100)], 60.0, None, runs, now, 600.0)
check(not ok, "a second soak still waits behind the first")
check(not gate.passes(scene_row, [soak_queued], [], 60.0, None, runs, now, scene_long)[0],
    "a soak that may start (nothing ahead of it) holds those behind it as a head")
memory_head = dict(table["godot_import"], kind="godot_import", tree="maps")
check(not gate.passes(scene_row, [memory_head, bench_queued, soak_queued], [suite_at(now - 100)], 60.0, None, runs, now, scene_long)[0],
    "a head not held by kind holds everyone behind it, those it holds too")
check(not gate.passes(import_queued, [soak_queued, bench_queued], [suite_at(now - 100)], 60.0, None, runs, now, 60.0)[0],
    "a soak ahead of the bench may start: it is a head, not held")
check(gate.blockers(dict(table["bench"], kind="bench"), [suite_at(now), dict(running(1, 1), kind="godot_import")]) == [suite_at(now)],
    "a bench's blockers: the suite, not an import")

print("== perf's 817 bench, 11-13 08:38: first in the queue, a suite_remote running, eleven behind (394 amended (45)) ==")
remote_at = dict(running(1.6, 0.1), kind="suite_remote", started=now - 600, excludes=["bench"])
bench_817 = dict(table["bench"], kind="bench", tree="perf-817")
behind = ([dict(scene_row, tree=tree) for tree in ("playtest", "animation", "pc-character", "economy", "pc-character2",
    "items", "playtest2", "npc-campbed", "ui")]
    + [dict(table["suite_remote"], kind="suite_remote", tree=tree) for tree in ("combat", "perf-faillines")])
check(len(behind) == 11, "eleven rows behind it: nine scenes and two landings")
reasons = []
for place, row in enumerate(behind):
    ahead = [bench_817] + behind[:place]
    head, _, _, holder = gate.passes_held(row, ahead, [remote_at], 60.0, None, runs, now, gate.backfill_length(row))
    reasons.append((row["tree"], row["kind"], head, holder))
scenes_free = [each for each in reasons if each[1] == "scene"]
check(scenes_free[0][2] and scenes_free[0][3] is None, "the first scene goes past the bench (%s)" % scenes_free[:1])
check(gate.decide(scene_row, [remote_at], True, 60.0, None)[0], "and start beside the suite_remote")
check(all(holder != 0 for _, _, head, holder in reasons if not head),
    "no row behind is held by the bench: each waits on a row that may start, or on its own kind")
landing = behind[9]
check(gate.decide(landing, [remote_at], True, 60.0, None)[0], "a landing behind it takes its place too, to wait on the land lock (394 amended (36))")
check(not gate.decide(bench_817, [remote_at], True, 60.0, None)[0], "the bench does not start while the suite_remote runs")
check(gate.decide(bench_817, [], True, 60.0, None)[0], "it starts once nothing it excludes runs")
check(not gate.passes(scene_row, [bench_817], [], 60.0, None, runs, now, scene_long)[0],
    "and then holds the scenes behind it, as a head, till it starts")
check(not gate.decide(scene_row, [dict(running(1, 1), kind="bench")], True, 60.0, None)[0], "nothing it excludes starts while it runs")
# Its status line counts who passed it: count_passed on a written queue entry, as wait_turn does at a start.
gate._write(gate._path("queue", "0000000000000000001-perf-817-1.json"), {"tree": "perf-817", "kind": "bench", "pid": None,
    "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time(), "gate": gate.GATE_REVISION,
    "checkout": gate.CHECKOUT})
gate._write(gate._path("running", "combat-suite_remote-1.json"), gate.guard({"tree": "combat", "kind": "suite_remote", "pid": None,
    "queued": time.time() - 60, "started": time.time() - 60, "ram_gb": 1.6, "gpu": False, "watched": False, "beat": time.time(),
    "gate": gate.GATE_REVISION, "checkout": gate.CHECKOUT}, os.getpid(), gate.started_at(os.getpid())))
queued_817 = gate._entries("queue")
gate.count_passed(queued_817, [bench_817], [remote_at])
gate.count_passed(queued_817, [bench_817], [remote_at])
gate.count_passed(queued_817, [bench_817], [])
check(gate._read(gate._path("queue", "0000000000000000001-perf-817-1.json")).get("passed_by") == 2,
    "two starts past it while it could not start count; one when it could, not")
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.status()
line = next((each for each in said.getvalue().splitlines() if each.startswith("queued perf-817 bench")), "")
check(", bench waiting, passed by 2" in line, "status: bench waiting, passed by 2 (%s)" % line[:120])
gate._retried(os.remove, gate._path("queue", "0000000000000000001-perf-817-1.json"))
gate._retried(os.remove, gate._path("running", "combat-suite_remote-1.json"))
# 394 amended (22): an import beside three counted jobs, one at a time so.
import_now = dict(table["godot_import"], kind="godot_import")
three = [suite_at(now), dict(running(1, 1), kind="scene"), dict(running(1, 1), kind="scene")]
check(import_now.get("below_normal"), "an import runs below normal priority")
check(gate.decide(import_now, three, True, 60.0, None)[0], "an import starts beside a suite and two scenes")
check(not gate.decide(import_now, three + [dict(running(1, 1), kind="godot_import")], True, 60.0, None)[0],
    "but not beside another import left uncounted")
check(not gate.decide(scene_row, three[:2] + [dict(running(1, 1), kind="godot_import")] * 2, True, 60.0, None)[0],
    "a second import counts: a suite, a scene and two imports hold a scene out")
check(gate.decide(scene_row, three[:2] + [dict(running(1, 1), kind="godot_import")], True, 60.0, None)[0],
    "one import is not counted: a scene starts beside it, a suite and a scene")
check(not gate.decide(dict(table["godot_export"], kind="godot_export"), three, True, 60.0, None)[0],
    "an export still counts")
# 394 amended (46): load_check, tools/load_check.sh's kind: beside anything but a bench, one
# at a time, outside MAX_RUNNING; each uncounted kind has its own UNCOUNTED_MOST.
load_row = dict(table["load_check"], kind="load_check")
an_import = dict(running(1, 1), kind="godot_import")
a_load = dict(running(0.5, 0.5), kind="load_check")
check(load_row["ram_gb"] <= 0.5 and load_row.get("uncounted"), "load_check: about 0.5 GB, uncounted")
check(gate.decide(load_row, three, True, 60.0, None)[0], "a load_check starts beside a suite and two scenes")
check(gate.decide(load_row, three + [an_import], True, 60.0, None)[0],
    "and beside them and an import (each uncounted kind its own slot)")
check(gate.decide(import_now, three + [a_load], True, 60.0, None)[0], "an import starts beside them and a load_check")
check(not gate.decide(load_row, three + [a_load], True, 60.0, None)[0], "but one load_check at a time")
check(gate.counted(three + [an_import, a_load]) == 3, "a suite, two scenes, an import and a load_check count 3")
check(not gate.decide(load_row, [dict(running(3, 3), kind="bench")], True, 60.0, None)[0], "never beside a bench")
check(not gate.decide(dict(table["bench"], kind="bench"), [a_load], True, 60.0, None)[0], "nor a bench beside it")
margins_here = gate.MARGIN_GB, gate.COMMIT_MARGIN_GB
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
check(not gate.decide(load_row, [], True, 8.4, None)[0] and gate.decide(load_row, [], True, 8.6, None)[0],
    "Jeff's 8 GB margin holds for it: 0.5 + 8 GB wanted")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = margins_here
check(gate.decide(load_row, [suite_at(now), dict(running(3, 3), kind="suite_remote"), dict(running(2, 2), kind="soak")],
    True, 60.0, None)[0], "beside a suite, a suite_remote and a soak")

if os.name == "nt":
    probe = "import ctypes; k = ctypes.windll.kernel32; k.GetCurrentProcess.restype = ctypes.c_void_p; " \
        "raise SystemExit(0 if k.GetPriorityClass(ctypes.c_void_p(k.GetCurrentProcess())) == 0x4000 else 1)"
    check(gate.run("test", "soak", [sys.executable, "-c", probe]) == 0, "a soak runs below normal priority")
    check(gate.run("test", "scene", [sys.executable, "-c", probe]) == 0, "a scene runs below normal priority")
    check(gate.run("test", "suite", [sys.executable, "-c", probe]) == 1, "a suite does not")
    # Nor from a caller below normal (12-14: every session started at the logon task's
    # below-normal class, and a landing's suite took it).
    import ctypes
    k32 = ctypes.windll.kernel32
    k32.GetCurrentProcess.restype = ctypes.c_void_p
    me = ctypes.c_void_p(k32.GetCurrentProcess())
    class_here = k32.GetPriorityClass(me)
    k32.SetPriorityClass(me, 0x4000)
    try:
        check(gate.run("test", "suite", [sys.executable, "-c", probe]) == 1,
            "a suite runs at normal priority from a caller below normal")
    finally:
        k32.SetPriorityClass(me, class_here)

code = gate.run("test", "suite", [sys.executable, "-c", "import time; time.sleep(1)"])
check(code == 0 and "last_peak_gb" in gate.kinds()["suite"], "run: the command's exit code, the kind's peak recorded")
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tdone\ttest\tsuite\t" in text and "\tstale\tgone\tbench\t" in text, "the log has the run and the stale entry")

if os.name == "nt":
    print("== what a run leaves running is stopped ==")
    pid_file = os.path.join(STATE, "orphan.pid")
    leave = ("import subprocess, sys; child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(60)']); "
        "open(sys.argv[1], 'w').write(str(child.pid))")
    gate.run("test", "bench", [sys.executable, "-c", leave, pid_file])
    orphan = int(open(pid_file).read())
    time.sleep(0.5)
    check(not gate.alive(orphan), "the command's own child, left behind when it exited, is stopped")

try:
    gate.take("nopid", "suite", 999999)
    check(False, "a take with a dead pid stops waiting")
except SystemExit as stop:
    check(stop.code == 3, "a take whose pid is no live process stops waiting at once (exit 3), not forever")

real_total = gate.total_ram_gb
gate.total_ram_gb = lambda: gate.kinds()["suite"]["ram_gb"] + gate.MARGIN_GB - 1.0
try:
    gate.take("huge", "suite", os.getpid())
    check(False, "a job bigger than the machine is refused")
except SystemExit as stop:
    check(stop.code == 4 and not gate._entries("queue"), "a job whose estimate and margin pass the machine's RAM is refused at once (exit 4), never queued")
gate.total_ram_gb = real_total

print("== a head out of reach keeps its place; jobs that fit go past it (a bug in 394 amended (28)) ==")
# 20:37 11-10: a model loaded outside the gate put every queued suite out of
# reach; each stepped to the back in the order its waiter looked, and the
# two queued first ended last. Now none steps: the blocked keep first-come
# order, and a job that fits starts past them.
import threading
gate.total_ram_gb = lambda: None
table = gate._read(gate._path("kinds.json")) or {}
saved_table = json.loads(json.dumps(table))
table["trellis_mesh"] = dict(gate.kinds()["trellis_mesh"], ram_gb=1e12, commit_gb=1e12)
table["soak"] = dict(gate.kinds()["soak"], ram_gb=0.1, commit_gb=0.1)
gate._write(gate._path("kinds.json"), table)
real_poll, gate.POLL_SECONDS = gate.POLL_SECONDS, 0.1
## The test's long sleepers (stand-ins the gate must stop: a run over its --expect, an idle run, a
## hung probe). Each writes its pid as it starts; at the end, and at exit on any failure or crash,
## any still alive is stopped by pid, and the end checks there were none (the coordinator's
## condition, 2026-11-13: the sleepers were made long so load cannot reach the bounds).
SLEEPERS_FILE = os.path.join(tempfile.gettempdir(), "heavy_job_test_sleepers_%d.txt" % os.getpid())


def sleeper_body(seconds):
    # Its pid and the time it wrote it: a process at that pid made later is another (an id reused).
    return "import os, time; open(%r, 'a').write('%%d %%f\\n' %% (os.getpid(), time.time())); time.sleep(%d)" % (
        SLEEPERS_FILE, seconds)


def sleepers_seen():
    """[(pid, the time it wrote its line)] of each sleeper started."""
    try:
        with open(SLEEPERS_FILE) as handle:
            return [(int(line.split()[0]), float(line.split()[1])) for line in handle if len(line.split()) == 2]
    except (OSError, ValueError):
        return []


def still_the_sleeper(pid, wrote):
    """Whether [pid] is alive and is still that sleeper: on Windows, a process at that id made after
    the sleeper wrote its line is another, its id reused (perf-timed's landing, 11-13 22:19: one of
    the three ids was alive at the end, 99 s on a busy PC, and the end check stopped it)."""
    if not gate.alive(pid):
        return False
    made = gate.started_at(pid)
    if made is None:
        return os.name != "nt"
    return made / 1e7 - 11644473600.0 <= wrote + 1.0  # 100 ns since 1601, as epoch seconds.


def stop_sleepers():
    """Stops any sleeper still alive, by pid, never another process at a reused id; returns the
    pids it found alive."""
    left = [pid for pid, wrote in sleepers_seen() if still_the_sleeper(pid, wrote)]
    for pid in left:
        subprocess.run(["taskkill", "/PID", str(pid), "/F"] if os.name == "nt" else ["kill", "-9", str(pid)],
            capture_output=True)
    return left


atexit.register(lambda: (stop_sleepers(), os.path.exists(SLEEPERS_FILE) and os.remove(SLEEPERS_FILE)))


def wait_for(condition, seconds=60.0):
    # Polled, not slept: under a loaded landing a fixed wait was overrun
    # (release, art-kit's landing 2026-10-18).
    until = time.time() + seconds
    while not condition() and time.time() < until:
        time.sleep(0.05)
    return condition()
def queue_order():
    return [each["tree"] for each in gate._entries("queue")]
blocked = []
for name in ("physics", "items", "maps"):
    blocked.append(threading.Thread(target=lambda name=name: gate.take(name, "trellis_mesh", os.getpid()), daemon=True))
    blocked[-1].start()
    wait_for(lambda name=name: name in queue_order())
fits = threading.Thread(target=lambda: gate.take("small", "soak", os.getpid()), daemon=True)
fits.start()
check(wait_for(lambda: any(each["tree"] == "small" for each in gate._entries("running"))),
    "a job that fits starts past three out of reach: %s" % [each["tree"] for each in gate._entries("running")])
time.sleep(1.5)
with open(gate._path("heavy_jobs.log")) as log:
    asides = [line for line in log if "\taside\t" in line]
check(queue_order() == ["physics", "items", "maps"] and not asides,
    "the three out of reach keep first-come order, none stepped aside: %s %s" % (queue_order(), asides))
gate.release("small", "soak")
for each in gate._entries("queue"):
    gate._retried(os.remove, gate._path("queue", each["file"]))  # A waiter may hold it open a moment (Windows).
for each in blocked + [fits]:
    each.join(5)
gate._write(gate._path("kinds.json"), saved_table)
gate.POLL_SECONDS = real_poll
gate.total_ram_gb = real_total

print("== a run inside the tree's own take ==")
gate.take("lander", "suite", os.getpid())
gate.MAX_RUNNING = 0  # Were it to queue, it would never start.
code = gate.run("lander", "suite", [sys.executable, "-c", "x = bytearray(200 * 1024 * 1024); import time; time.sleep(5)"])
gate.MAX_RUNNING = 3
entries = gate._entries("running")
check(code == 0, "the run adopts the take instead of queueing behind it")
check(len(entries) == 1 and not entries[0].get("watched") and entries[0]["using_gb"] == 0.0,
    "the take is still held afterwards, owing its whole estimate again")
check(gate.release("lander", "suite") == 0, "and its holder releases it")
with open(gate._path("heavy_jobs.log")) as log:
    adopted = [line for line in log if "\tdone\tlander\tsuite\texit 0" in line]
check(adopted and float(adopted[0].split("peak ")[1].split(" GB")[0]) >= 0.15, "the run inside the take was measured: %s" % (
    adopted[0].strip() if adopted else "no line"))

print("== a suite out of reach runs lean (394 amended (9), (10)) ==")
full = dict(gate.KINDS["suite"], kind="suite", ram_gb=14.6, commit_gb=12.2, lean_first=False)
table = {"suite": full, "suite_lean3": dict(gate.KINDS["suite_lean3"], ram_gb=8.0, runs_s=[600.0])}
lean = gate.lean_row(table, "suite")
check(lean["kind"] == "suite" and lean["estimate"] == "suite_lean3" and lean["ram_gb"] == 8.0 and "lean" not in lean
    and lean["max_running"] == 1 and "bench" in lean["excludes"] and lean["runs_s"] == [600.0],
    "the lean row: a suite's caps and exclusions, the variant's estimate and runs")
check(gate.lean_row(dict(table, bench=dict(gate.KINDS["bench"])), "bench") is None, "a kind with no variant has no lean row")
saved_margins = gate.MARGIN_GB, gate.COMMIT_MARGIN_GB
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 8.0
after = gate.LEAN_AFTER_SECONDS
check(gate.goes_lean(full, lean, after, [], 18.3, 20.2), "maps' wait: 18.3 GB free, 14.6 + 8 out of reach, 8 + 8 in: lean")
check(not gate.goes_lean(full, lean, after - 1, [], 18.3, 20.2), "not before LEAN_AFTER_SECONDS")
check(not gate.goes_lean(full, lean, after, [], 30.0, 30.0), "nor when the full suite is in reach")
check(not gate.goes_lean(full, lean, after, [dict(running(14.6, 10.0), kind="suite")], 18.3, 20.2),
    "nor while a suite running will give its memory back (a wait on the gate, not outside it)")
check(not gate.goes_lean(full, lean, after, [], 12.0, 20.2), "nor when the lean one is out of reach too")
check(not gate.goes_lean(full, None, after, [], 18.3, 20.2), "nor with no lean variant")
first = dict(full, lean_first=True)
check(gate.goes_lean(first, lean, 0, [], 18.3, 20.2), "lean_first (394 amended (23)): lean at once when the full one is out of reach")
check(not gate.goes_lean(first, lean, 0, [], 30.0, 30.0), "lean_first: still full when the full one is in reach")
check(not gate.goes_lean(first, lean, 0, [], 12.0, 20.2), "lean_first: nor when the lean one is out of reach too")
check(gate.KINDS["suite"].get("lean_first") is True and gate.kinds()["suite"].get("lean_first") is True,
    "the suite is lean_first, over a kinds.json row written before it")
# Companions' lean take, judged by those behind it at the full suite's
# estimate, looked out of reach: sound's suite and then economy's went past
# it as each running suite ended (release, 2026-10-25; 394 amended (15)).
went_lean = {"kind": "suite", "estimate": "suite_lean3"}
check(gate.queued_row(table, went_lean, full)["ram_gb"] == 8.0, "a ticket that went lean is judged by the lean estimate")
check(gate.queued_row(table, {"kind": "suite"}, full)["ram_gb"] == 14.6 and gate.queued_row(table, {"kind": "suite", "estimate": "suite"}, full)["ram_gb"] == 14.6,
    "one that did not, by its kind's")
check(gate.queued_row(table, {"kind": "made_up"}, full)["kind"] == "made_up", "a kind the table lacks: the default row, its own kind")
behind_suite = dict(lean)
check(not gate.may_pass(behind_suite, [gate.queued_row(table, went_lean, full)], [], 18.3, 20.2),
    "a suite queued behind a lean suite in reach no longer goes past it")
check(not gate.may_pass(dict(gate.KINDS["bench"], kind="bench"), [gate.queued_row(table, went_lean, full)], [], 18.3, 20.2),
    "nor a bench")
check(gate.may_pass(behind_suite, [gate.queued_row(table, {"kind": "suite"}, full)], [], 18.3, 20.2),
    "as it did past the full suite, out of reach (the rule for a job held by memory outside the gate)")
check(not gate.decide(lean, [dict(running(1, 1), kind="bench")], True, 60.0, None)[0]
    and not gate.decide(lean, [dict(running(1, 1), kind="suite")], True, 60.0, None)[0],
    "a lean suite still never beside a bench or another suite")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = saved_margins
# Through a take and a run, the full suite never in reach.
gate.total_ram_gb = lambda: None
saved_table = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=1e12, commit_gb=1e12)})
gate.LEAN_AFTER_SECONDS = 0
check(gate.take("thin", "suite", os.getpid()) == 0, "a take of a suite out of reach")
entries = gate._entries("running")
check(len(entries) == 1 and entries[0]["kind"] == "suite" and entries[0]["estimate"] == "suite_lean3"
    and entries[0]["ram_gb"] == gate.KINDS["suite_lean3"]["ram_gb"], "holds a suite, lean, at suite_lean3's estimate: %s" % entries)
check(gate.holds("thin", "suite"), "the tree holds a suite")
told = os.path.join(STATE, "kind.txt")
code = gate.run("thin", "suite", [sys.executable, "-c", "import os; open(%r, 'w').write(os.environ.get(%r, ''))" % (told, gate.KIND_ENV)])
check(code == 0 and open(told).read() == "suite_lean3", "a run inside the lean take tells its command HEAVY_JOB_KIND=suite_lean3")
check(gate.release("thin", "suite") == 0 and not gate._entries("running"), "released as a suite")
code = gate.run("thin2", "suite", [sys.executable, "-c", "import os; open(%r, 'w').write(os.environ.get(%r, ''))" % (told, gate.KIND_ENV)])
saved = gate._read(gate._path("kinds.json"))
check(code == 0 and open(told).read() == "suite_lean3", "a run of a suite out of reach runs lean")
check(len(saved.get("suite_lean3", {}).get("runs_s", [])) == 2 and saved["suite"]["ram_gb"] == 1e12 and not saved["suite"].get("runs_s"),
    "its time goes to suite_lean3's row, the full suite's left alone: %s" % saved)
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tlean\tthin2\tsuite\t" in text and ", lean" in text.split("\tdone\tthin2\tsuite\t")[1].split("\n")[0],
    "the log says it went lean, and its done line")
check(gate.main(["take", "x", "suite_lean3"]) == 2, "suite_lean3 is no kind to take or run itself")
# 394 amended (10): what held the memory at the peak, and the working set
# at once beside the sum of each process's own peak.
check(gate.short_command('"C:\\Users\\x\\Godot_console.exe" --log-file "C:\\a b\\x.log" --headless --path . --scene res://tests/view_test.tscn')
    == "Godot_console.exe --headless --scene res://tests/view_test.tscn", "a Godot's command line, short: %s" % gate.short_command(
    '"C:\\Users\\x\\Godot_console.exe" --log-file "C:\\a b\\x.log" --headless --path . --scene res://tests/view_test.tscn'))
if os.name == "nt":
    gate.PEAK_LIST_SECONDS = 0.0
    code = gate.run("lister", "bench", [sys.executable, "-c", "x = bytearray(300 * 1024 * 1024); import time; time.sleep(3)"])
    with open(gate._path("heavy_jobs.log")) as log:
        done = [line for line in log if "\tdone\tlister\tbench\t" in line]
    check(code == 0 and done and "working set at once" in done[0], "the done line has the working set at once: %s" % (done[0].strip() if done else "none"))
    kept = gate._path("peaks", "lister-bench.txt")
    text = open(kept).read() if os.path.exists(kept) else ""
    # Its command line when Windows gave it; under load the one CIM read can come back empty or
    # late and the line names its pid alone (dungeon's landing, 11-13 12:06: "0.30  0.31  pid
    # 44012"), the 300 MB still kept, which is what this checks.
    named = "python" in text.lower() and "bytearray" in text
    unread = re.search(r"^ *0\.[23]\d +0\.[23]\d +pid \d+ *$", text, re.M) is not None
    check(named or unread, "the processes at the commit peak kept in peaks/ (%s): %s"
        % ("named" if named else "its command line unread under load", text.splitlines()[-1:]))
    gate.PEAK_LIST_SECONDS = 15.0
gate.LEAN_AFTER_SECONDS = after
gate.total_ram_gb = real_total
if saved_table is None:
    gate._retried(os.remove, gate._path("kinds.json"))
else:
    gate._write(gate._path("kinds.json"), saved_table)

print("== a run adopts its own ancestor's take, whatever the names (394 amended (11)) ==")
# Maps landed from a side worktree, wt-umbrage, under a take as "maps":
# land.sh, named for its folder, queued behind its own take 29.6 minutes.
check(gate.ancestors(os.getpid())[0] == os.getpid(), "a process is first among its own ancestors")
import subprocess
sibling = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
gate.take("other", "suite", sibling.pid)
check(gate._adopt_take("wt-umbrage", "suite") == (None, None), "a take another process holds, under another name: not adopted")
gate.release("other", "suite")
sibling.kill()
sibling.wait()
gate.take("maps", "suite", os.getpid())
child = subprocess.run([sys.executable, "-c", "import sys; sys.dont_write_bytecode = True; sys.path.insert(0, %r); import heavy_job as gate; "
    "gate.POLL_SECONDS = 0.05; gate.WATCH_SECONDS = 0.2; "
    "sys.exit(gate.run('wt-umbrage', 'suite', [sys.executable, '-c', 'pass']))" % os.path.dirname(os.path.abspath(gate.__file__))],
    env=dict(os.environ), timeout=60, capture_output=True, text=True)
check(child.returncode == 0 and "inside this tree's take" in child.stderr,
    "a run in a child process, as wt-umbrage, adopts the parent's take as maps: %s" % child.stderr.strip()[-200:])
entries = gate._entries("running")
check(len(entries) == 1 and entries[0]["tree"] == "maps", "the take is still maps', its holder's to release")
gate.release("maps", "suite")

print("== the state lock denied a moment ==")
# Windows answers PermissionError, not FileExistsError, while the lock is
# being deleted by its holder: economy's waiter died of it and lost its place.
real_open, denials = os.open, [3]
def flaky_open(path, *rest):
    if path.endswith("state.lock") and denials[0] > 0:
        denials[0] -= 1
        raise PermissionError(13, "Permission denied", path)
    return real_open(path, *rest)
os.open = flaky_open
try:
    with gate.StateLock():
        locked = True
except PermissionError:
    locked = False
os.open = real_open
check(locked and denials[0] == 0, "a denied state lock is waited on, as a held one")

# 394 amended (60): the runs from here to "a scene that died at launch" start real children in this
# process, and run()'s watcher stops the newest job when free RAM or commit falls under the margin.
# They test limits, nesting and measuring, not room, so they read a free figure of the test's own, as
# a real take does by HEAVY_JOB_TEST_FREE_GB (394 amended (50)): art-kit's stairs5 landing (11-16
# 17:06) met a short PC, the busy row's own sleeper was stopped three times ("free commit under
# 2 GB"), and it failed with exit 75 (MAX_RESTARTS) and no run recorded.
real_memory_runs = gate._memory
gate._memory = lambda: (64.0, 64.0)
print("== a gated run inside a gated run ==")
# ui's bench script run through the gate, and frame_budget.ps1 inside it
# asking for a bench again: bench is at most 1, so it queued behind its own
# parent forever (2026-10-17, 13 jobs stuck behind it).
script = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "heavy_job.py")
inner = ("import subprocess, sys; s = sys.argv[1]; py = sys.executable; "
    "t = subprocess.run([py, s, 'take', 'inner', 'suite']).returncode; "
    "r = subprocess.run([py, s, 'run', 'inner', 'bench', '--', py, '-c', 'raise SystemExit(7)'], timeout=60).returncode; "
    "g = subprocess.run([py, s, 'release', 'inner', 'suite']).returncode; "
    "sys.exit(r if t == 0 and g == 0 else 1)")
code = gate.run("outer", "bench", [sys.executable, "-c", inner, script])
check(code == 7, "the inner run goes straight through, its exit code back (got %s)" % code)
check(not gate._entries("running") and not gate._entries("queue"), "nothing left held or queued after")
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tnested\tinner\tbench\tinside outer bench" in text, "the log says it ran inside the outer run")

print("== a run's limit ==")
check(gate.limit_seconds({"max_minutes": 90}) == 5400.0, "no runs recorded: the kind's max_minutes")
check(gate.limit_seconds({"runs_s": [100.0, 120.0, 90.0]}) == gate.OVERRUN_FLOOR_SECONDS, "short runs: the floor")
check(gate.limit_seconds({"runs_s": [1000.0, 1200.0, 900.0, 5000.0]}) == 3 * 1100.0, "3x the median of the runs")
check(gate.limit_seconds({"runs_s": [100.0], "max_minutes": 90}, expect_minutes=600) == 36000.0, "--expect over all")
check(gate.limit_seconds({}) is None, "a kind with neither: no limit")
window = gate.HUNG_SECONDS
check(gate.hung([(0.0, 0.0), (window, 1.0)], window, 0.0)[0], "1 s of CPU in the window: hung")
check(not gate.hung([(0.0, 0.0), (window, 0.2 * window)], window, 0.0)[0], "a fifth of a core (npc's soak): not hung")
check(not gate.hung([(0.0, 0.0), (window - 1, 0.0)], window - 1, 0.0)[0], "not before the window has run")

print("== a run over its limit, hung, or busy ==")
sleeper = [sys.executable, "-c", sleeper_body(600)]  # Ten minutes: the bounds below are 120 s.
began = time.time()
code = gate.run("slow", "bench", sleeper, expect_minutes=0.05)
check(code == gate.STOPPED_CODE and time.time() - began < 120, "over its --expect (3 s, the sleeper 600): stopped, exit 5 (got %s after %.0f s)" % (
    code, time.time() - began))
check(not gate._entries("running"), "and nothing left held")
real_window, gate.HUNG_SECONDS = gate.HUNG_SECONDS, 4.0
began = time.time()
code = gate.run("idle", "bench", sleeper)
check(code == gate.STOPPED_CODE and time.time() - began < 120, "idle the whole window (4 s, the sleeper 600): stopped as hung, exit 5 (got %s after %.0f s)" % (
    code, time.time() - began))
# A wider window for the busy one: a 4 s window can be mostly the child's
# own start on a loaded machine (lore's landing beside an import, 688 s,
# 2026-10-21: stopped as hung with nothing wrong).
gate.HUNG_SECONDS = 10.0
code = gate.run("busy", "bench", [sys.executable, "-c", "import time\nend = time.time() + 20\nwhile time.time() < end: pass"])
check(code == 0, "busy the whole window: left to finish (got %s)" % code)
gate.HUNG_SECONDS = real_window
runs = gate.kinds()["bench"].get("runs_s", [])
check(runs and runs[-1] >= 19.0, "a clean run's time recorded for the kind's limit: %s" % runs)
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\toverrun\tslow\tbench\t" in text and "\thung\tidle\tbench\t" in text, "the log says overrun and hung")
busy = [line.split("\t")[1] for line in text.splitlines() if "\tbusy\tbench\t" in line]
check("overrun" not in busy and "hung" not in busy, "and the busy one neither: %s" % busy)

print("== RAM and commit told apart ==")
# What a GPU job puts on the card is charged to commit with no RAM behind it:
# trellis_mesh's 28.9 GB, one figure, held it out of reach of 32 GB free.
margins = gate.MARGIN_GB, gate.COMMIT_MARGIN_GB
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 8.0
mesh = {"kind": "trellis_mesh", "ram_gb": 9.0, "commit_gb": 28.9, "gpu_gb": 23.6, "gpu": True}
check(gate.decide(mesh, [], True, 32.0, 30.0, 40.0) == (True, ""), "RAM checked on RAM, commit on commit: it starts")
ok, why = gate.decide(mesh, [], True, 32.0, 30.0, 34.7)
check(not ok and why.startswith("commit:"), "short of commit, it waits on commit: %s" % why)
check(not gate.out_of_reach(mesh, [], 32.0, 40.0) and gate.out_of_reach(mesh, [], 32.0, 30.0), "out of reach by commit alone")
holding = [{"kind": "trellis_mesh", "ram_gb": 9.0, "commit_gb": 28.9, "gpu": True, "using_gb": 5.0, "using_commit_gb": 27.0}]
check(abs(gate.reserved_commit_gb(holding) - 1.9) < 1e-6 and gate.reserved_gb(holding) == 4.0, "owed: each by its own use")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = margins
old = {"ram_gb": 28.86, "gpu_gb": 23.56, "gpu": True}
check(gate._split(dict(old), 9.0) == dict(old, ram_gb=9.0, commit_gb=28.86), "an old GPU row: its figure is commit, RAM back to its first")
check(gate._split({"ram_gb": 9.9, "gpu": False}, 6.5) == {"ram_gb": 9.9, "commit_gb": 9.9, "gpu": False}, "an old CPU row: both the same")
code = gate.run("mem", "godot_import", [sys.executable, "-c", "x = bytearray(300 * 1024 * 1024); import time; time.sleep(3)"])
row = gate.kinds()["godot_import"]
check(code == 0 and row.get("last_peak_gb", 0) >= 0.25 and row.get("last_commit_gb", 0) >= 0.25,
    "a run measures both: RAM %s, commit %s" % (row.get("last_peak_gb"), row.get("last_commit_gb")))

gate._memory = real_memory_runs
check(gate._memory is real_memory_runs, "the runs' own free figure given back (394 amended (60))")

print("== a scene that died at launch ==")
# Decision 530: tests/run.sh notes each in the gate's log, and the summary counts them.
check(gate.main(["note", "suite", "stopped", "x"]) == 2, "note takes only its own events")
check(gate.main(["note", "suite", "launch", "items_test", "exit", "127", "at", "launch"]) == 0, "a launch failure noted")
with open(os.path.join(STATE, "heavy_jobs.log")) as handle:
    noted = [line for line in handle if "\tlaunch\tsuite\tsuite\t" in line]
check(len(noted) == 1 and "items_test exit 127 at launch; free RAM" in noted[0], "logged with free RAM and commit: %s" % noted)
shown = io.StringIO()
with contextlib.redirect_stdout(shown):
    gate.summary(datetime.date.today().isoformat())
check("launch: items_test" in shown.getvalue() and "1 launch" in shown.getvalue(), "the summary lists and counts it")
# 530 amended: a crash at launch carries its top frame and backtrace, and the
# summary groups crashes by top frame, the backtrace left in the log.
for scene in ("anim_rig_test", "view_test"):
    gate.main(["note", "suite", "launch", scene, "exit 139 at launch; crashed (Program crashed with signal 11) at main+40d4d61;",
        "backtrace: main+40d4d61 main+61555f"])
shown = io.StringIO()
with contextlib.redirect_stdout(shown):
    gate.summary(datetime.date.today().isoformat())
check("launch crashes by top frame: main+40d4d61 2" in shown.getvalue() and "3 launch" in shown.getvalue()
    and "backtrace:" not in shown.getvalue(), "crashes grouped by top frame, the backtrace kept to the log: %s" % shown.getvalue().splitlines()[-1])
# 394 amended (51): off Windows (saturn's run.sh) with no HEAVY_JOBS_DIR, a note only prints its
# detail; with one (this test, a Linux test of the gate), it logs as on Windows.
saved51 = (os.name, os.environ.get("HEAVY_JOBS_DIR"), gate.STATE_DIR)
here51 = tempfile.mkdtemp(prefix="note51_")
before51 = os.path.getsize(os.path.join(STATE, "heavy_jobs.log"))
try:
    gate.STATE_DIR = os.path.join(here51, "state")  # Where it would write, were the guard to fail: never the real one.
    os.name = "posix"
    os.environ.pop("HEAVY_JOBS_DIR", None)
    shown = io.StringIO()
    with contextlib.redirect_stdout(shown):
        code51 = gate.main(["note", "suite", "timeout", "view_test after 300s"])
    check(code51 == 0 and shown.getvalue().strip() == "view_test after 300s" and not os.path.exists(gate.STATE_DIR),
        "off Windows, no HEAVY_JOBS_DIR: the detail printed, exit 0, no state folder made (%r)" % shown.getvalue())
    os.environ["HEAVY_JOBS_DIR"] = STATE
    os.environ["HEAVY_JOB_TEST_FREE_GB"] = "64"  # This PC has no /proc/meminfo to read as Linux.
    gate.STATE_DIR = STATE
    with contextlib.redirect_stdout(io.StringIO()):
        code51 = gate.main(["note", "suite", "timeout", "view_test after 300s"])
    check(code51 == 0 and os.path.getsize(os.path.join(STATE, "heavy_jobs.log")) > before51,
        "off Windows with HEAVY_JOBS_DIR: logged")
finally:
    os.environ.pop("HEAVY_JOB_TEST_FREE_GB", None)
    os.name = saved51[0]
    if saved51[1] is None:
        os.environ.pop("HEAVY_JOBS_DIR", None)
    else:
        os.environ["HEAVY_JOBS_DIR"] = saved51[1]
    gate.STATE_DIR = saved51[2]
    shutil.rmtree(here51, ignore_errors=True)

print("== a child's exit code as a shell sees it ==")
# A killed Git Bash hands Windows its wait status (signal 9: 2304), which a
# shell reads modulo 256 as 0: economy's landing pushed over a killed suite
# (2026-10-23). run returns 128 + the signal, never 0 for a failure.
check([gate.shell_code(c) for c in (0, 1, 5, 137, 255)] == [0, 1, 5, 137, 255], "0 to 255 as they are")
check(gate.shell_code(2304) == 137 and gate.shell_code(15 << 8) == 143, "a signal's wait status: 128 + the signal")
check(all(gate.shell_code(c) != 0 for c in (256, 512, -1073741510, -1)), "any other out of range: never 0")
code = gate.run("killed", "suite", [sys.executable, "-c", "import sys; sys.exit(2304)"])
check(code == 137, "run hands on 137 for a child that exited 2304 (%s)" % code)

print("== backfill through the queue (394 amended (18)) ==")
# Since 394 amended (45) a bench that cannot start is passed outright, never by backfill: the
# rules of 18, 28 and 40 stand for any kind that excludes others, here "exclusive", a test-only
# copy of the bench kind (bench_passable takes only "bench").
gate.KINDS["exclusive"] = dict(gate.KINDS["bench"])
import subprocess
real_poll, gate.POLL_SECONDS = gate.POLL_SECONDS, 0.1
real_total, gate.total_ram_gb = gate.total_ram_gb, lambda: None
gate._write(gate._path("kinds.json"), dict(backfill_runs, exclusive=dict(gate.KINDS["exclusive"], runs_s=[300.0])))
for folder in ("queue", "running"):
    for each in gate._entries(folder):
        gate._retried(os.remove, gate._path(folder, each["file"]))
# A suite's take running 100 s, a bench queued behind it by a live waiter.
gate._write(gate._path("running", "land-suite-%d.json" % os.getpid()), {"tree": "land", "kind": "suite", "pid": os.getpid(),
    "pid_since": gate.started_at(os.getpid()), "started": time.time() - 100, "queued": time.time() - 100, "ram_gb": 0.1, "gpu": False, "using_gb": 0.1,
    "watched": False})
gate._write(gate._path("queue", "%019d-environment-1.json" % time.time_ns()), {"tree": "environment", "kind": "exclusive", "pid": None,
    "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time()})
started = time.time()
code = gate.run("ui", "scene", [sys.executable, "-c", "pass"])
check(code == 0 and time.time() - started < 120, "a scene runs at once past the bench, which never ends (%.0f s)" % (time.time() - started))
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tbackfill\tui\tscene\tpast environment exclusive, waiting on suite due in " in text, "the log says so")
for each in gate._entries("queue"):
    gate._retried(os.remove, gate._path("queue", each["file"]))  # A waiter may hold it open a moment (Windows).
gate._retried(os.remove, gate._path("running", "land-suite-%d.json" % os.getpid()))
# A backfilled scene still running when the suite has gone: the bench's wait
# from then is logged as late.
child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(6)"])
gate._write(gate._path("running", "ui-scene-%d.json" % child.pid), {"tree": "ui", "kind": "scene", "pid": child.pid,
    "pid_since": gate.started_at(child.pid), "started": time.time(), "queued": time.time() - 100, "ram_gb": 0.1, "gpu": False, "using_gb": 0.1,
    "watched": False, "backfill": {"past": "environment exclusive", "due": time.time() - 1}})
shown = io.StringIO()
with contextlib.redirect_stdout(shown):
    gate.status()
check("(went past environment exclusive, due by " in shown.getvalue(), "status shows it: %s" % shown.getvalue().splitlines()[1:2])
gate.take("environment", "exclusive", os.getpid())
child.wait()
gate.release("environment", "exclusive")
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tbackfill_late\tenvironment\texclusive\twaited " in text, "the bench's wait on it logged as late")
started_line = [line for line in text.splitlines() if "\tstart\tenvironment\texclusive\t" in line]
check(started_line and "first in the queue)" in started_line[-1], "its start says how long it was first in the queue: %s" % started_line[-1:])
# A job behind the head while a backfilled scene holds them both: those
# minutes are the head's, never logged as late again (only the head's own
# wait). The scene ends before the head goes; before, it was logged late.
child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(3)"])
gate._write(gate._path("running", "ui-scene-%d.json" % child.pid), {"tree": "ui", "kind": "scene", "pid": child.pid,
    "pid_since": gate.started_at(child.pid), "started": time.time(), "queued": time.time() - 100, "ram_gb": 0.1, "gpu": False, "using_gb": 0.1,
    "watched": False, "backfill": {"past": "environment exclusive", "due": time.time() - 1}})
first = "%019d-front-1.json" % time.time_ns()
gate._write(gate._path("queue", first), {"tree": "front", "kind": "exclusive", "pid": None,
    "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time()})
threading = __import__("threading")
# The head leaves once the scene has ended, not at a fixed time: under load the
# scene's python took longer to start than a 5 s timer allowed, the head left
# while the scene still held "behind", and its wait was logged late (terrain's
# landing, 11-12 10:51; release's report).
def head_leaves(scene=child):
    scene.wait()
    time.sleep(1.0)
    gate._retried(os.remove, gate._path("queue", first))
threading.Thread(target=head_leaves).start()
gate.take("behind", "exclusive", os.getpid())
child.wait()
gate.release("behind", "exclusive")
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tbackfill_late\tbehind\texclusive\t" not in text, "a job behind the head held by it too: not logged late")
shown = io.StringIO()
with contextlib.redirect_stdout(shown):
    gate.summary(datetime.date.today().isoformat())
check("1 backfill, 1 late (" in shown.getvalue(), "the summary counts both: %s" % [line for line in shown.getvalue().splitlines() if "late" in line])
gate.POLL_SECONDS = real_poll
gate.total_ram_gb = real_total
gate._retried(os.remove, gate._path("kinds.json"))

print("== a take's own processes, and kinds never measured (394 amended (20)) ==")
# comfy_batch is only ever taken, so never measured: its first 6 GB stood for
# its commit while its ComfyUI server used up the machine's (2026-11-04).
if os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))
fresh = gate.kinds()
check(fresh["comfy_batch"]["commit_gb"] == 20.0, "comfy_batch's commit estimate before any measure: 20 GB")
check(fresh["godot_export"]["commit_gb"] == 2 * gate.KINDS["godot_export"]["ram_gb"], "an unmeasured kind: commit at twice its RAM")
gate._write(gate._path("kinds.json"), {"godot_export": dict(gate.KINDS["godot_export"], ram_gb=2.5, commit_gb=2.6)})
check(gate.kinds()["godot_export"]["commit_gb"] == 2.6, "a measured one: its own")
gate._write(gate._path("kinds.json"), {"godot_export": {"ram_gb": 2.5, "gpu_gb": 0.0, "gpu": False}})
check(gate.kinds()["godot_export"]["commit_gb"] == 2.5, "an old measured row without commit: as before (_split)")
gate._retried(os.remove, gate._path("kinds.json"))
# measure_attached with made-up numbers: sums now, peaks kept, a gone one nothing.
me = {"pid": os.getpid(), "since": gate.started_at(os.getpid())}
entry = {"attached": [dict(me), {"pid": 99999999, "since": 1}]}
numbers = {os.getpid(): (1.0, 3.0, 1.5, 4.0)}
check(gate.measure_attached(entry, lambda pid: numbers.get(pid)) and entry["using_gb"] == 1.0 and entry["using_commit_gb"] == 3.0
    and entry["attached_peak_commit_gb"] == 4.0, "attached: its use now and its peak (%s)" % entry)
numbers[os.getpid()] = (0.5, 1.0, 1.5, 4.0)
gate.measure_attached(entry, lambda pid: numbers.get(pid))
check(entry["using_commit_gb"] == 1.0 and entry["attached_peak_commit_gb"] == 4.0, "falls with it, the peak kept")
check(not gate.measure_attached({}, lambda pid: None), "an entry with nothing attached: untouched")
# Through take, attach and release: a child holding about 300 MB.
import subprocess
holder = subprocess.Popen([sys.executable, "-c", "import time; block = bytearray(300 * 1024 * 1024); time.sleep(30)"])
time.sleep(2)
check(gate.main(["attach", "art", "godot_export", "--pid", str(holder.pid)]) == 1, "attach with no take: refused")
gate.take("art", "godot_export", os.getpid())
check(gate.main(["attach", "art", "godot_export", "--pid", str(holder.pid)]) == 0, "attach to the take")
with gate.StateLock():
    held = [each for each in gate._entries("running") if each["tree"] == "art"]
check(len(held) == 1 and held[0].get("using_commit_gb", 0.0) >= 0.25, "the take's use is the attached child's: %.2f GB commit" % (
    held[0].get("using_commit_gb", 0.0) if held else -1))
check(gate.reserved_commit_gb(held) < gate.commit_of(held[0]), "and what it is owed shrinks by it")
holder.kill()
holder.wait()
gate.release("art", "godot_export")
row = gate.kinds()["godot_export"]
check(row.get("last_commit_gb", 0.0) >= 0.25 and row["commit_gb"] >= 0.25, "release records the attached peak as the kind's: %s" % row.get("last_commit_gb"))
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tattach\tart\tgodot_export\tpid " in text and "attached peak " in text, "the log has the attach and the peak")
if os.path.exists(gate._path("kinds.json")):  # Not there when the attach failed: the FAILs above say why.
    gate._retried(os.remove, gate._path("kinds.json"))

print("== a waiter re-reads its estimate at every look (394 amended (24)) ==")
import threading
real_memory, real_total_ram, real_poll = gate._memory, gate.total_ram_gb, gate.POLL_SECONDS
real_margins = gate.MARGIN_GB, gate.COMMIT_MARGIN_GB
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0  # The real ones: this part is about room (earlier parts set none).
gate._memory = lambda: (40.0, 40.0)
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.05
for each in gate._entries("queue") + gate._entries("running"):
    folder = "running" if os.path.exists(gate._path("running", each["file"])) else "queue"
    gate._retried(os.remove, gate._path(folder, each["file"]))
def owed_job(tree, kind, ram):
    # Running, owed all of [ram] (nothing used yet): 40 GB free, 15 owed, 25 to give.
    gate._write(gate._path("running", "%s-%s-%d.json" % (tree, kind, os.getpid())), {"tree": tree, "kind": kind,
        "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()), "queued": time.time(), "started": time.time(),
        "ram_gb": ram, "commit_gb": ram, "gpu": False, "using_gb": 0.0, "using_commit_gb": 0.0, "watched": True})
def until(condition, seconds=30.0):
    end = time.time() + seconds
    while not condition() and time.time() < end:
        time.sleep(0.05)
    return condition()
def trees(folder):
    return [each["tree"] for each in gate._entries(folder)]
saved_kinds = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=20.0, commit_gb=1.0)})
owed_job("held", "godot_import", 15.0)
waiter = threading.Thread(target=lambda: gate.take("late", "scene", os.getpid()), daemon=True)
waiter.start()
until(lambda: trees("queue") == ["late"])
time.sleep(0.5)
check(trees("queue") == ["late"], "queued under a 20 GB estimate, 25 GB to give: it waits (%s)" % trees("queue"))
gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=2.0, commit_gb=1.0)})
check(until(lambda: "late" in trees("running")), "the estimate falls to 2 GB: the same waiter starts, not requeued (%s)" % trees("running"))
waiter.join(5)
gate.release("late", "scene")
# A suite first in the queue waits on memory the running job will give back (25 + 8 wanted, 25 to give):
# the scene behind it, in reach, never goes past it.
gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=2.0, commit_gb=1.0),
    "suite": dict(gate.KINDS["suite"], ram_gb=25.0, commit_gb=1.0, lean_first=False)})
gate._write(gate._path("queue", "%019d-first-%d.json" % (time.time_ns(), os.getpid())), {"tree": "first", "kind": "suite",
    "pid": None, "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time()})
behind = threading.Thread(target=lambda: gate.take("behind", "scene", os.getpid()), daemon=True)
behind.start()
until(lambda: trees("queue") == ["first", "behind"])
time.sleep(1.0)
check(trees("queue") == ["first", "behind"] and "behind" not in trees("running"),
    "a scene behind a suite waiting on memory stays behind it: the suite is never delayed (%s)" % trees("queue"))
def clear_all():
    # The waiter may move its row from queue to running between the listing and the
    # removal: "first" gone, "behind" starts (11-13, a FileNotFoundError here).
    for each in gate._entries("queue") + gate._entries("running"):
        for folder in ("running", "queue"):
            try:
                gate._retried(os.remove, gate._path(folder, each["file"]))
            except FileNotFoundError:
                pass
clear_all()
behind.join(5)
clear_all()
check(gate.run("phys", "scene", ["bash", "tests/net_test.sh"]) == 2 and not trees("queue"),
    "net_test under scene: refused before it queues (run it as net)")
check([gate.many_godot_test(each) for each in (["powershell", "-File", "tests\\net_test.ps1"],
    ["godot", "--scene", "res://tests/net_test.tscn"], ["sh", "-c", "sh tests/net_test.sh x"])] == ["net_test"] * 3,
    "net_test named by its file, any path or quoting")
check(gate.many_godot_test(["godot", "--path", ".", "--scene", "tests/free_net_test.tscn"]) is None
    and gate.many_godot_test(["godot", "--scene", "tests/net_test_x.tscn"]) is None,
    "a name it is part of is no match (combat's free_net_test, a single Godot, 11-10)")
check("net" in gate.kinds() and gate.kinds()["net"]["max_running"] == 1 and "bench" in gate.kinds()["net"]["excludes"],
    "net, a kind of its own: one at a time, never beside a bench")
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = real_memory, real_total_ram, real_poll
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved_kinds is not None:
    gate._write(gate._path("kinds.json"), saved_kinds)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== release moves one queued entry to the front (394 amended (25)) ==")
gate._memory = lambda: (40.0, 40.0)
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.05
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
saved_kinds = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=2.0, commit_gb=1.0, lean_first=False),
    "bench": dict(gate.KINDS["bench"], ram_gb=2.0, commit_gb=1.0)})
def clear_gate():
    # A live waiter thread may drop or rename its own entry between the listing
    # and the remove (combat's landing, 11-15 00:54: FileNotFoundError on the
    # tour's queue file): a file already gone counts as cleared, and the folders
    # are listed again until both are empty.
    for attempt in range(20):
        entries = gate._entries("queue") + gate._entries("running")
        if not entries:
            return
        for each in entries:
            folder = "running" if os.path.exists(gate._path("running", each["file"])) else "queue"
            try:
                gate._retried(os.remove, gate._path(folder, each["file"]))
            except FileNotFoundError:
                pass
        time.sleep(0.02)
    # Still not empty after 20 passes (release's note): said here, so a later
    # row failing on a dirty gate names its cause.
    left = ["%s/%s" % (each["tree"], each["kind"]) for each in gate._entries("queue") + gate._entries("running")]
    check(not left, "clear_gate emptied the gate's queue and running folders (left: %s)" % left)
def queued(tree, kind, waiter=True):
    name = "%019d-%s-%d.json" % (time.time_ns(), tree, os.getpid())
    entry = {"tree": tree, "kind": kind, "pid": None, "queued": time.time()}
    if waiter:
        entry.update(waiter=os.getpid(), waiter_since=gate.started_at(os.getpid()))
    gate._write(gate._path("queue", name), entry)
    time.sleep(0.01)
    return name
def queue_of():
    return ["%s %s" % (each["tree"], each["kind"]) for each in gate._entries("queue")]
clear_gate()
queued("art", "suite")
queued("ui", "bench")
late = queued("fix", "suite")
check(gate.main(["front", "fix", "suite", "--by", "perf", "--why", "mine"]) == 2 and queue_of()[-1] == "fix suite",
    "front by another tree: refused, nothing moved (%s)" % queue_of())
check(gate.main(["front", "fix", "suite", "--by", "release"]) == 2, "front with no --why: refused")
check(gate.main(["front", "nobody", "suite", "--by", "release", "--why", "x"]) == 3, "front of an entry not queued: refused")
check(gate.main(["front", "fix", "suite", "--by", "release", "--why", "view_test's back step fails every landing"]) == 0
    and queue_of() == ["fix suite", "art suite", "ui bench"], "release fronts it: first among the waiters (%s)" % queue_of())
check(os.path.exists(gate._path("queue", late)), "its ticket keeps its name: its waiter still finds it")
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check("\tfront\tfix\tsuite\tby release, why: view_test's back step fails every landing; jumped: art suite, ui bench" in text,
    "the log has who fronted it, why, and whom it jumped")
check("\trefused\tfix\tsuite\tfront by perf" in text, "and the refused front")
queued("other", "suite")
check(gate.main(["front", "other", "suite", "--by", "release", "--why", "y"]) == 3 and queue_of()[-1] == "other suite",
    "a second front while the first still waits: refused")
out = io.StringIO()
with contextlib.redirect_stdout(out):
    gate.summary(datetime.date.today().isoformat())
check("fix suite front: by release, why: view_test's back step" in out.getvalue(), "the day's summary lists the front")
clear_gate()
queued("art", "suite")
queued("ghost", "suite", waiter=False)
check(gate.main(["front", "ghost", "suite", "--by", "release", "--why", "z"]) == 3 and queue_of()[0] == "art suite",
    "an entry with no live waiter: refused, nothing moved")
# The coordinator's case: a suite running and a bench queued ahead. The fronted suite never starts
# beside the running one nor slips the suite/bench exclusion, and the bench it passed still runs.
clear_gate()
owed_job("main", "suite", 2.0)
bench = threading.Thread(target=lambda: gate.take("ui", "bench", os.getpid()), daemon=True)
bench.start()
until(lambda: queue_of() == ["ui bench"])
landing = threading.Thread(target=lambda: gate.take("fix", "suite", os.getpid()), daemon=True)
landing.start()
until(lambda: queue_of() == ["ui bench", "fix suite"])
check(gate.main(["front", "fix", "suite", "--by", "release", "--why", "every landing pays for it"]) == 0
    and queue_of() == ["fix suite", "ui bench"], "fronted past the bench (%s)" % queue_of())
time.sleep(1.0)
check(trees("running") == ["main"], "a suite running: the fronted suite waits for it (suite at most 1), the bench too (%s)" % trees("running"))
for each in gate._entries("running"):
    gate._retried(os.remove, gate._path("running", each["file"]))
check(until(lambda: trees("running") == ["fix"]), "the running suite done: the fronted one starts (%s)" % trees("running"))
time.sleep(0.5)
check(trees("running") == ["fix"] and queue_of() == ["ui bench"], "the bench never beside it (%s, %s)" % (trees("running"), queue_of()))
landing.join(5)
gate.release("fix", "suite")
check(until(lambda: trees("running") == ["ui"]), "the suite released: the bench it passed runs (%s)" % trees("running"))
bench.join(5)
gate.release("ui", "bench")
clear_gate()
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = real_memory, real_total_ram, real_poll
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved_kinds is not None:
    gate._write(gate._path("kinds.json"), saved_kinds)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== status says why each row waits, and what each running job is owed (394 amended (26)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
gate.total_ram_gb = lambda: None
saved_kinds = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=18.0, commit_gb=1.0, lean_first=False),
    "scene": dict(gate.KINDS["scene"], ram_gb=1.3, commit_gb=1.0)})
clear_gate()
owed_job("builder", "suite", 18.0)  # Owed all 18 GB: 26 free, 8 to give.
queued("items", "scene")
queued("npc", "scene")
queued("import", "godot_import")
def status_lines(free):
    gate._memory = lambda: (free, free)
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        gate.status()
    return out.getvalue().splitlines()
lines = status_lines(26.0)
check(lines[0].endswith("; owed to running jobs: RAM 18.0 GB, commit 18.0 GB"), "the first line ends with what is owed: %s" % lines[0])
check(lines[1].startswith("running builder suite, ") and lines[1].endswith("; owed 18.0 GB"), "a running job's line ends with its owed: %s" % lines[1])
check(lines[2].startswith("queued items scene, ") and "; waits: " in lines[2] and "wanted" in lines[2],
    "the head waits on memory, saying so: %s" % lines[2])
check(lines[3].startswith("queued npc scene, ") and "; waits: behind the head, items scene, which waits on: " in lines[3],
    "the scene behind it: behind that head: %s" % lines[3])
check(lines[4].startswith("queued import godot_import, ") and "; waits: behind the head" in lines[4],
    "and the import behind a head waiting on memory (first come for memory): %s" % lines[4])
lines = status_lines(40.0)
check(lines[2].endswith("; may start at its next look"), "with room, the head may start: %s" % lines[2])
reasons = gate.queue_reasons(gate._entries("queue"), gate._entries("running"), 26.0, 26.0, None)
check(len(reasons) == 3 and reasons[0].startswith("waits: "), "queue_reasons, read only: %s" % reasons)
check([each["tree"] for each in gate._entries("queue")] == ["items", "npc", "import"], "status moved nothing")
clear_gate()
gate._memory, gate.total_ram_gb = real_memory, real_total_ram
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved_kinds is not None:
    gate._write(gate._path("kinds.json"), saved_kinds)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== a long --expect scene behind a bench holds no shorter scene (394 amended (28)) ==")
# 11-10: playtest's tour (--expect 25) behind terrain's bench while suites ran
# back to back: it could never go past the bench, and those behind judged it by
# the scene kind's runs, saw it free to go, and waited behind it 84 minutes.
check(gate.backfill_length(dict(gate.KINDS["scene"], runs_s=[100.0], expect_s=1500.0)) == 1500.0,
    "a row from a queue entry counts on its waiter's --expect")
check(gate.backfill_length(dict(gate.KINDS["scene"], runs_s=[100.0], expect_s=1500.0), expect_minutes=2) == 120.0,
    "its own waiter's --expect first")
now = 10000.0
short_row = dict(gate.KINDS["scene"], kind="scene")
suite_on = dict(running(6, 6), kind="suite", started=now - 30)
long_runs = {"suite": dict(gate.KINDS["suite"], runs_s=[800.0]), "scene": dict(gate.KINDS["scene"], runs_s=[100.0]),
    "exclusive": dict(gate.KINDS["exclusive"], runs_s=[300.0])}
bench_ahead = dict(gate.KINDS["exclusive"], kind="exclusive", tree="terrain")
tour = dict(short_row, tree="playtest", expect_s=1500.0)
ok, _, why, holder = gate.passes_held(tour, [bench_ahead], [suite_on], 60.0, None, long_runs, now, gate.backfill_length(tour))
check(not ok and holder == 0 and "needs 1500 s" in why, "the tour may not go past the bench: %s" % why)
ok, past, _, holder = gate.passes_held(short_row, [bench_ahead, tour], [suite_on], 60.0, None, long_runs, now, 125.0)
check(ok and holder is None and [each["kind"] for each in past] == ["exclusive"],
    "a short scene behind it goes past both, the bench by backfill")
two_scenes = [suite_on, dict(running(1, 1), kind="scene", started=now), dict(running(1, 1), kind="scene", started=now)]
ok, _, _, holder = gate.passes_held(short_row, [bench_ahead, tour], two_scenes, 60.0, None, long_runs, now, 125.0)
check(not ok and holder == 1, "with two scenes running the tour waits on its kind: it holds the scene behind it")
check(not gate.passes(short_row, [dict(short_row, tree="a")], [dict(running(1, 1), kind="scene")] * 2, 60.0, None,
    long_runs, now, 125.0)[0], "a scene waiting on the cap holds the same kind, as before")
# The same through the waiters: a suite running, a bench queued, the tour, three short scenes.
gate._memory = lambda: (40.0, 40.0)
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.05
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
saved_kinds = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=6.0, commit_gb=1.0, lean_first=False, runs_s=[800.0]),
    "scene": dict(gate.KINDS["scene"], ram_gb=1.0, commit_gb=1.0, runs_s=[100.0]),
    "exclusive": dict(gate.KINDS["exclusive"], ram_gb=2.0, commit_gb=1.0, runs_s=[300.0])})
clear_gate()
gate._write(gate._path("running", "physics-suite-%d.json" % os.getpid()), {"tree": "physics", "kind": "suite",
    "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()), "queued": time.time() - 60, "started": time.time() - 30,
    "ram_gb": 6.0, "commit_gb": 1.0, "gpu": False, "using_gb": 6.0, "using_commit_gb": 1.0, "watched": True})
queued("terrain", "exclusive")
long_waiter = threading.Thread(target=lambda: gate.wait_turn("playtest", "scene", os.getpid(), False, 25), daemon=True)
long_waiter.start()
until(lambda: queue_of() == ["terrain exclusive", "playtest scene"])
entry = [each for each in gate._entries("queue") if each["tree"] == "playtest"]
check(entry and entry[0].get("expect_s") == 1500.0, "the tour's queue entry carries its --expect (%s)" % entry)
shorts = []
for name in ("ea1", "ea2", "ea3"):
    shorts.append(threading.Thread(target=lambda name=name: gate.take(name, "scene", os.getpid()), daemon=True))
    shorts[-1].start()
    until(lambda name=name: name in trees("queue") + trees("running"))
check(until(lambda: sorted(trees("running")) == ["ea1", "ea2", "physics"]),
    "beside the suite, the first two short scenes run past the bench and the tour (%s)" % trees("running"))
time.sleep(0.5)
check(queue_of() == ["terrain exclusive", "playtest scene", "ea3 scene"], "the tour and the third wait (%s)" % queue_of())
lines = status_lines(40.0)
tour_line = [each for each in lines if each.startswith("queued playtest scene")]
check(tour_line and "; waits: behind the head, terrain exclusive, which waits on: " in tour_line[0]
    and "; going past it needs 1500 s" in tour_line[0], "status names the bench as what holds the tour, and why: %s" % tour_line)
third = [each for each in lines if each.startswith("queued ea3 scene")]
check(third and "; waits: behind playtest scene (2nd in the queue), which waits on: " in third[0],
    "the third waits on the tour (three jobs running, two of them scenes): %s" % third)
gate.release("ea1", "scene")
check(until(lambda: "ea3" in trees("running")), "a scene done: the third starts, the tour still waits (%s)" % trees("running"))
check(queue_of() == ["terrain exclusive", "playtest scene"], "(%s)" % queue_of())
gate.release("ea2", "scene")
gate.release("ea3", "scene")
clear_gate()  # The tour's waiter finds its place dropped and ends.
long_waiter.join(5)
for each in shorts:
    each.join(5)
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = real_memory, real_total_ram, real_poll
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved_kinds is not None:
    gate._write(gate._path("kinds.json"), saved_kinds)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== estimates by the working set at once (394 amended (27)) ==")
saved_kinds = gate._read(gate._path("kinds.json"))
row = {"ram_gb": 20.5, "ram_once_gb": 15.0, "ram_peaks_gb": 20.5}
gate.record_ram(row, 17.7, 20.0)
check(row["ram_once_gb"] == 17.7 and row["ram_peaks_gb"] == 20.4 and row["ram_gb"] == 17.7
    and row["last_once_gb"] == 17.7 and row["last_peak_gb"] == 20.0,
    "a run: each measure under the same rule (up at once, down a fifth), ram_gb at once: %s" % row)
gate.record_ram(row, 12.0, 14.0)
check(row["ram_once_gb"] == 16.56 and row["ram_gb"] == 16.56, "down a fifth toward the run: %s" % row)
fresh = gate.record_ram({"ram_gb": 6.5}, 4.0, 5.0)
check(fresh["ram_once_gb"] == 6.0 and fresh["ram_peaks_gb"] == 6.2 and fresh["ram_gb"] == 6.0,
    "a row with neither yet starts both from ram_gb: %s" % fresh)
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=20.4, ram_once_gb=16.56, ram_peaks_gb=20.4)})
check(gate.kinds()["suite"]["ram_gb"] == 16.56, "kinds: ram_gb is the at-once estimate")
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=21.0, ram_once_gb=16.56, ram_peaks_gb=20.4)})
check(gate.kinds()["suite"]["ram_gb"] == 16.56, "over a ram_gb an older heavy_job.py wrote from summed peaks")
check(gate.measures(gate.kinds()["suite"]) == "; RAM by at once 16.6, summed peaks 20.4", "both figures shown: %s" % gate.measures(gate.kinds()["suite"]))
shown = io.StringIO()
with contextlib.redirect_stdout(shown):
    shown_code = gate.main(["kinds"])
suite_line = [line for line in shown.getvalue().splitlines() if line.startswith("suite ")]
check(shown_code == 0 and suite_line and suite_line[0].endswith("; RAM by at once 16.6, summed peaks 20.4"),
    "heavy_job kinds prints, both figures on the suite's line: %s" % (suite_line[0] if suite_line else "none"))
gate.RAM_MEASURE = gate.SUMMED_PEAKS
check(gate.kinds()["suite"]["ram_gb"] == 20.4 and gate.measures(gate.kinds()["suite"]).startswith("; RAM by summed peaks 20.4"),
    "RAM_MEASURE back to summed peaks: every kind back at once")
gate.RAM_MEASURE = gate.AT_ONCE
lines = ["2026-11-10T0%d:00:00\tdone\tt\tsuite\texit 0, 800 s, peak 17.0 GB, commit 14.0 GB, working set at once %.1f GB\n" % (i, v)
    for i, v in enumerate((14.0, 16.0, 13.0))]
lines.append("2026-11-10T05:00:00\tdone\tt\tsuite\texit 0, 1250 s, peak 7.0 GB, commit 5.6 GB, working set at once 5.8 GB, lean\n")
lines.append("2026-11-10T06:00:00\tdone\tt\tsuite\treleased after 900 s\n")
check(gate.seeded_once("suite", None, lines) == round(max(13.0, 0.8 * 16.0 + 0.2 * 13.0), 2),
    "seeded from the log: its full runs replayed, the lean one and a release left out: %s" % gate.seeded_once("suite", None, lines))
check(gate.seeded_once("suite_lean3", "suite", lines) == 5.8, "a variant from its kind's lean runs")
check(gate.seeded_once("bench", None, lines) is None, "a kind with no runs in the log: none")
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=20.5), "bench": dict(gate.KINDS["bench"], ram_gb=3.0)})
check(gate.seed_measures(), "seed_measures writes once")
seeded = gate._read(gate._path("kinds.json"))
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
want = gate.seeded_once("suite", None, text.splitlines(True))
check(seeded["suite"]["ram_peaks_gb"] == 20.5 and seeded["suite"]["ram_once_gb"] == (round(want, 2) if want is not None else 20.5)
    and seeded["suite"]["ram_gb"] == seeded["suite"]["ram_once_gb"], "the suite: summed peaks kept, at once seeded: %s" % seeded["suite"])
want = gate.seeded_once("bench", None, text.splitlines(True))
check(seeded["bench"]["ram_peaks_gb"] == 3.0 and seeded["bench"]["ram_once_gb"] == (round(want, 2) if want is not None else 3.0),
    "the bench the same: %s" % seeded["bench"])
check("\tmeasure\theavy_job\tkinds\tRAM estimates seeded, by at once: " in text, "the log says so, both figures")
check(not gate.seed_measures(), "and never again")
if os.name == "nt":
    # One process's own peak, between two watches: 300 MB held a moment, then let go.
    code = gate.run("blip", "bench", [sys.executable, "-c", "x = bytearray(300 * 1024 * 1024); x[::4096] = b'1' * len(x[::4096]); "
        "del x; import time; time.sleep(3)"])
    with open(gate._path("heavy_jobs.log")) as log:
        done = [line for line in log if "\tdone\tblip\tbench\t" in line]
    once = float(done[0].split("working set at once ")[1].split(" GB")[0]) if done else 0.0
    check(code == 0 and once >= 0.28, "the working set at once never under one process's own peak: %s" % (done[0].strip() if done else "none"))
    check(gate.kinds()["bench"].get("last_once_gb", 0.0) >= 0.28, "and it is the bench's at-once measure")

print("== a suite goes lean at its turn, not its first look (394 amended (27)) ==")
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.1
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 8.0
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=14.6, commit_gb=1.0),
    "suite_lean3": dict(gate.KINDS["suite_lean3"], ram_gb=8.0, commit_gb=1.0)})
clear_gate()
table = gate.kinds()
low = (18.3, 30.0)  # 14.6 + 8 out of reach, 8 + 8 in
gate._memory = lambda: low
first = {"kind": "suite", "queued": time.time() - 1}
check(gate.due_row(table, first, table["suite"], [], *low)["ram_gb"] == 8.0, "out of reach, it runs as its lean row at its turn")
check(gate.due_row(table, first, table["suite"], [], 40.0, 40.0)["ram_gb"] == 14.6, "with room, full")
check(gate.due_row(table, dict(first, estimate="suite_lean3"), table["suite"], [], 40.0, 40.0)["ram_gb"] == 8.0, "gone lean, lean")
check(not gate.may_pass(gate.lean_row(table, "suite"), [gate.due_row(table, first, table["suite"], [], *low)], [], *low),
    "a suite behind a full one out of reach does not go past it, lean, to start first")
gate._memory = lambda: (40.0, 40.0)
check(gate.take("holder", "suite", os.getpid()) == 0, "a suite held")
gate._memory = lambda: low
turn = threading.Thread(target=lambda: gate.take("turn", "suite", os.getpid()), daemon=True)
turn.start()
wait_for(lambda: queue_of() == ["turn suite"])
time.sleep(1.0)
entry = gate._entries("queue")[0] if gate._entries("queue") else {}
with open(gate._path("heavy_jobs.log")) as log:
    text = log.read()
check(entry.get("estimate", "suite") == "suite" and "\tlean\tturn\tsuite\t" not in text,
    "out of reach while a suite runs: still full, no lean chosen (%s)" % entry)
reasons = gate.queue_reasons(gate._entries("queue"), gate._entries("running"), low[0], low[1], None)
check(reasons and "at most 1 at once" in reasons[0], "status: it waits on the suite running, not on memory: %s" % reasons)
gate._memory = lambda: (40.0, 40.0)
gate.release("holder", "suite")
wait_for(lambda: any(each["tree"] == "turn" for each in gate._entries("running")))
held = [each for each in gate._entries("running") if each["tree"] == "turn"]
check(held and held[0]["estimate"] == "suite" and held[0]["ram_gb"] == 14.6, "room at its turn: it starts full (%s)" % held)
turn.join(5)
gate.release("turn", "suite")
gate._memory = lambda: low
check(gate.take("holder", "suite", os.getpid()) == 0 and gate._entries("running")[0]["estimate"] == "suite_lean3",
    "no room at its turn, nothing ahead: lean at once")
turn2 = threading.Thread(target=lambda: gate.take("turn2", "suite", os.getpid()), daemon=True)
turn2.start()
wait_for(lambda: queue_of() == ["turn2 suite"])
time.sleep(1.0)
entry = gate._entries("queue")[0] if gate._entries("queue") else {}
check(entry.get("estimate", "suite") == "suite", "queued behind it, still full")
waited_from = time.time()
gate.release("holder", "suite")
wait_for(lambda: any(each["tree"] == "turn2" for each in gate._entries("running")))
held = [each for each in gate._entries("running") if each["tree"] == "turn2"]
# Against LEAN_AFTER_SECONDS (300), the wait a suite (lean_first) skips: a fifth of it. It was 5 s, and
# a loaded PC took 6.2 (dungeon's landing, 11-13 19:39) and more (perf's own run, 17:23).
check(held and held[0]["estimate"] == "suite_lean3" and time.time() - waited_from < gate.LEAN_AFTER_SECONDS / 5,
    "no room at its turn: lean at once, not after LEAN_AFTER_SECONDS (%.1f s; %s)" % (time.time() - waited_from, held))
with open(gate._path("heavy_jobs.log")) as log:
    lean_lines = [line for line in log if "\tlean\tturn2\tsuite\t" in line]
check(len(lean_lines) == 1 and "at its turn, full 14.6 + 8 GB" in lean_lines[0], "the lean line, once, with the full figure: %s" % (
    lean_lines[0].strip() if lean_lines else "none"))
turn2.join(5)
gate.release("turn2", "suite")
clear_gate()
print("== a memory wait names the lean run (394 amended (34)) ==")
lean_table = {"suite": dict(gate.KINDS["suite"], ram_gb=18.4), "suite_lean3": dict(gate.KINDS["suite_lean3"], ram_gb=6.4)}
full_row = dict(lean_table["suite"], kind="suite")
_, full_why = gate.decide(full_row, [], True, 12.4, None, 40.0)
check(gate.at_least(lean_table, full_row, full_why).endswith("18.4 + %.0f GB wanted (it runs lean at its turn: 6.4 + %.0f GB)" % (
    gate.MARGIN_GB, gate.MARGIN_GB)), "a full suite out of reach says the lean run's figure: %s" % gate.at_least(lean_table, full_row, full_why))
lean_only = gate.lean_row(lean_table, "suite")
_, lean_why = gate.decide(lean_only, [], True, 12.4, None, 40.0)
check(gate.at_least(lean_table, lean_only, lean_why) == lean_why, "a lean one, unchanged")
check(gate.at_least(lean_table, dict(gate.KINDS["scene"], kind="scene"), "1 + 8 GB wanted") == "1 + 8 GB wanted"
    and gate.at_least(lean_table, full_row, "1 suite running, at most 1 at once") == "1 suite running, at most 1 at once",
    "a kind with no lean run, or a wait on the count, unchanged")
print("== a take of suite swapped for saturn at its grant (394 amended (33)) ==")
saved_swap = (gate._memory, gate.total_ram_gb, gate.MARGIN_GB, gate.COMMIT_MARGIN_GB, gate.PROBE_COMMAND, gate.PROBE_SECONDS)
gate.total_ram_gb = lambda: None
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 8.0
asked = os.path.join(STATE, "asked.txt")


def probe(body):
    """A stand-in for tools/remote_tests.sh kind: notes that it was asked, then [body]."""
    return [sys.executable, "-c", "open(%r, 'a').write('x')\n" % asked + body]


def swap_log():
    with open(gate._path("heavy_jobs.log")) as handle:
        return handle.read()


# Saturn answers; 12.5 GB free: a suite, lean too, is out of reach; saturn's local parts are not.
gate._memory = lambda: (12.5, 40.0)
gate.PROBE_COMMAND = probe("print('suite_remote')")
check(gate.take("swapper", "suite", os.getpid()) == 0, "a take of suite with 12.5 GB free and saturn answering")
held = gate._entries("running")
check(len(held) == 1 and held[0]["kind"] == "suite_remote" and held[0]["asked"] == "suite"
    and held[0]["ram_gb"] == gate.kinds()["suite_remote"]["ram_gb"], "granted as suite_remote, asked suite: %s" % held)
check(gate.holds("swapper", "suite") and gate.holds("swapper", "suite_remote"),
    "it holds suite (a script's holds line unchanged) and suite_remote (land.sh's first check)")
check("\tstart\tswapper\tsuite_remote\tasked suite, saturn answers" in swap_log(), "the start line says it was swapped")
check(held[0].get("gate") == gate.GATE_REVISION and held[0].get("checkout") == gate.CHECKOUT
    and held[0].get("guard") and held[0].get("adopted_by") == os.getpid(),
    "a swapped take carries the gate's revision, its checkout and its guard, as any take (394 amended (37) with (33))")
# tests/land.ps1 runs a suite here inside it: the take is taken back as a suite.
name, estimate = gate._adopt_take("swapper", "suite")
held = gate._entries("running")
check(name is not None and len(held) == 1 and held[0]["kind"] == "suite" and "asked" not in held[0]
    and "\tunswapped\tswapper\tsuite\t" in swap_log(), "a local suite run inside it takes it back as a suite: %s" % held)
check(gate.release("swapper", "suite") == 0 and not gate._entries("running"), "released as a suite")
gate.take("swapper", "suite", os.getpid())
check(gate.release("swapper", "suite") == 0 and not gate._entries("running")
    and "\tdone\tswapper\tsuite_remote\treleased" in swap_log(), "a swapped take released by `release <tree> suite`")
# Fail safe: a probe that hangs past PROBE_SECONDS, or errs, leaves a suite.
gate._memory = lambda: (60.0, 60.0)
gate.PROBE_SECONDS = 1.0
gate.PROBE_COMMAND = probe(sleeper_body(300) + "\nprint('suite_remote')")  # Five minutes: the bound below is 60 s.
began = time.time()
gate.take("hang", "suite", os.getpid())
held = gate._entries("running")
check(len(held) == 1 and held[0]["kind"] == "suite" and "asked" not in held[0] and time.time() - began < 60,
    "a probe that hangs: a suite here after the probe's limit (%.1f s): %s" % (time.time() - began, held))
gate.release("hang", "suite")
gate.PROBE_COMMAND = probe("import sys; print('suite_remote'); sys.exit(1)")
gate.take("err", "suite", os.getpid())
held = gate._entries("running")
check(len(held) == 1 and held[0]["kind"] == "suite", "a probe that errs, whatever it printed: a suite here: %s" % held)
gate.release("err", "suite")
gate.PROBE_COMMAND = [sys.executable + "-missing"]
check(gate.saturn_answers() is False, "a probe that cannot start is no")
# LAND_LOCAL=1 (the cut) never asks; a scene is never swapped.
if os.path.exists(asked):
    os.remove(asked)
gate.PROBE_COMMAND = probe("print('suite_remote')")
os.environ["LAND_LOCAL"] = "1"
gate.take("cut", "suite", os.getpid())
del os.environ["LAND_LOCAL"]
held = gate._entries("running")
check(len(held) == 1 and held[0]["kind"] == "suite" and not os.path.exists(asked), "LAND_LOCAL=1: a suite, saturn never asked: %s" % held)
gate.release("cut", "suite")
gate.take("scener", "scene", os.getpid())
held = gate._entries("running")
check(len(held) == 1 and held[0]["kind"] == "scene" and not os.path.exists(asked), "a scene is never swapped nor asked about")
gate.release("scener", "scene")
(gate._memory, gate.total_ram_gb, gate.MARGIN_GB, gate.COMMIT_MARGIN_GB, gate.PROBE_COMMAND, gate.PROBE_SECONDS) = saved_swap

print("== saturn takes waiting on the land lock (394 amended (36)) ==")
def wait_entry(tree, started, **more):
    return dict({"tree": tree, "kind": "suite_remote", "ram_gb": 1.7, "gpu": False, "started": started, "lock_wait": True}, **more)
remote = dict(gate.KINDS["suite_remote"], kind="suite_remote", ram_gb=1.7)
three = [wait_entry("a", 100.0), wait_entry("b", 200.0), wait_entry("c", 300.0)]
owed = gate.as_owed(three)
check([each["ram_gb"] for each in owed] == [1.7, 0.0, 0.0], "only the oldest waiting take owes its estimate: %s" % [each["ram_gb"] for each in owed])
ok, why = gate.decide(remote, three[:2], True, 40.0, None)
check(ok, "a third saturn take may wait beside two (%s)" % why)
ok, why = gate.decide(remote, three, True, 40.0, None)
check(not ok and "wait on the land lock" in why, "a fourth queues at the gate: %s" % why)
attached = dict(wait_entry("d", 50.0), lock_wait=False)
ok, why = gate.decide(remote, [attached], True, 40.0, None)
check(ok, "a saturn take may wait while another landing's remote parts run (%s)" % why)
suite_row = dict(gate.KINDS["suite"], kind="suite", ram_gb=6.0)
ok, why = gate.decide(suite_row, gate.as_owed(three), True, 40.0, None)
check(ok, "waiting saturn takes count against no running total: a local suite starts (%s)" % why)
check(gate.blockers(remote, three) == three and gate.blockers(remote, three[:2]) == [], "the waiting cap is what blocks a saturn take")
now = 10000.0
order = {"old": {"since": 100.0, "last": now - 5}, "mid": {"since": 200.0, "last": now - 5}, "me": {"since": 300.0, "last": now}}
go, why, _ = gate.lock_order(order, "me", now, True)
check(not go and "old is ahead" in why, "the oldest take goes first: %s" % why)
go, _, _ = gate.lock_order(order, "old", now, True)
check(go, "the oldest itself goes")
order["old"]["last"] = now - 151
go, why, _ = gate.lock_order(order, "me", now, True)
check(not go and "mid is ahead" in why, "a waiter silent past 150 s is skipped, the next one is ahead: %s" % why)
order["mid"]["unfed_since"] = now - 179
go, why, _ = gate.lock_order(order, "me", now, True)
check(not go and "waited 179 s for room" in why, "a head short of room keeps the lock 3 minutes: %s" % why)
order["mid"]["unfed_since"] = now - 181
go, why, passed = gate.lock_order(order, "me", now, True)
check(go and passed == ["mid"], "after 3 minutes a waiter that fits passes it: %s %s" % (go, passed))
go, why, _ = gate.lock_order(order, "me", now, False)
check(not go and "no room" in why, "no try goes unreserved, first or not")

print("== rows judged by their own waiter's rule (394 amended (41)) ==")
# Each queued row as its waiter judges itself: one with "lock_rule" by 36's rule, one
# without (queued by code from before 36) by its kind's max_running, land-lock waiters
# counted. 11-12: environment's suite (old code) waited on the one running suite, and
# pc-character's import (36 code) judged it free to start and waited behind it.
written = []
real_write = gate._write
def noting_write(path, value):
    if os.path.basename(os.path.dirname(path)) == "queue":
        written.append(dict(value))
    return real_write(path, value)
gate._write = noting_write
gate.take("marker", "scene", os.getpid())
gate._write = real_write
gate.release("marker", "scene")
check(written and written[0].get("lock_rule") == gate.LOCK_RULE and written[0].get("gate") == gate.GATE_REVISION >= 38,
    "a waiter's queue entry carries lock_rule and its gate revision, 38 or later (%s)" % (written[:1],))
table41 = gate.kinds()
def entry41(tree, kind, marked, n):
    return dict({"file": "%019d-%s-1.json" % (n, tree), "tree": tree, "kind": kind, "queued": 1000.0 + n},
        **({"lock_rule": gate.LOCK_RULE} if marked else {}))
def judge41(queue, running):
    """What a 38 waiter decides for each row: (ok, holder) from its own look, as wait_turn does."""
    out = []
    for place, entry in enumerate(queue):
        row = dict(table41[entry["kind"]], kind=entry["kind"])
        if entry.get("lock_rule") is None:
            row = gate.judged_row(table41, entry, row, running, 40.0, 40.0)
        ahead = [gate.judged_row(table41, each, row, running, 40.0, 40.0) for each in queue[:place]]
        head, _, _, holder = gate.passes_held(row, ahead, running, 40.0, 40.0, table41, time.time(), gate.backfill_length(row))
        ok, why = gate.decide(row, running, head, 40.0, None, 40.0)
        out.append((ok, holder, why))
    return out
one_suite = [{"tree": "landing", "kind": "suite_remote", "ram_gb": 1.65, "gpu": False, "started": time.time() - 60}]
old_suite = entry41("environment", "suite_remote", False, 1)
check(gate.judged_row(table41, old_suite, {}, one_suite, 40.0, 40.0).get("own_cap") is True
    and not gate.judged_row(table41, entry41("x", "suite_remote", True, 9), {}, one_suite, 40.0, 40.0).get("own_cap"),
    "a row without lock_rule is judged by its own cap (own_cap); one with it is not")
queue41 = [old_suite, entry41("pc-character", "godot_import", True, 2)]
got = judge41(queue41, one_suite)
check(not got[0][0] and "1 suite_remote running, at most 1 at once" in got[0][2],
    "an unmarked suite with one suite running waits on its kind, as its old waiter says (%s)" % (got[0],))
check(got[1][0], "an import behind it starts: it waits only on its own kind (%s)" % (got[1],))
said = gate.queue_reasons(queue41, one_suite, 40.0, 40.0, None)
check("at most 1 at once" in said[0] and said[1].startswith("may start"),
    "status says the same of both: %s" % said)
queue41 = [entry41("perf-convoy", "suite_remote", True, 1), entry41("pc-character", "godot_import", True, 2)]
got = judge41(queue41, one_suite)
check(got[0][0], "a marked suite with no land-lock waiters may take, by 36's rule (%s)" % (got[0],))
check(not got[1][0] and got[1][1] == 0, "and the import behind it holds, as before (%s)" % (got[1],))
said = gate.queue_reasons(queue41, one_suite, 40.0, 40.0, None)
check(said[0].startswith("may start") and said[1].startswith("waits: behind") and "perf-convoy suite_remote" in said[1], "status says the same: %s" % said)
waiting = [dict(one_suite[0], tree="w%d" % n, lock_wait=True) for n in range(3)]
old_scene = gate.judged_row(table41, entry41("art-kit", "scene", False, 3), {}, one_suite + waiting, 40.0, 40.0)
new_scene = dict(table41["scene"], kind="scene")
ok_old, why_old = gate.decide(old_scene, one_suite + waiting, True, 40.0, None, 40.0)
ok_new, why_new = gate.decide(new_scene, one_suite + waiting, True, 40.0, None, 40.0)
# 394 amended (52): of the four suite_remote takes (one running, three waiting) one is uncounted.
check(not ok_old and "3 heavy jobs running" in why_old and ok_new,
    "three land-lock waiters: an unmarked scene counts them, as its old waiter does (%s); a marked one does not (%s)" % (why_old, why_new))
check(gate.blockers(dict(table41["suite_remote"], kind="suite_remote", own_cap=True), one_suite) == one_suite
    and gate.blockers(dict(table41["suite_remote"], kind="suite_remote"), one_suite) == [],
    "blockers: the running suite holds an unmarked suite, not a marked one")

print("== an old-code row holds nobody behind it (394 amended (55)) ==")
# 11-14 22:09: dungeon-knightrec's scene, queued by revision-37 code (no gate, no lock_rule),
# counted three land-lock waiters against MAX_RUNNING and held every scene behind it.
def entry55(tree, kind, n, gate_rev="new"):
    entry = {"file": "%019d-%s-1.json" % (n, tree), "tree": tree, "kind": kind, "queued": 2000.0 + n}
    if gate_rev == "new":
        entry.update(gate=gate.GATE_REVISION, lock_rule=gate.LOCK_RULE, checkout="C:/dev/new")
    elif gate_rev is not None:
        entry.update(gate=gate_rev, lock_rule=gate.LOCK_RULE, checkout="C:/dev/behind")
    return entry
def judge55(queue, running):
    """(ok, holder, why) for each row as a waiter of this code judges itself (wait_turn)."""
    out = []
    for place, entry in enumerate(queue):
        row = gate.judged_row(table41, entry, dict(table41[entry["kind"]], kind=entry["kind"]), running, 40.0, 40.0)
        ahead = [gate.judged_row(table41, each, row, running, 40.0, 40.0) for each in queue[:place]]
        head, _, _, holder = gate.passes_held(row, ahead, running, 40.0, 40.0, table41, time.time(), gate.backfill_length(row))
        if not head and entry["kind"] in gate.PAST_QUEUE_KINDS:
            jumped, jump_holder, _ = gate.jumps(row, ahead, running, 40.0, 40.0)
            head, holder = (True, None) if jumped else (head, jump_holder if jump_holder is not None else holder)
        ok, why = gate.decide(row, running, head, 40.0, None, 40.0)
        out.append((ok, holder, why))
    return out
landing = one_suite + [dict(one_suite[0], tree="w%d" % n, lock_wait=True) for n in range(3)]
old_head = entry55("dungeon-knightrec", "scene", 1, None)
got = judge55([old_head, entry55("economy", "scene", 2)], landing)
check(not got[0][0] and "3 heavy jobs running" in got[0][2],
    "the old scene at the head waits by its own count, the land-lock waiters counted (%s)" % (got[0],))
check(got[1][0], "the scene behind it starts past it (%s)" % (got[1],))
rev37 = {k: v for k, v in entry55("dungeon-knightrec", "scene", 1, 37).items() if k != "lock_rule"}
one_scene = [dict(table41["scene"], kind="scene", tree="s0", using_gb=0.0, started=time.time())]
got = judge55([rev37, entry55("economy", "scene", 2)], one_scene + landing)
check(not got[0][0] and got[1][0], "the stall's own row (revision 37, no lock_rule) is passed the same (%s)" % (got,))
got = judge55([rev37, entry55("economy", "scene", 2)], one_suite)
check(got[0][0] and not got[1][0] and got[1][1] == 0,
    "one its own count lets start now holds the row behind it: never two started on one slot (%s)" % (got,))
two_scenes = [dict(table41["scene"], kind="scene", tree="s%d" % n, using_gb=0.0, started=time.time()) for n in range(2)]
got = judge55([entry55("art-kit", "scene", 1), entry55("economy", "scene", 2)], two_scenes)
check(not got[0][0] and not got[1][0] and got[1][1] == 0,
    "a current head is still honoured: the scene behind it waits behind it (%s)" % (got[1],))
got = judge55([entry55("old", "bench", 1, None), entry55("new", "bench", 2)], one_suite)
check(not got[1][0] and "never beside a bench" in got[1][2],
    "a bench behind an old bench passes it but never starts beside a suite: the exclusions are this code's (%s)" % (got[1],))
got = judge55([entry55("old", "bench", 1, None), entry55("new", "bench", 2)],
    [dict(table41["bench"], kind="bench", tree="b", using_gb=0.0, started=time.time())])
check(not got[1][0], "nor beside a running bench (%s)" % (got[1],))
said = gate.queue_reasons([old_head, entry55("economy", "scene", 2)], landing, 40.0, 40.0, None)
check("old code at the head (no revision (before 37)): rebase its checkout unknown" in said[0] and said[1].startswith("may start"),
    "status names the old row at the head and the one behind may start: %s" % said)
before_log = open(gate._path("heavy_jobs.log")).read() if os.path.exists(gate._path("heavy_jobs.log")) else ""
gate.passed_old_code("economy", "scene", [old_head], [gate.judged_row(table41, old_head, {}, landing, 40.0, 40.0)], landing, 40.0, 40.0)
after_log = open(gate._path("heavy_jobs.log")).read()[len(before_log):]
check("\tpassed\teconomy\tscene\tpast dungeon-knightrec scene (old code: no revision (before 37); rebase its checkout unknown" in after_log,
    "the start logs one passed line naming the old row: %s" % after_log.strip())
queue_file = gate._path("queue", old_head["file"])
os.makedirs(os.path.dirname(queue_file), exist_ok=True)
gate._write(queue_file, {k: v for k, v in old_head.items() if k != "file"})
gate.passed_old_code("economy", "scene", [old_head], [gate.judged_row(table41, old_head, {}, landing, 40.0, 40.0)], landing, 40.0, 40.0)
check(gate._read(queue_file) == {k: v for k, v in old_head.items() if k != "file"},
    "the old row's file is left as it was: never edited by another waiter")
os.remove(queue_file)

print("== a landing's take clears or refuses untracked files main tracks (394 amended (35)) ==")
import subprocess  # noqa: E402
repo = tempfile.mkdtemp(prefix="heavy_job_stray_")
def git(*args):
    return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t", "-c", "core.autocrlf=false"] + list(args),
        cwd=repo, capture_output=True, text=True)
def put(path, text="x"):
    full = os.path.join(repo, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w") as handle:
        handle.write(text)
git("init", "-q")
for path in ("a.gd", "keep.txt"):
    put(path)
git("add", "-A")
git("commit", "-q", "-m", "base")
base = git("rev-parse", "HEAD").stdout.strip()
for path in ("tours/fish.gd", "tours/fish.gd.uid", "art/a.png.import", "levels/wilds.json"):
    put(path)
git("add", "-A")
git("commit", "-q", "-m", "main")
git("update-ref", "refs/remotes/origin/main", "HEAD")
git("checkout", "-q", "--detach", base)
check(gate.stray_tracked(repo) == ([], []), "nothing untracked: nothing done")
put("tours/fish.gd.uid")
put("art/a.png.import")
put("notes.txt")
removed, refused = gate.stray_tracked(repo)
check(removed == ["art/a.png.import", "tours/fish.gd.uid"] and refused == [],
    "generated files main tracks removed, an untracked file main doesn't track left alone: %s %s" % (removed, refused))
check(not os.path.exists(os.path.join(repo, "tours", "fish.gd.uid")) and os.path.exists(os.path.join(repo, "notes.txt")),
    "the .uid is gone, notes.txt kept")
check(git("rebase", "-q", "origin/main").returncode == 0, "the rebase onto main then goes through")
git("checkout", "-q", "--detach", base)
put("tours/fish.gd.uid")
put("levels/wilds.json")
gate.STRAY_CHECK = True
here = os.getcwd()
os.chdir(repo)
err = io.StringIO()
with contextlib.redirect_stderr(err):
    code = gate.take("stray", "suite", os.getpid())
os.chdir(here)
check(code == 2 and "levels/wilds.json" in err.getvalue() and "tours/fish.gd.uid" in err.getvalue(),
    "a take of suite with a real file main tracks: refused at once, exit 2, names it (%d): %s" % (code, err.getvalue().strip()[-200:]))
check(not any(os.path.isdir(gate._path(f)) and gate._entries(f) for f in ("queued", "running")), "nothing queued or taken")
check(os.path.exists(os.path.join(repo, "levels", "wilds.json")), "the real file is left alone")
os.chdir(repo)
check(gate.stray_refused("stray", "bench") is False, "a bench's take never looks (not a landing kind)")
os.chdir(here)
gate.STRAY_CHECK = False
check(gate.stray_tracked(STATE) == ([], []), "not a checkout: nothing done")
shutil.rmtree(repo, ignore_errors=True)

print("\n== the machine's memory record, and old judged against main's revision (394 amended (43)) ==")
# Old against main's revision, not this code's: a waiter on a branch not yet landed is ahead of main.
branch = {"gate": gate.GATE_REVISION + 1}
check(not gate.older_code(branch) and not gate.older_code({"gate": gate.GATE_REVISION})
    and gate.older_code({"gate": gate.GATE_REVISION - 1}),
    "main at this code's revision: a branch's newer row is not old, main's own not, a lower one is")
os.environ["HEAVY_JOB_MAIN_REVISION"] = str(gate.GATE_REVISION + 2)
check(gate.older_code(branch) and gate.older_code({"gate": gate.GATE_REVISION}),
    "main moved on: this code's rows and the branch's are old")
os.environ["HEAVY_JOB_MAIN_REVISION"] = str(gate.GATE_REVISION)
# The groups: Claude Code's, Godot's, the rest the commit charge less the two.
sizes = {1: (0.1, 1.0, 0, 0), 2: (0.1, 2.0, 0, 0), 3: (0.1, 0.5, 0, 0), 4: (0.1, 9.0, 0, 0)}
machine = gate.machine_memory(names={1: "claude.exe", 2: "Claude.exe", 3: "Godot_v4.7.2-stable_win64_console.exe", 4: "Code.exe",
    5: "claude.exe"}, read=sizes.get, status=(10.0, 12.0, 40.0, 80.0))
check(machine["claude_n"] == 2 and abs(machine["claude_gb"] - 3.0) < 1e-9 and machine["godot_n"] == 1
    and abs(machine["godot_gb"] - 0.5) < 1e-9 and abs(machine["rest_gb"] - 36.5) < 1e-9
    and (machine["free_ram_gb"], machine["free_commit_gb"], machine["committed_gb"], machine["limit_gb"]) == (10.0, 12.0, 40.0, 80.0),
    "machine_memory: Claude Code 2 (one unreadable left out), Godot 1, the rest the charge less them (%s)" % machine)
# One line a minute, under its own lock.
log_path = gate._path(gate.MEMORY_LOG)
for leftover in (log_path, gate._path("memory.lock")):
    if os.path.exists(leftover):
        os.remove(leftover)
check(gate.sample_memory(read=lambda: machine) and not gate.sample_memory(read=lambda: machine),
    "sample_memory writes a line, and none again within the minute")
rows = gate.read_memory_log(datetime.date.today().isoformat())
check(len(rows) == 1 and rows[0]["claude_n"] == 2 and rows[0]["claude_gb"] == 3.0 and rows[0]["free_commit_gb"] == 12.0
    and rows[0]["rest_gb"] == 36.5 and not gate.read_memory_log("1999-01-01"),
    "read_memory_log reads it back, by day (%s)" % rows)
os.utime(log_path, (time.time() - 120, time.time() - 120))
open(gate._path("memory.lock"), "w").close()
check(not gate.sample_memory(read=lambda: machine) and os.path.exists(gate._path("memory.lock")),
    "another sampler's lock: none written, its lock left")
os.utime(gate._path("memory.lock"), (time.time() - 120, time.time() - 120))
check(not gate.sample_memory(read=lambda: machine) and not os.path.exists(gate._path("memory.lock"))
    and gate.sample_memory(read=lambda: machine) and len(gate.read_memory_log()) == 2,
    "a dead sampler's lock (over a minute old) is cleared, and the next look writes")
# Two days kept, once the file is over its size.
old_line = gate.memory_line(time.time() - 3 * 86400, machine)
with open(log_path, "a") as handle:
    handle.write(old_line * (gate.MEMORY_PRUNE_BYTES // len(old_line) + 1))
os.utime(log_path, (time.time() - 120, time.time() - 120))
check(gate.sample_memory(read=lambda: machine) and len(gate.read_memory_log()) == 3
    and os.path.getsize(log_path) < gate.MEMORY_PRUNE_BYTES,
    "over its size, lines older than two days are let go; the last two days' kept (%d lines)" % len(gate.read_memory_log()))
# The day's low points in the summary.
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.summary(datetime.date.today().isoformat())
check(re.search(r": memory \(394 amended \(43\), 3 minutes\): least RAM free 10\.0 GB at \d\d:\d\d, least commit free 12\.0 GB"
    r" at \d\d:\d\d; Claude Code at most 3\.0 GB private in 2 processes", said.getvalue()) is not None,
    "the summary gives the day's least free RAM and commit and Claude Code's most (%s)" % [
        line for line in said.getvalue().splitlines() if "memory" in line][:1])
# A start line says what its decision read.
check(gate.machine_note(20.04, None, [{"ram_gb": 3.0, "using_gb": 1.0, "commit_gb": 4.0, "using_commit_gb": 1.0}])
    == "free RAM 20.0 GB, commit unknown; owed RAM 2.0 GB, commit 3.0 GB", "machine_note: free, and owed by running jobs")
gate.log("start", "probe", "scene", "x")  # A take's own start below writes the real one.
clear_gate()
before = len(open(gate._path("heavy_jobs.log")).read().splitlines())
gate._memory = lambda: (30.0, 40.0)
took = gate.take("memlog", "godot_import", os.getpid())
started = [line for line in open(gate._path("heavy_jobs.log")).read().splitlines()[before:] if "\tstart\tmemlog\t" in line]
check(took == 0 and len(started) == 1 and "free RAM 30.0 GB, commit 40.0 GB; owed RAM" in started[0],
    "a start line carries the free memory its decision read and what was owed (%s)" % started[:1])
clear_gate()

print("\n== a queued take whose asker died is dropped (394 amended (44)) ==")
# 11-12: environment's landing script was stopped at about 23:30; its waiter held
# its place 11,451 s, reached the head at 01:51 and handed the turn to nobody.


def sleeper():
    return subprocess.Popen([sys.executable, "-c", "import time; time.sleep(120)"])


asker = sleeper()
gone = subprocess.Popen([sys.executable, "-c", "pass"])
gone.wait()
check(gate.asker_of(None, None) is None and gate.asker_of(None, os.getpid()) is None
    and gate.asker_of(asker.pid, asker.pid) is None and gate.asker_of(None, gone.pid) is None
    and gate.asker_of(None, asker.pid) == asker.pid and gate.asker_of(os.getpid(), str(asker.pid)) == asker.pid,
    "asker_of: the caller when it lives and is neither the take's pid nor the waiter; none for a dead one")
# Queued behind another: dropped once its asker dies, with a line saying so.
gate._write(gate._path("queue", "%019d-ahead-%d.json" % (time.time_ns(), os.getpid())), {"tree": "ahead", "kind": "suite",
    "pid": None, "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time()})
gate._write(gate._path("queue", "%019d-asked-%d.json" % (time.time_ns(), os.getpid())), {"tree": "asked", "kind": "suite",
    "pid": None, "waiter": os.getpid(), "waiter_since": gate.started_at(os.getpid()), "queued": time.time(),
    "asker": asker.pid, "asker_since": gate.started_at(asker.pid)})
check(trees("queue") == ["ahead", "asked"], "a row whose asker lives is kept (%s)" % trees("queue"))
before = len(open(gate._path("heavy_jobs.log")).read().splitlines())
asker.kill()
asker.wait()
check(trees("queue") == ["ahead"], "its asker gone, the row is dropped; the one ahead stays (%s)" % trees("queue"))
dropped = [line for line in open(gate._path("heavy_jobs.log")).read().splitlines()[before:] if "\tstale\t" in line]
check(len(dropped) == 1 and "asked" in dropped[0] and "its asker, pid %d, is gone" % asker.pid in dropped[0],
    "the log says whose and why (%s)" % dropped)
clear_gate()
# A real take at the head, waiting on memory: its asker dies, it leaves (3) and never starts, even once there is room.
gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=50.0, commit_gb=1.0)})
gate._memory = lambda: (30.0, 40.0)
asker = sleeper()
ended = []


def asked_take():
    try:
        ended.append(gate.take("headed", "scene", None, caller=asker.pid))
    except SystemExit as stop:
        ended.append(stop.code)


said = io.StringIO()
with contextlib.redirect_stderr(said):
    waiting = threading.Thread(target=asked_take, daemon=True)
    waiting.start()
    until(lambda: trees("queue") == ["headed"])
    rows = gate._entries("queue")
    row = rows[0] if rows else {}
    time.sleep(0.5)
    check(trees("queue") == ["headed"] and row.get("asker") == asker.pid and row.get("asker_since") is not None
        and not ended, "a take at the head, no room: it waits, its row naming its asker (%s)" % row)
    asker.kill()
    asker.wait()
    gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=2.0, commit_gb=1.0)})
    waiting.join(10)
check(ended == [3] and not trees("queue") and "headed" not in trees("running"),
    "its asker gone: it leaves with 3, nothing started though there is room now (%s)" % ended)
check("the script that asked for it, pid %d, is gone" % asker.pid in said.getvalue(),
    "and says why (%s)" % said.getvalue().strip()[-200:])
clear_gate()
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = real_memory, real_total_ram, real_poll
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved_kinds is not None:
    gate._write(gate._path("kinds.json"), saved_kinds)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== a bench behind a convoy holds no scene it could not use (394 amended (40)) ==")
# 2026-11-12: builder's bench 13th, about 12 remote landings ahead of it, and a
# 7-minute scene told "going past it needs 407 s, the suite_remote is due in
# 352 s": the bench's start was some 90 minutes off, and a dozen scenes waited.
now = 50000.0
convoy_runs = {"suite_remote": dict(gate.KINDS["suite_remote"], runs_s=[480.0]), "scene": dict(gate.KINDS["scene"], runs_s=[300.0]),
    "exclusive": dict(gate.KINDS["exclusive"], runs_s=[600.0]), "soak": dict(gate.KINDS["soak"], runs_s=[3000.0])}
remote_on = dict(running(1, 1), kind="suite_remote", started=now - 128)
# Three more landings' takes wait on the land lock (394 amended (36)), so the rows queued wait on their kind.
lock_waits = [dict(running(0, 0), kind="suite_remote", started=now - 60, lock_wait=True) for _ in range(3)]
landing = lambda n: dict(gate.KINDS["suite_remote"], kind="suite_remote", tree="t%d" % n)
convoy = [landing(n) for n in range(12)]
bench_13th = dict(gate.KINDS["exclusive"], kind="exclusive", tree="builder")
seven = dict(gate.KINDS["scene"], kind="scene", tree="playtest")
ok, past, why, holder = gate.passes_held(seven, convoy + [bench_13th], [remote_on] + lock_waits, 60.0, None, convoy_runs, now, 420.0)
check(ok and [each["kind"] for each in past] == ["exclusive"], "a 7-minute scene goes past the bench 13th (%s)" % why)
check(past and past[0]["due"] == now - 128 + 480.0 + 15 * 480.0,
    "the bench's start counted after the running landing and the fifteen after it: %s" % (past and past[0]["due"] - now))
ok, _, why, holder = gate.passes_held(seven, [bench_13th], [remote_on], 60.0, None, convoy_runs, now, 420.0)
check(not ok and holder == 0 and "due in 352 s" in why, "a bench at the true head still holds it, as before (%s)" % why)
ok, _, _, _ = gate.passes_held(seven, [bench_13th], [remote_on], 60.0, None, convoy_runs, now, 300.0)
check(ok, "and lets past one that ends before the landing does")
ok, _, why, _ = gate.passes_held(dict(seven, expect_s=8000.0), convoy + [bench_13th], [remote_on] + lock_waits, 60.0, None, convoy_runs, now, 8000.0)
check(not ok and "the exclusive may start in 7552 s (the suite_remote running, then 15 suite_remote ahead of it)" in why,
    "a scene longer than the convoy (8000 s) still waits, told why: %s" % why)
# Past its median, the running landing's end is unknown: still at least now, and the fifteen after it.
late = dict(remote_on, started=now - 900)
ok, past, why, _ = gate.passes_held(seven, convoy + [bench_13th], [late] + lock_waits, 60.0, None, convoy_runs, now, 420.0)
check(ok and past[0]["due"] == now + 15 * 480.0, "a landing past its median counts from now (%s)" % why)
ok, _, why, _ = gate.passes_held(seven, [bench_13th], [late], 60.0, None, convoy_runs, now, 420.0)
check(not ok and "past its usual length" in why, "with nothing queued ahead, nobody goes past it, as before (%s)" % why)
# A lower bound: a kind allowed two adds its longest, kinds beside each other count the longest,
# a row with no runs, one out of reach and one the head may go past count nothing.
scenes = [dict(gate.KINDS["scene"], kind="scene", tree="s%d" % n, runs_s=[300.0]) for n in range(3)]
at, _, counted = gate.head_due(bench_13th, scenes, None, [], convoy_runs, now)
check(at == now + 300.0 and counted == {"scene": 3}, "three scenes ahead: the longest, 300 s (%s, %s)" % (at and at - now, counted))
soak_ahead = dict(gate.KINDS["soak"], kind="soak", tree="economy")
at, _, counted = gate.head_due(bench_13th, convoy[:2] + [soak_ahead], None, [remote_on], convoy_runs, now)
check(at == now + 3000.0, "two landings and a soak, which run beside each other: the longer (%s)" % (at and at - now))
at, _, counted = gate.head_due(bench_13th, convoy[:2], None, [remote_on], {"exclusive": convoy_runs["exclusive"]}, now)
check(at is None and counted == {}, "rows with no runs recorded count nothing (%s)" % ((at, counted),))
huge = dict(landing(99), ram_gb=1e12)
at, _, counted = gate.head_due(bench_13th, [huge], None, [], convoy_runs, now, 60.0, None)
check(at is None and counted == {}, "a row out of reach counts nothing")
at, _, counted = gate.head_due(bench_13th, [landing(0)], [(now + 5000.0, "", {"suite_remote": 9})], [], convoy_runs, now)
check(at is None and counted == {}, "a row the head may go past (its own start 5000 s off, the bench 750 s) counts nothing")
print("== the bench's status line (394 amended (40)) ==")
line = gate.bench_wait(bench_13th, convoy, [remote_on] + lock_waits, convoy_runs, now, 60.0, None)
check(line == "; after 15 landings ahead, about 126 min", "a bench behind the convoy: %r" % line)
check(gate.bench_wait(bench_13th, [], [remote_on], convoy_runs, now, 60.0, None) == "", "none ahead: nothing said")

print("== a bench or soak queued over an hour is named (394 amended (56)) ==")
# 11-14: builder's bench waited five hours at the head, passed by 868 landings, holding the bench lock.
def entry56(tree, kind, age):
    return {"file": "%019d-%s-1.json" % (int(age), tree), "tree": tree, "kind": kind, "queued": now - age,
        "gate": gate.GATE_REVISION, "lock_rule": gate.LOCK_RULE, "checkout": "C:/dev/x"}
advice = "landings keep passing it: ask the coordinator for saturn or a laptop (394 amended (56))"
on56 = [dict(gate.KINDS["suite_remote"], kind="suite_remote", tree="lander", using_gb=0.0, started=now - 60)]
said56 = gate.queue_reasons([entry56("builder", "bench", 3660)], on56, 60.0, 60.0, None, now=now)
check(said56[0].startswith("waits: ") and said56[0].endswith("; queued 1.0 h, " + advice),
    "a bench queued 61 min behind a landing: its line ends with the advice (%s)" % said56)
said56 = gate.queue_reasons([entry56("builder", "bench", 3540)], on56, 60.0, 60.0, None, now=now)
check(advice not in said56[0], "59 min: not yet (%s)" % said56)
bench_on = [dict(gate.KINDS["bench"], kind="bench", tree="terrain", using_gb=0.0, started=now - 60)]
said56 = gate.queue_reasons([entry56("economy", "soak", 7200)], bench_on, 60.0, 60.0, None, now=now)
check("; queued 2.0 h, " + advice in said56[0], "a soak queued 2 h behind a bench: named the same (%s)" % said56)
said56 = gate.queue_reasons([entry56("art", "scene", 7200)], [dict(gate.KINDS["scene"], kind="scene", tree="s%d" % n,
    using_gb=0.0, started=now - 60) for n in range(2)], 60.0, 60.0, None, now=now)
check(advice not in said56[0], "a scene queued 2 h: never (it is no timing) (%s)" % said56)
mem56, total56, poll56, wait56 = gate._memory, gate.total_ram_gb, gate.POLL_SECONDS, gate.TIMING_WAIT_SECONDS
saved56 = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"bench": dict(gate.KINDS["bench"], ram_gb=1.0, commit_gb=1.0)})
gate.total_ram_gb = lambda: None
gate._memory = lambda: (40.0, 40.0)
gate.POLL_SECONDS = 0.05
gate.TIMING_WAIT_SECONDS = 0.3
clear_gate()
owed_job("lander56", "suite", 0.5)
log56 = gate._path("heavy_jobs.log")
before56 = open(log56).read() if os.path.exists(log56) else ""
taker56 = threading.Thread(target=lambda: gate.take("builder56", "bench", os.getpid()), daemon=True)
taker56.start()
seen56 = until(lambda: "\ttiming_wait\tbuilder56\tbench\t" in open(log56).read()[len(before56):], 10.0)
time.sleep(0.5)
lines56 = [each for each in open(log56).read()[len(before56):].splitlines() if "\ttiming_wait\t" in each]
check(seen56 and len(lines56) == 1 and lines56[0].endswith(advice),
    "its waiter logs it once, past the hour, with the advice (%s)" % lines56)
gate._retried(os.remove, gate._path("running", "lander56-suite-%d.json" % os.getpid()))  # The suite done.
check(until(lambda: "builder56" in trees("running"), 10.0), "the suite done: the bench starts as before (%s)" % trees("running"))
taker56.join(5)
gate.release("builder56", "bench")
out56 = io.StringIO()
with contextlib.redirect_stdout(out56):
    gate.summary(datetime.date.today().isoformat())
check(" builder56 bench timing_wait: queued " in out56.getvalue() and advice in out56.getvalue(),
    "the day's summary lists it (%s)" % [each for each in out56.getvalue().splitlines() if "timing_wait" in each])
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS, gate.TIMING_WAIT_SECONDS = mem56, total56, poll56, wait56
if saved56 is not None:
    gate._write(gate._path("kinds.json"), saved56)
elif os.path.exists(gate._path("kinds.json")):
    os.remove(gate._path("kinds.json"))
clear_gate()

print("== a load_check starts past the queue (394 amended (48)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
load48 = dict(gate.KINDS["load_check"], kind="load_check")
scene48 = dict(gate.KINDS["scene"], kind="scene", ram_gb=1.5, commit_gb=1.0)
busy48 = [dict(running(1, 1), kind="suite"), dict(running(1, 1), kind="scene"), dict(running(1, 1), kind="scene")]
export48 = dict(gate.KINDS["godot_export"], kind="godot_export")
owing48 = [dict(running(0.6, 0.0), kind="godot_export")]  # Owed 0.6 GB, to give back.
check(gate.PAST_QUEUE_KINDS[:2] == ("load_check", "godot_import"), "load_check and godot_import start past the queue (49; their saturn kinds after them, 978 amended (3))")
check(not gate.passes_held(load48, [export48, export48], busy48, 40.0, 40.0)[0]
    and gate.jumps(load48, [export48, export48], busy48, 40.0, 40.0)[0],
    "two exports ahead held by the count (three running) held it before; now it goes past them")
ok48, holder48, why48 = gate.jumps(load48, [scene48], owing48, 9.6, 40.0)
check(not ok48 and holder48 == 0 and "memory" in why48 and gate.decide(load48, owing48, True, 9.6, None, 40.0)[0],
    "a scene ahead waiting on memory the queue gives back (9.0 GB room, 1.5 + 8 wanted) holds it, though 0.5 + 8 fit: %s" % why48)
ok48, holder48, why48 = gate.jumps(load48, [scene48], [], 9.7, 40.0)
check(not ok48 and holder48 == 0 and "not beside" in why48,
    "a scene ahead that fits now (9.7 GB) but not with 0.5 GB taken beside it: held, the head never waits on its room (%s)" % why48)
check(gate.jumps(load48, [scene48], [], 10.1, 40.0)[0], "room for both (10.1 GB): it goes past")
bench48 = dict(gate.KINDS["bench"], kind="bench", ram_gb=2.0, commit_gb=1.0)
ok48, holder48, _ = gate.jumps(load48, [bench48], [], 40.0, 40.0)
check(not ok48 and holder48 == 0, "a bench ahead that could start now: held (the bench never waits on it)")
check(gate.jumps(load48, [bench48], [dict(running(1, 1), kind="suite")], 40.0, 40.0)[0],
    "a bench ahead held by a running suite holds nobody: it goes past")
check(gate.jumps(load48, [scene48], [], 40.0, 40.0)[0] and not gate.jumps(load48, [load48], [], 40.0, 40.0)[0],
    "never past one of its own kind: first come among them")
check(not gate.jumps(dict(gate.KINDS["scene"], kind="scene"), [export48], busy48, 40.0, 40.0)[0],
    "a scene does not: first come, as before")
check(gate.GATE_REVISION >= 49, "gate revision 49 or later (61: a landing given back to a freeze keeps its queue place)")

mem48, total48, poll48 = gate._memory, gate.total_ram_gb, gate.POLL_SECONDS
saved48 = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"scene": dict(gate.KINDS["scene"], ram_gb=1.5, commit_gb=1.0),
    "load_check": dict(gate.KINDS["load_check"], ram_gb=0.5, commit_gb=0.5),
    "bench": dict(gate.KINDS["bench"], ram_gb=2.0, commit_gb=1.0)})
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.05
gate._memory = lambda: (40.0, 40.0)
clear_gate()
for name48 in ("a48", "b48", "c48"):
    owed_job(name48, "suite_remote" if name48 == "a48" else "scene", 0.5)
queued("art", "godot_export")
queued("ui", "godot_export")
written48 = []
def note48(path, value):
    if os.path.basename(os.path.dirname(path)) == "queue":
        written48.append(value.get("kind"))
    return real_write(path, value)
gate._write = note48
taker48 = threading.Thread(target=lambda: gate.take("perf", "load_check", os.getpid()), daemon=True)
taker48.start()
check(until(lambda: "perf" in trees("running"), 10.0) and queue_of() == ["art godot_export", "ui godot_export"],
    "a take with three running and two exports queued ahead on the count: starts at once (%s, %s)" % (trees("running"), queue_of()))
taker48.join(5)
gate._write = real_write
check("load_check" not in written48,
    "its row never written to the queue: a waiter from 37 to 41 behind it never meets a queued load_check (%s)" % written48)
with open(gate._path("heavy_jobs.log")) as log48:
    check("\tjumped\tperf\tload_check\tpast 2 queued (394 amended (48))" in log48.read(), "the log says it went past two")
gate.release("perf", "load_check")
out48 = io.StringIO()
with contextlib.redirect_stdout(out48):
    gate.summary(datetime.date.today().isoformat())
check("started past the queue (394 amended (48)): 1 load_check" in out48.getvalue(),
    "the day's summary counts it apart from the waits")
# Short of memory for itself: it waits, queued last, and starts once there is room.
gate._memory = lambda: (9.0, 40.0)  # 1.5 owed: 7.5 room, under 0.5 + 8.
taker48 = threading.Thread(target=lambda: gate.take("perf", "load_check", os.getpid()), daemon=True)
taker48.start()
check(until(lambda: queue_of() == ["art godot_export", "ui godot_export", "perf load_check"], 10.0) and "perf" not in trees("running"),
    "memory short (0.5 + 8 GB wanted): it waits, queued last (%s)" % queue_of())
gate._memory = lambda: (40.0, 40.0)
check(until(lambda: "perf" in trees("running"), 10.0) and queue_of() == ["art godot_export", "ui godot_export"],
    "room again: it starts, still past the two (%s)" % queue_of())
taker48.join(5)
gate.release("perf", "load_check")
# A scene ahead waiting on memory holds it, though it would fit itself.
clear_gate()
owed_job("owing48", "godot_export", 0.6)
queued("art", "scene")
gate._memory = lambda: (9.6, 40.0)  # 0.6 owed: 9.0 room, the scene's 9.5 short (in reach), its own 8.5 not.
taker48 = threading.Thread(target=lambda: gate.take("perf", "load_check", os.getpid()), daemon=True)
taker48.start()
check(until(lambda: queue_of() == ["art scene", "perf load_check"], 10.0) and "perf" not in trees("running"),
    "a scene ahead waiting on memory: it waits behind it, first come (%s)" % queue_of())
gate._memory = lambda: (40.0, 40.0)
check(until(lambda: "perf" in trees("running"), 10.0), "room for both: it goes past (%s)" % trees("running"))
taker48.join(5)
gate.release("perf", "load_check")
# A bench running: it waits beside it, never starts.
clear_gate()
owed_job("bench48", "bench", 2.0)
taker48 = threading.Thread(target=lambda: gate.take("perf", "load_check", os.getpid()), daemon=True)
taker48.start()
time.sleep(0.5)
check(queue_of() == ["perf load_check"] and trees("running") == ["bench48"],
    "a bench running: it waits, queued (%s, %s)" % (queue_of(), trees("running")))
for each in gate._entries("running"):
    gate._retried(os.remove, gate._path("running", each["file"]))
check(until(lambda: "perf" in trees("running"), 10.0), "the bench done: it starts")
taker48.join(5)
gate.release("perf", "load_check")
clear_gate()
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = mem48, total48, poll48
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved48 is not None:
    gate._write(gate._path("kinds.json"), saved48)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== an import starts past the queue too (394 amended (49)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
import49 = dict(gate.KINDS["godot_import"], kind="godot_import", ram_gb=1.41, commit_gb=1.4)
export49 = dict(gate.KINDS["godot_export"], kind="godot_export", ram_gb=1.5, commit_gb=1.5)
count49 = [dict(running(1, 1), kind="suite_remote"), dict(running(1, 1), kind="scene"), dict(running(1, 1), kind="scene")]
check(gate.jumps(import49, [export49, export49], count49, 40.0, 40.0)[0],
    "two exports ahead held by the count, a suite_remote among the three running: it goes past them")
check(not gate.jumps(import49, [export49], [], 10.0, 40.0)[0] and gate.decide(import49, [], True, 10.0, None, 40.0)[0],
    "the room it would take: 10 GB free, an export ahead able to start (1.5 + 8) but not beside 1.41 GB: held")
ok49, holder49, why49 = gate.jumps(import49, [export49], [dict(running(1, 1), kind="suite"), dict(running(1, 1), kind="scene"),
    dict(running(1, 1), kind="scene")], 40.0, 40.0)
check(not ok49 and "never beside" in why49, "a local suite running: never past the queue beside it (%s)" % why49)
suite49 = dict(gate.KINDS["suite"], kind="suite", ram_gb=4.0, commit_gb=4.0)
ok49, holder49, why49 = gate.jumps(import49, [suite49], [], 40.0, 40.0)
check(not ok49 and holder49 == 0, "a local suite ahead that could start now: held (%s)" % why49)
check(gate.jumps(import49, [dict(gate.KINDS["suite_remote"], kind="suite_remote")], [dict(running(1, 1), kind="suite_remote")],
    40.0, 40.0)[0], "a suite_remote ahead held by its own kind: it goes past")
ok49, holder49, why49 = gate.jumps(import49, [export49, dict(import49, gate=44)], count49, 40.0, 40.0)
check(not ok49 and holder49 == 1 and "first come" in why49, "an import ahead: first come among imports (%s)" % why49)
# Rows queued by code from before their kind started past the queue wait for their turn (dungeon's
# load_check, 11-14 04:05, behind buildings' queued by revision 42): away from the head they hold
# none of their kind that may go past; at the head, as any row.
load49 = dict(gate.KINDS["load_check"], kind="load_check")
check(gate.first_come_only(dict(load49, gate=42)) and not gate.first_come_only(dict(load49, gate=43))
    and gate.first_come_only(dict(import49, gate=43)) and not gate.first_come_only(dict(import49, gate=44))
    and gate.first_come_only(load49) and not gate.first_come_only(dict(export49, gate=1)),
    "first come only: a load_check queued before 43, an import before 44, a row with no revision; never another kind")
check(gate.jumps(load49, [export49, dict(load49, gate=42)], count49, 40.0, 40.0)[0],
    "a load_check queued by revision 42 behind the head: passed")
check(gate.jumps(import49, [export49, dict(import49, gate=43)], count49, 40.0, 40.0)[0],
    "an import queued by revision 43 behind the head: passed")
ok49, holder49, _ = gate.jumps(load49, [dict(load49, gate=42)], count49, 40.0, 40.0)
check(not ok49 and holder49 == 0, "the same at the head: held, it starts at its turn")
ok49, holder49, _ = gate.jumps(load49, [export49, dict(load49, gate=43)], count49, 40.0, 40.0)
check(not ok49 and holder49 == 1, "a load_check queued by 43 behind the head: first come among them")
check(gate.judged_row(gate.kinds(), {"tree": "t", "kind": "load_check", "queued": 0, "gate": 42}, load49, [], 40.0, 40.0)["gate"] == 42,
    "a judged row carries its revision")
check(not gate.jumps(import49, [dict(gate.KINDS["bench"], kind="bench", ram_gb=2.0, commit_gb=1.0)], [], 40.0, 40.0)[0],
    "a bench ahead that could start: held")
check(not gate.jumps(import49, [export49], [dict(running(1, 1), kind="bench")], 40.0, 40.0)[0],
    "a bench running: never past the queue beside it")
check(not gate.jumps(import49, [export49], count49[:1] + [dict(running(1, 1), kind="godot_import")], 40.0, 40.0)[0],
    "an import running: one past the queue at a time")

mem49, total49, poll49, long49 = gate._memory, gate.total_ram_gb, gate.POLL_SECONDS, gate.JUMP_LONG_SECONDS
saved49 = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"godot_import": dict(gate.KINDS["godot_import"], ram_gb=1.41, commit_gb=1.4),
    "godot_export": dict(gate.KINDS["godot_export"], ram_gb=1.5, commit_gb=1.5)})
gate.total_ram_gb = lambda: None
gate.POLL_SECONDS = 0.05
gate._memory = lambda: (40.0, 40.0)
clear_gate()
owed_job("a49", "suite_remote", 0.5)
owed_job("b49", "scene", 0.5)
owed_job("c49", "godot_export", 0.5)
queued("art", "godot_export")
queued("ui", "godot_export")
gate.JUMP_LONG_SECONDS = 0.5
code49 = gate.run("perf", "godot_import", [sys.executable, "-c", "import time; time.sleep(1.0)"])
check(code49 == 0 and queue_of() == ["art godot_export", "ui godot_export"],
    "a gated import with three running and two exports queued ahead on the count: ran at once (%s)" % queue_of())
with open(gate._path("heavy_jobs.log")) as log49:
    text49 = log49.read()
check("\tjumped\tperf\tgodot_import\tpast 2 queued" in text49, "the log's jumped line")
check("\tjump_long\tperf\tgodot_import\tran " in text49, "one that ran past JUMP_LONG_SECONDS is logged by name")
out49 = io.StringIO()
with contextlib.redirect_stdout(out49):
    gate.summary(datetime.date.today().isoformat())
check("1 godot_import" in out49.getvalue() and "perf godot_import jump_long" in out49.getvalue(),
    "the summary counts it past the queue and lists the long one (%s)" % [l for l in out49.getvalue().splitlines() if "jump" in l or "past the queue" in l])
clear_gate()
owed_job("local49", "suite", 0.5)
queued("art", "godot_export")
taker49 = threading.Thread(target=lambda: gate.take("perf", "godot_import", os.getpid()), daemon=True)
taker49.start()
time.sleep(0.5)
check("perf" not in trees("running"), "a local suite running: no import past the queue (%s)" % trees("running"))
for each in gate._entries("running"):
    gate._retried(os.remove, gate._path("running", each["file"]))
check(until(lambda: "perf" in trees("running"), 10.0), "the suite done: it starts")
taker49.join(5)
gate.release("perf", "godot_import")
clear_gate()
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS, gate.JUMP_LONG_SECONDS = mem49, total49, poll49, long49
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins
if saved49 is not None:
    gate._write(gate._path("kinds.json"), saved49)
elif os.path.exists(gate._path("kinds.json")):
    gate._retried(os.remove, gate._path("kinds.json"))

print("== a test's own free memory, never a real take's (394 amended (50)) ==")
saved50 = {name: os.environ.get(name) for name in ("HEAVY_JOBS_DIR", "HEAVY_JOB_TEST_FREE_GB")}
os.environ["HEAVY_JOB_TEST_FREE_GB"] = "64"
os.environ["HEAVY_JOBS_DIR"] = STATE
check(gate._test_free_gb() == 64.0, "honoured with this test's own state folder")
for folder50 in (gate.REAL_STATE_DIR, gate.REAL_STATE_DIR.replace(chr(92), "/"), gate.REAL_STATE_DIR.lower(), gate.REAL_STATE_DIR + chr(92)):
    os.environ["HEAVY_JOBS_DIR"] = folder50
    check(gate._test_free_gb() is None, "ignored with the real folder, spelled %s" % folder50)
os.environ.pop("HEAVY_JOBS_DIR")
check(gate._test_free_gb() is None, "ignored with no folder named (the real one)")
os.environ["HEAVY_JOBS_DIR"] = STATE
os.environ["HEAVY_JOB_TEST_FREE_GB"] = "a lot"
check(gate._test_free_gb() is None, "ignored when not a number")
os.environ.pop("HEAVY_JOB_TEST_FREE_GB")
check(gate._test_free_gb() is None, "and when not set")
for name50, value50 in saved50.items():
    if value50 is None:
        os.environ.pop(name50, None)
    else:
        os.environ[name50] = value50
# Across a process, as the take itself reads it: status prints the free RAM it went by.
said50 = subprocess.run([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(gate.__file__)), "heavy_job.py"), "status"],
    env=dict(os.environ, HEAVY_JOBS_DIR=STATE, HEAVY_JOB_TEST_FREE_GB="64"), capture_output=True, text=True, timeout=120).stdout
check("free RAM 64.0 GB" in said50, "a gate process of its own goes by the figure: %s" % [line for line in said50.splitlines() if "free RAM" in line][:1])

print("== a saturn landing is uncounted (394 amended (52)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
remote52 = dict(gate.KINDS["suite_remote"], kind="suite_remote", ram_gb=1.6, commit_gb=1.6)
landing52 = dict(running(1.6, 0.1), kind="suite_remote", tree="perf-timed")
early52 = dict(running(1.6, 0.0), kind="suite_remote", tree="ui")  # its land.sh started before its lock: adopted, running
scene52 = dict(running(1.2, 0.7), kind="scene", tree="physics")
check(gate.counted([landing52]) == 0 and gate.counted([landing52, early52]) == 1,
    "one running suite_remote counts for nothing; a second still counts")
# This morning's shape (11-14 09:28): a landing testing on saturn, a second land.sh started early,
# one scene running, sixteen scenes queued. Each head judged in turn, started when it may.
going52 = [landing52, early52, scene52]
started52 = 0
for _ in range(16):
    ok52, why52 = gate.decide(dict(gate.KINDS["scene"], kind="scene", ram_gb=1.2, commit_gb=1.2), going52, True, 30.0, None, 40.0)
    if not ok52:
        break
    going52 = going52 + [dict(running(1.2, 0.0), kind="scene")]
    started52 += 1
check(started52 == 1 and sum(1 for each in going52 if each["kind"] == "scene") == 2,
    "this morning's shape: two scenes run (one started; before, none could), the third held (%d started; %s)" % (started52, why52))
check(not gate.decide(dict(gate.KINDS["scene"], kind="scene", ram_gb=1.2, commit_gb=1.2), [landing52, scene52, dict(running(1.2, 0.0), kind="scene")],
    True, 30.0, None, 40.0)[0], "with the landing alone, still two scenes at most")
ok52, why52 = gate.decide(dict(gate.KINDS["godot_export"], kind="godot_export", ram_gb=1.5, commit_gb=1.5), going52, True, 30.0, None, 40.0)
check(not ok52 and "3 heavy jobs running" in why52, "and with the early land.sh counted, the three places are full (%s)" % why52)
ok52, _ = gate.decide(dict(gate.KINDS["godot_export"], kind="godot_export", ram_gb=1.5, commit_gb=1.5), [landing52] + going52[2:], True, 30.0, None, 40.0)
check(ok52, "without it, the landing on saturn leaves the third place to an export")
three52 = [dict(running(1.2, 1.0), kind="scene"), dict(running(1.2, 1.0), kind="scene"), dict(running(1.5, 1.0), kind="godot_export")]
check(gate.decide(remote52, three52, True, 30.0, None, 40.0)[0], "a landing's take starts beside three counted jobs")
ok52, why52 = gate.decide(remote52, three52, True, 10.0, None, 40.0)
check(not ok52 and "GB free" in why52, "but its 1.6 GB is still owed against the 8 GB margin (%s)" % why52)
# One at a time is the land lock's: a second take is granted to wait on it (394 amended (36), uncounted
# as a waiter), and one whose land.sh runs early counts, as above.
check(gate.decide(remote52, [landing52], True, 30.0, None, 40.0)[0], "a second landing's take is granted to wait on the land lock, as before")
suite52 = dict(gate.KINDS["suite"], kind="suite", ram_gb=6.5, commit_gb=6.5)
check(gate.counted([dict(running(6.5, 1.0), kind="suite")]) == 1, "a local suite still counts")
check(not gate.decide(dict(gate.KINDS["bench"], kind="bench", ram_gb=2.0, commit_gb=1.0), [landing52], True, 30.0, None, 40.0)[0],
    "a bench still never starts beside a landing")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins

print("== takes waiting on the lock marked again; flags never from kinds.json (394 amended (53)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
saved53 = (gate.wait_turn, gate._outer_run, gate.stray_refused)
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
def granted53(tree, kind, pid, watched, expect_minutes=None, caller=None):
    """A take granted as 37's guard grants it: an adopter named at once."""
    name = "%s-suite_remote-%d.json" % (tree, pid)
    gate._write(gate._path("running", name), gate.guard({"tree": tree, "kind": "suite_remote", "pid": pid, "ram_gb": 1.6,
        "commit_gb": 1.6, "gpu": False, "using_gb": 0.0, "using_commit_gb": 0.0, "watched": False, "started": time.time(), "queued": time.time(),
        "estimate": "suite_remote", "gate": gate.GATE_REVISION}, pid, 1.0))
    return name, "suite_remote"
gate.wait_turn, gate._outer_run, gate.stray_refused = granted53, (lambda: None), (lambda tree, kind: False)
try:
    with contextlib.redirect_stdout(io.StringIO()):
        gate.take("art-kit", "suite_remote", os.getpid())
    marked53 = gate._read(gate._path("running", "art-kit-suite_remote-%d.json" % os.getpid()))
    check(bool(marked53.get("adopted_by") and marked53.get("guard") and marked53.get("lock_wait")),
        "a take granted with its guard's adopter named is marked waiting on the land lock (none was from 37 on): %s" % marked53)
    check(marked53.get("pid") == os.getpid() and marked53.get("ram_gb") == 1.6, "and nothing else of it changes")
    # This morning's second shape (10:13): a landing testing (adopted by its land.sh), a scene, five granted takes.
    with contextlib.redirect_stdout(io.StringIO()):
        for n53, tree53 in enumerate(("npc-forget", "pc-character-shelter", "maps", "dungeon-followup")):
            gate.take(tree53, "suite_remote", os.getpid())  # A live pid: a dead one is pruned as stale.
    landing53 = dict(running(1.6, 1.2), kind="suite_remote", tree="lore", adopted_by=1, started=time.time() - 600)
    going53 = [landing53, dict(running(1.2, 0.7), kind="scene", tree="economy")] + gate._entries("running")
    check(sum(1 for each in going53 if each.get("lock_wait")) == 5, "all five granted takes are marked")
    ok53, why53 = gate.decide(dict(gate.KINDS["scene"], kind="scene", ram_gb=1.2, commit_gb=1.2), going53, True, 34.0, None, 40.0)
    check(ok53, "five takes waiting on the lock and a landing hold no place: a second scene starts (%s)" % why53)
    ok53, why53 = gate.decide(dict(gate.KINDS["suite_remote"], kind="suite_remote", ram_gb=1.6, commit_gb=1.6), going53, True, 34.0, None, 40.0)
    check(not ok53 and "wait on the land lock" in why53, "and a sixth take queues at the gate: at most 3 wait (%s)" % why53)
    # land.sh adopting a marked take: counted again while its tests run.
    gate._adopt_take("art-kit", "suite_remote")
    adopted53 = gate._read(gate._path("running", "art-kit-suite_remote-%d.json" % os.getpid()))
    check(not adopted53.get("lock_wait") and not adopted53.get("guard"), "its land.sh adopting it ends the wait")
finally:
    gate.wait_turn, gate._outer_run, gate.stray_refused = saved53
    for each in gate._entries("running"):
        os.remove(gate._path("running", each["file"]))
# A kind's flags from the code's table only. An old waiter's table (gate 44) has no flag for suite_remote;
# kinds.json carries one, as every run of 52's code wrote it.
table53 = gate._read(gate._path("kinds.json")) or {}
table53["suite_remote"] = dict(table53.get("suite_remote", {"ram_gb": 1.6}), uncounted=True)
gate._write(gate._path("kinds.json"), table53)
saved_kinds53 = gate.KINDS["suite_remote"]
try:
    gate.KINDS["suite_remote"] = {key: value for key, value in saved_kinds53.items() if key != "uncounted"}
    old53 = dict(gate.kinds()["suite_remote"], kind="suite_remote", ram_gb=1.6, commit_gb=1.6)
    check("uncounted" not in old53, "a waiter whose table has no flag reads none from a kinds.json row that has it")
    three53 = [dict(running(1.2, 1.0), kind="scene"), dict(running(1.2, 1.0), kind="scene"), dict(running(1.5, 1.0), kind="godot_export")]
    ok53, why53 = gate.decide(old53, three53 + [dict(running(1.6, 0.1), kind="suite_remote")], True, 30.0, None, 40.0)
    check(not ok53 and "heavy jobs running" in why53, "so its suite_remote never starts past MAX_RUNNING (%s)" % why53)
finally:
    gate.KINDS["suite_remote"] = saved_kinds53
check(gate.kinds()["suite_remote"].get("uncounted"), "the code's own flag holds whatever the file says")
gate._write_kinds(gate._read(gate._path("kinds.json")))
check(all("uncounted" not in row for row in gate._read(gate._path("kinds.json")).values()),
    "kinds.json is written with no row carrying a code-only flag")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins

print("== a take granted by older code read as waiting on the lock (394 amended (54)) ==")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
def old_take54(tree, adopted=False, kind="suite_remote"):
    """A take as a waiter of gate 44/45 left it: its guard, no lock_wait; or adopted by its land.sh."""
    entry = {"tree": tree, "kind": kind, "pid": os.getpid(), "ram_gb": 1.6, "commit_gb": 1.6, "gpu": False,
        "using_gb": 0.0, "using_commit_gb": 0.0, "watched": False, "started": time.time(), "queued": time.time(),
        "estimate": kind, "gate": 45}
    if adopted:
        entry.update(adopted_by=os.getpid(), adopted_since=gate.started_at(os.getpid()))
    else:
        gate.guard(entry, os.getpid(), 1.0)
    gate._write(gate._path("running", "%s-%s-1.json" % (tree, kind)), entry)
for tree54 in ("builder", "voice", "ui-design"):
    old_take54(tree54)
old_take54("enemy-ai-temper", adopted=True)
old_take54("pc-character", kind="scene")
read54 = {each["tree"]: each for each in gate._entries("running")}
check(all(read54[tree].get("lock_wait") for tree in ("builder", "voice", "ui-design")),
    "three takes an older waiter granted (guard, no mark) are read as waiting on the land lock")
check(not read54["enemy-ai-temper"].get("lock_wait"), "a take its land.sh adopted is not: its landing runs")
check(not read54["pc-character"].get("lock_wait"), "nor a scene with a guard")
check(not gate._read(gate._path("running", "builder-suite_remote-1.json")).get("lock_wait"), "a read alone leaves the file as its waiter left it")
going54 = list(read54.values())
ok54, why54 = gate.decide(dict(gate.KINDS["scene"], kind="scene", ram_gb=1.2, commit_gb=1.2), going54, True, 30.0, None, 40.0)
check(ok54, "a landing, a scene and three such takes: a second scene starts (%s)" % why54)
ok54, why54 = gate.decide(dict(gate.KINDS["suite_remote"], kind="suite_remote", ram_gb=1.6, commit_gb=1.6), going54, True, 30.0, None, 40.0)
check(not ok54 and "wait on the land lock" in why54, "and a fourth take waits on 36's cap (%s)" % why54)
# The mixed state (11-14 after 53): an old judge reads the file as written, the three takes counted.
raw54 = [dict(gate._read(gate._path("running", each["file"])), file=each["file"]) for each in going54]
check(sum(1 for each in raw54 if each.get("lock_wait")) == 0, "an old judge reads them unmarked, as the file has them")
ok54, why54 = gate.decide(dict(gate.KINDS["scene"], kind="scene", ram_gb=1.2, commit_gb=1.2), raw54, True, 30.0, None, 40.0)
check(not ok54 and "heavy jobs running" in why54, "so an old judge's head scene waits on the count (%s), a new judge's starts" % why54)
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
# Every other kind read exactly as before, guard or none; a plain run (watched, never guarded) never a waiter.
for kind54 in ("suite", "scene", "net", "bench", "soak", "godot_import", "load_check"):
    old_take54("t-" + kind54, kind=kind54)
plain54 = {"tree": "plain", "kind": "suite_remote", "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()),
    "ram_gb": 1.6, "commit_gb": 1.6, "gpu": False, "using_gb": 0.0, "using_commit_gb": 0.0, "watched": True,
    "started": time.time(), "queued": time.time(), "estimate": "suite_remote", "gate": 46}
gate._write(gate._path("running", "plain-suite_remote-1.json"), plain54)
read54 = {each["tree"]: each for each in gate._entries("running")}
check(not any(read54["t-" + kind].get("lock_wait") for kind in ("suite", "scene", "net", "bench", "soak", "godot_import", "load_check")),
    "a guarded suite, scene, net, bench, soak, import or load check is never read as waiting on the lock")
check("plain" in read54 and not read54["plain"].get("lock_wait"), "a plain heavy_job run of suite_remote (watched, no guard) never is")
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
# The lock's holder before land.sh adopts its take: the lock take's own beat leaves 53's mark, so 53 and
# this read agree (a waiter until the adoption, 58 s at the median on 11-11 to 11-14, 417 s at most).
old_take54("holder")
marked54 = gate._read(gate._path("running", "holder-suite_remote-1.json"))
gate._write(gate._path("running", "holder-suite_remote-1.json"), dict(marked54, lock_wait=True))
with contextlib.redirect_stdout(io.StringIO()):
    gate.beat("holder", "suite_remote")
check(gate._read(gate._path("running", "holder-suite_remote-1.json")).get("lock_wait"), "the lock take's beat leaves a 53 mark")
gate._write(gate._path("running", "holder-suite_remote-1.json"), marked54)
with contextlib.redirect_stdout(io.StringIO()):
    gate.beat("holder", "suite_remote")
check([each.get("lock_wait") for each in gate._entries("running")] == [True], "and an unmarked holder reads the same")
gate._adopt_take("holder", "suite_remote")
check([each.get("lock_wait") for each in gate._entries("running")] == [None], "land.sh's adoption ends it for both")
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
# A take's own beat writes back the entry as read (release's reading of the diff): the file then carries 53's mark.
old_take54("beaten")
check(not gate._read(gate._path("running", "beaten-suite_remote-1.json")).get("lock_wait"), "an older waiter's grant: no mark in its file")
with contextlib.redirect_stdout(io.StringIO()):
    gate.beat("beaten", "suite_remote")
check(gate._read(gate._path("running", "beaten-suite_remote-1.json")).get("lock_wait") is True,
    "beaten under this code: its file now carries lock_wait, as 53's grant writes it")
gate._adopt_take("beaten", "suite_remote")
adopted54 = gate._read(gate._path("running", "beaten-suite_remote-1.json"))
check(not adopted54.get("lock_wait") and not adopted54.get("guard"), "and land.sh's adoption clears it with the guard")
for each in gate._entries("running"):
    os.remove(gate._path("running", each["file"]))
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = real_margins

print("== out of reach, said as such (394 amended (57)) ==")
# Companions' net, 11-16: first in the queue over an hour beside three running jobs, said "3 heavy
# jobs running" for three hours while it could not start with every gated job done.
margins56 = (gate.MARGIN_GB, gate.COMMIT_MARGIN_GB)
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0  # the real gate's margins (checks above move them)
net56 = dict(gate.kinds().get("net") or gate.KINDS["net"], kind="net")
three56 = [{"tree": "a", "kind": "scene", "ram_gb": 1.6, "using_gb": 0.8, "gpu": False, "started": time.time() - 60},
    {"tree": "r", "kind": "suite", "ram_gb": 7.2, "using_gb": 1.8, "gpu": False, "started": time.time() - 60},
    {"tree": "s", "kind": "scene", "ram_gb": 1.6, "using_gb": 2.2, "gpu": False, "started": time.time() - 60}]
check(gate.out_of_reach(net56, three56, 14.1, 10.4), "the net at 14.1 GB / 10.4 GB free beside 4.8 GB of gated jobs: out of reach")
why56 = gate.reach_why(net56, three56, 14.1, 10.4)
check(why56.startswith("out of reach: 18.9 GB RAM / 15.2 GB commit with every gated job done, %.1f / %.1f wanted" % (
    net56["ram_gb"] + gate.MARGIN_GB, gate.commit_of(net56) + gate.COMMIT_MARGIN_GB)) and "memory held outside the gate" in why56,
    "reach_why: the figures with every gated job done against what it wants, and what holds it (%s)" % why56)
queue56 = [entry41("companions", "net", True, 1), entry41("builder", "scene", True, 2)]
said = gate.queue_reasons(queue56, three56, 14.1, 10.4, None)
check(said[0].startswith("waits: out of reach: 18.9 GB RAM") and "heavy jobs running" not in said[0],
    "status: the head out of reach says so, not the count it met first (%s)" % said[0])
check("out of reach" not in said[1], "and the scene behind it is judged as before: it holds nobody (%s)" % said[1])
said = gate.queue_reasons(queue56, three56, 30.0, 30.0, None)
check("out of reach" not in said[0], "in reach, the head says what it waits on as before (%s)" % said[0])
gate.log("reach", "companions", "net", "out of reach 31 min at the head: " + why56)
with contextlib.redirect_stdout(io.StringIO()) as out56:
    gate.summary(datetime.date.today().isoformat())
check(any(" companions net reach: out of reach 31 min" in line for line in out56.getvalue().splitlines()),
    "the daily summary lists a row out of reach past REACH_LOG_SECONDS (%s)" % out56.getvalue().splitlines()[:6])
check("reach" in gate.SUMMARY_EVENTS and gate.REACH_LOG_SECONDS == 1800, "logged once at 30 minutes, an event the summary reads")
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = margins56

print("== the sleepers ==")
seen, left = [pid for pid, _ in sleepers_seen()], stop_sleepers()
check(len(seen) >= 3 and not left, "each long sleeper stopped with its run, none left alive (%d started: %s; alive at the end: %s)" % (
    len(seen), seen, left))
# The reused id: this test's own process, made before any sleeper wrote, is never taken for one
# written now; and a sleeper's line is told from a process made after it.
check(not still_the_sleeper(os.getpid(), time.time() - 3600) and still_the_sleeper(os.getpid(), time.time()) == (gate.started_at(os.getpid()) is not None or os.name != "nt"),
    "an id is its sleeper only if its process was made before the sleeper wrote its line")
print("== main frozen: the light kinds pass a landing's queued suite (394 amended (59)) ==")
# 11-16 15:24:51: release's cut froze main; perf-outreach's suite_remote (1.7 GB) stood at the
# head a second at a time, fitting alone but not beside a 1.0 GB load_check, so the load_checks
# waited on landings that could not land. Here at 10.0 GB free: the suite_remote alone fits
# (1.7 + 8), with the load_check beside it does not (2.7 + 8).
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = 8.0, 4.0
load59 = dict(gate.KINDS["load_check"], kind="load_check", ram_gb=1.0, commit_gb=1.0)
remote59 = dict(gate.KINDS["suite_remote"], kind="suite_remote", ram_gb=1.7, commit_gb=1.7, tree="perf-outreach")
suite59 = dict(gate.KINDS["suite"], kind="suite", ram_gb=1.7, commit_gb=1.7, tree="economy")
own59 = dict(remote59, tree="psykinetic-release")
scene59 = dict(gate.KINDS["scene"], kind="scene", ram_gb=1.7, commit_gb=1.0, tree="maps")
lock59 = os.path.join(STATE, "frozen59", "land.lock")
was59 = os.environ.get(gate.LAND_LOCK_ENV)
os.environ[gate.LAND_LOCK_ENV] = lock59


def mark59(folder, stamp, age, what=None):
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(folder)
    for name, text in (("owner", "psykinetic-release"), (stamp, str(int(time.time() - age)))) + ((("what", what),) if what else ()):
        with open(os.path.join(folder, name), "w") as handle:
            handle.write(text + "\n")


def clear59():
    shutil.rmtree(os.path.dirname(lock59), ignore_errors=True)


clear59()
ok59, holder59, why59 = gate.jumps(load59, [remote59], [], 10.0, 40.0)
check(gate.main_frozen() == "" and not ok59 and holder59 == 0 and "not beside" in why59,
    "unfrozen: a landing's suite_remote that would start now holds it, as 48 has it (%s)" % why59)
mark59(lock59 + ".freeze", "beat", 10)
check(gate.main_frozen() == "psykinetic-release", "a pending freeze beaten 10 s ago reads frozen, its owner named")
check(gate.jumps(load59, [remote59], [], 10.0, 40.0)[0] and gate.jumps(load59, [suite59, remote59], [], 10.0, 40.0)[0],
    "frozen: past a landing's suite_remote and a local landing suite, which cannot land till the unfreeze")
check(gate.decide(load59, [], True, 10.0, None, 40.0)[0] and not gate.decide(load59, [], True, 8.5, None, 40.0)[0],
    "memory still first come: it starts only when its own 1.0 + 8 GB fit (10.0 yes, 8.5 no)")
ok59, holder59, _ = gate.jumps(load59, [own59], [], 10.0, 40.0)
check(not ok59 and holder59 == 0, "the freeze's owner's own suite (release's cut) is never passed")
ok59, holder59, why59 = gate.jumps(load59, [scene59], [], 10.0, 40.0)
check(not ok59 and "not beside" in why59, "a scene ahead is judged as before: frozen passes only landings' suites (%s)" % why59)
check(not gate.jumps(dict(remote59, tree="perf-rows"), [remote59], [], 10.0, 40.0)[0],
    "a landing behind a frozen landing does not pass it: the frozen keep their order among themselves")
mark59(lock59 + ".freeze", "beat", gate.LAND_LOCK_STALE_SECONDS + 100)
check(gate.main_frozen() == "" and not gate.jumps(load59, [remote59], [], 10.0, 40.0)[0],
    "a mark nobody has beaten for %d s (no cut running) frees nothing: held as unfrozen" % (gate.LAND_LOCK_STALE_SECONDS + 100))
clear59()
mark59(lock59, "since", 30, what="v0.1.225 cut (main frozen)")
check(gate.main_frozen() == "psykinetic-release" and gate.jumps(load59, [remote59], [], 10.0, 40.0)[0],
    "the lock held for the cut, \"main frozen\" in its what: frozen, passed")
mark59(lock59, "since", 30, what="ui-faraway: the keeper asks again")
check(gate.main_frozen() == "" and not gate.jumps(load59, [remote59], [], 10.0, 40.0)[0],
    "the lock held by a landing (no \"main frozen\"): not frozen, held")
mark59(lock59 + ".freeze", "beat", 10)
check(gate.jumps(load59, [remote59], [], 10.0, 40.0)[0], "frozen again")
clear59()
check(gate.main_frozen() == "" and not gate.jumps(load59, [remote59], [], 10.0, 40.0)[0],
    "the mark gone: the rule stops at the next look")
stamp59 = {}
for each in (lock59 + ".freeze",):
    mark59(each, "beat", 10)
    stamp59 = {name: os.path.getmtime(os.path.join(each, name)) for name in os.listdir(each)}
    gate.main_frozen()
    gate.jumps(load59, [remote59], [], 10.0, 40.0)
    check({name: os.path.getmtime(os.path.join(each, name)) for name in os.listdir(each)} == stamp59,
        "the lock's files only read: nothing written or touched")
clear59()
if was59 is None:
    os.environ.pop(gate.LAND_LOCK_ENV, None)
else:
    os.environ[gate.LAND_LOCK_ENV] = was59

print("== the land lock's room: a waiter charged its own reservation only (394 amended (63)) ==")
# 11-16 from 21:08:28: the lock free, perf-ports first of three suite_remote takes on it, "1.0 to 1.5
# GB short" at 10.3 GB free (margin 8, its 1.7, a scene's 0.1 owed: 9.8 wanted), twenty landings
# behind. The check left the take out and then ran as_owed, so the next-oldest waiter became the
# head and owed its whole 1.7: every waiter needed the margin and two reservations (11.5 GB).
import importlib.util as importlib63
mem63 = gate._memory
lock63 = os.path.join(STATE, "room63", "land.lock")
os.makedirs(os.path.dirname(lock63), exist_ok=True)
free63 = [10.3]
gate._memory = lambda: (free63[0], 40.0)
main_dir63 = tempfile.mkdtemp(prefix="heavy_job_main_")
shown63 = subprocess.run(["git", "-C", os.path.dirname(os.path.abspath(gate.__file__)), "show", "origin/main:tools/heavy_job.py"],
    capture_output=True, text=True, encoding="utf-8", timeout=60)
check(shown63.returncode == 0 and "GATE_REVISION" in shown63.stdout, "main's gate code read (origin/main:tools/heavy_job.py)")
with open(os.path.join(main_dir63, "heavy_job.py"), "w", encoding="utf-8", newline="") as handle:
    handle.write(shown63.stdout)
spec63 = importlib63.spec_from_file_location("heavy_job_main63", os.path.join(main_dir63, "heavy_job.py"))
old63 = importlib63.module_from_spec(spec63)
spec63.loader.exec_module(old63)
old63._memory = gate._memory
# This test's boot as well, as old61's (450 amended (3)): main's own read the real one, and
# dropped as from before it the takes below made up as 15 minutes old, within 16 minutes of a
# boot (v0.1.241's cut, try 2 at 23:45 after the 23:35 boot: seven rows read "()").
old63.boot_time = gate.boot_time
print("  main's gate code: revision %s beside this one's %d" % (old63.GATE_REVISION, gate.GATE_REVISION))
for folder in ("queue", "running"):
    for name in os.listdir(gate._path(folder)):
        gate._retried(os.remove, gate._path(folder, name))


def take63(tree, ram, started, lock_wait=True, using=0.0, kind="suite_remote"):
    gate._write(gate._path("running", "%s-%s-%d.json" % (tree, kind, os.getpid())), {"tree": tree, "kind": kind,
        "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()), "queued": started - 60, "started": started,
        "ram_gb": ram, "commit_gb": 1.0, "gpu": False, "using_gb": using, "using_commit_gb": using, "watched": False,
        **({"lock_wait": True} if lock_wait else {})})


def turn63(code, tree):
    said = io.StringIO()
    with contextlib.redirect_stdout(said):
        got = code.lock_turn(tree, lock63, True)
    return got, said.getvalue()


def fresh63():
    shutil.rmtree(lock63 + ".waiters", ignore_errors=True)
    try:
        os.remove(lock63 + ".log")
    except OSError:
        pass


def log63():
    try:
        with open(lock63 + ".log") as handle:
            return handle.read()
    except OSError:
        return ""


now63 = time.time()
take63("perf-ports", 1.7, now63 - 900)
take63("lore", 1.7, now63 - 800)
take63("perf-busyrow", 1.7, now63 - 300)
take63("dungeon-nichefix", 1.1, now63 - 60, lock_wait=False, using=1.0, kind="scene")
fresh63()
code63, said63 = turn63(gate, "perf-ports")
check(code63 == 0, "three on a free lock, 10.3 GB free (the true need 9.8, the old 11.5): the head is fed and takes it (%s, %s)"
    % (code63, said63.strip()))
fresh63()
code63, said63 = turn63(old63, "perf-ports")
check(code63 == 1 and "no room yet" in said63 and gate.GATE_REVISION > old63.GATE_REVISION or code63 == 0 and old63.GATE_REVISION >= 48,
    "and main's code before this mend refuses it (%s)" % said63.strip())
fresh63()
code63, said63 = turn63(gate, "lore")
check(code63 == 1 and "no room yet: 1.2 GB short" in said63,
    "the second is charged the head's 1.7 once and its own once, 11.5 wanted at 10.3: 1.2 short (%s)" % said63.strip())
gate._retried(os.remove, gate._path("running", "perf-busyrow-suite_remote-%d.json" % os.getpid()))
fresh63()
code63, said63 = turn63(gate, "perf-ports")
check(code63 == 0, "two on a free lock: the head fed as well (%s)" % said63.strip())
free63[0] = 9.5
fresh63()
code63, said63 = turn63(gate, "perf-ports")
check(code63 == 1 and "no room yet: 0.3 GB short" in said63,
    "9.5 GB free, under the true need 9.8: the head refused, short its own 0.3 alone (%s)" % said63.strip())
check(log63().count("kept for perf-ports: free, and 0.3 GB short of its suite_remote's 1.7 GB reservation") == 1,
    "the refusal for room is written in the lock's log at once (%s)" % log63().strip()[:200])
turn63(gate, "perf-ports")
check(log63().count("kept for perf-ports") == 1, "a second try a moment later: no second line")
record63 = gate._read(os.path.join(lock63 + ".waiters", "perf-ports.json"))
record63["short_logged"] = time.time() - gate.LOCK_SHORT_LOG_SECONDS - 5
gate._write(os.path.join(lock63 + ".waiters", "perf-ports.json"), record63)
turn63(gate, "perf-ports")
check(log63().count("kept for perf-ports") == 2, "past %d s, a line again" % gate.LOCK_SHORT_LOG_SECONDS)
check(not re.search(r"^\S+ \S+ taken by ", log63(), re.M), "the line never reads as a take of the lock")
# Beside main's code: a waiter whose checkout runs main's code is no worse off. Its own try is
# judged by its own code, as today; behind the new head it is refused naming the head, as today.
free63[0] = 12.0  # Room for the second too: what it meets is the order.
fresh63()
take63("perf-busyrow", 1.7, now63 - 300)
turn63(gate, "perf-ports")
code63, said63 = turn63(old63, "lore")
check(code63 == 1 and "perf-ports is ahead of you" in said63, "a waiter on main's code behind a fed head: refused naming it, as today (%s)" % said63.strip())
code63, said63 = turn63(gate, "lore")
check(code63 == 1 and "perf-ports is ahead of you" in said63, "the same waiter on this code: the same answer")
for name in os.listdir(gate._path("running")):
    gate._retried(os.remove, gate._path("running", name))
fresh63()
gate._memory = mem63
shutil.rmtree(main_dir63, ignore_errors=True)
print("== a landing keeps its place across a freeze (394 amended (61)) ==")
# 11-16: four cuts, each refusing the head of a queue about twenty deep; enemy-ai's digger, three
# hours queued, sent back at 19:00 and queued again at the back. A place record keeps its ticket;
# it holds nothing and blocks nothing. The first take of this also held another tree's landing row
# while frozen, and waiters on main's older gate code waited behind the held row (19:37-20:35, the
# v0.1.226 export among them): every row here that matters runs beside a waiter on main's code.
import threading as threading61
import importlib.util as importlib61
mem61, total61, poll61 = gate._memory, gate.total_ram_gb, gate.POLL_SECONDS
margins61 = gate.MARGIN_GB, gate.COMMIT_MARGIN_GB
free61 = [40.0]
local61 = os.environ.get("LAND_LOCAL")
os.environ["LAND_LOCAL"] = "1"  # No saturn probe: these suites are judged as suites.
saved61 = gate._read(gate._path("kinds.json"))
gate._write(gate._path("kinds.json"), {"suite": dict(gate.KINDS["suite"], ram_gb=2.0, commit_gb=1.0, lean_first=False, max_running=1),
    "scene": dict(gate.KINDS["scene"], ram_gb=1.0, commit_gb=1.0),
    "godot_export": dict(gate.KINDS["godot_export"], ram_gb=1.0, commit_gb=1.0)})
lock61 = os.path.join(STATE, "frozen61", "land.lock")
was61 = os.environ.get(gate.LAND_LOCK_ENV)
os.environ[gate.LAND_LOCK_ENV] = lock61
os.makedirs(os.path.dirname(lock61), exist_ok=True)
# main's present gate code, as a waiter from a checkout not yet rebased runs it.
main_dir61 = tempfile.mkdtemp(prefix="heavy_job_main_")
shown61 = subprocess.run(["git", "-C", os.path.dirname(os.path.abspath(gate.__file__)), "show", "origin/main:tools/heavy_job.py"],
    capture_output=True, text=True, encoding="utf-8", timeout=60)
check(shown61.returncode == 0 and "GATE_REVISION" in shown61.stdout, "main's gate code read (origin/main:tools/heavy_job.py)")
with open(os.path.join(main_dir61, "heavy_job.py"), "w", encoding="utf-8", newline="") as handle:
    handle.write(shown61.stdout)
spec61 = importlib61.spec_from_file_location("heavy_job_main61", os.path.join(main_dir61, "heavy_job.py"))
old61 = importlib61.module_from_spec(spec61)
spec61.loader.exec_module(old61)
print("  main's gate code: revision %s beside this one's %d" % (old61.GATE_REVISION, gate.GATE_REVISION))
# Main's code reads this machine's boot as well: entries made up as hours old would be dropped
# as from before it for three hours after any boot (v0.1.229's cut, 11-17).
boot61 = old61.boot_time
old61.boot_time = gate.boot_time
for each in (gate, old61):
    each.MARGIN_GB, each.COMMIT_MARGIN_GB = 8.0, 4.0
    each._memory = lambda: (free61[0], free61[0])
    each.total_ram_gb = lambda: None
    each.POLL_SECONDS = 0.05


def clear61():
    for folder in ("queue", "running", gate.PLACES):
        if os.path.isdir(gate._path(folder)):
            for name in os.listdir(gate._path(folder)):
                try:
                    gate._retried(os.remove, gate._path(folder, name))
                except FileNotFoundError:
                    pass


def freeze61(age):
    folder = lock61 + ".freeze"
    shutil.rmtree(folder, ignore_errors=True)
    os.makedirs(folder)
    for name, text in (("owner", "psykinetic-release"), ("why", "v0.1.226 cut"), ("beat", str(int(time.time() - age)))):
        with open(os.path.join(folder, name), "w") as handle:
            handle.write(text + "\n")


def unfreeze61():
    shutil.rmtree(lock61 + ".freeze", ignore_errors=True)


def until61(condition, seconds=30.0):
    end = time.time() + seconds
    while not condition() and time.time() < end:
        time.sleep(0.05)
    return condition()


def trees61(folder):
    return [each["tree"] for each in gate._entries(folder)]


def taker61(tree, kind="suite", code=None):
    each = threading61.Thread(target=lambda: (code or gate).take(tree, kind, os.getpid()), daemon=True)
    each.start()
    return each


def queued61(tree, kind="suite", code=None):
    # Queued, after the rows already there (each ticket its own ns).
    each = taker61(tree, kind, code)
    until61(lambda: tree in trees61("queue"))
    time.sleep(0.05)
    return each


def status61():
    shown = io.StringIO()
    with contextlib.redirect_stdout(shown):
        gate.status()
    return shown.getvalue()


def refused61(tree, queued, started):
    # A take that started before the freeze and waits on the lock, as a landing's does.
    gate._write(gate._path("running", "%s-suite-%d.json" % (tree, os.getpid())), {"tree": tree, "kind": "suite",
        "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()), "queued": queued, "started": started,
        "ram_gb": 2.0, "commit_gb": 1.0, "gpu": False, "using_gb": 0.0, "using_commit_gb": 0.0, "watched": False})


def drain61(trees, seconds=60.0):
    # Releases each take as it starts (its script meeting the lock), in the order they start.
    started = []
    end = time.time() + seconds
    while len(started) < len(trees) and time.time() < end:
        for each in gate._entries("running"):
            if each["tree"] in trees and each["tree"] not in started:
                started.append(each["tree"])
                with contextlib.redirect_stdout(io.StringIO()):
                    gate.release(each["tree"], each["kind"])
        time.sleep(0.02)
    return started


clear61()
unfreeze61()
freeze61(5)
econ61 = taker61("economy-rack")
check(until61(lambda: "economy-rack" in trees61("running")),
    "frozen (the pending mark, beaten 5 s ago): another tree's suite at the head starts as ever; nothing is held")
shown61 = status61()
check("main frozen by psykinetic-release" in shown61 and "nothing is held" in shown61, "status says main is frozen and nothing is held")
gate.release("economy-rack", "suite")
econ61.join(5)
check([each["tree"] for each in gate.places()] == ["economy-rack"], "given back while frozen (its lock would answer 3): its place kept")
clear61()
freeze61(gate.LAND_LOCK_STALE_SECONDS + 100)
refused61("lore-stale", time.time() - 600, time.time() - 30)
gate.release("lore-stale", "suite")
check(not gate.places() and "no freeze any more" in status61(),
    "a mark unbeaten for %d s (land_lock.sh's stale time) is no freeze: a take given back keeps no place, status says so"
    % (gate.LAND_LOCK_STALE_SECONDS + 100))
unfreeze61()
clear61()

freeze61(5)
now61 = time.time()
refused61("enemy-ai-digger", now61 - 3 * 3600, now61 - 60)
with contextlib.redirect_stdout(io.StringIO()) as said61:
    gate.release("enemy-ai-digger", "suite")
kept61 = gate.places()
check([each["tree"] for each in kept61] == ["enemy-ai-digger"] and abs(kept61[0]["queued"] - (now61 - 3 * 3600)) < 1.0
    and "place in the queue kept" in said61.getvalue(),
    "a take given back while frozen, before its tree took the lock: its place kept, its queue time three hours back")
with open(lock61 + ".log", "a") as handle:
    handle.write("%s taken by dungeon-niche (a landing on the lock as the freeze came)\n" % time.strftime("%Y-%m-%d %H:%M:%S"))
refused61("dungeon-niche", now61 - 600, now61 - 30)
gate.release("dungeon-niche", "suite")
check([each["tree"] for each in gate.places()] == ["enemy-ai-digger"],
    "one whose tree took the lock since its start (it landed or tried to): no place kept")
check(gate.claim_place("companions", "suite") is None and [each["tree"] for each in gate.places()] == ["enemy-ai-digger"],
    "another tree's take claims nothing: a place is its own tree's")
scene61 = taker61("maps", "scene", old61)
check(until61(lambda: "maps" in trees61("running")),
    "a scene queued on main's code with a place record kept and no row: it starts (the record is no row)")
old61.release("maps", "scene")
scene61.join(5)

# Tonight's shape, beside main's code: the place's tree queues again while frozen, at its old
# ticket, and a scene and the freeze's own export queue behind it on main's code. Room short at
# first, so all three wait; with room the landing row starts (it is never held) and its script
# gives it back at the lock; the two behind start, as they do today.
free61[0] = 5.0
claimed61 = taker61("enemy-ai-digger")
until61(lambda: "enemy-ai-digger" in trees61("queue"))
entry61 = next(each for each in gate._entries("queue") if each["tree"] == "enemy-ai-digger")
check(abs(entry61.get("ticket", 0.0) - (now61 - 3 * 3600)) < 1.0 and abs(int(entry61["file"].split("-")[0]) / 1e9 - (now61 - 3 * 3600)) < 1.0
    and abs(entry61["queued"] - time.time()) < 60.0 and not gate.places(),
    "the tree's next take reclaims its place: the record gone, its first queue time carried as its ticket, queued now")
# 394 amended (61)'s reboot row: the machine started after the place's ticket and before the claim
# (11-17: places kept at the 09:35 freeze carried tickets from 04:15, the PC booted at 09:50).
# Each judge drops an entry queued before the boot; the reclaimed one is queued now.
gate.boot_time = old61.boot_time = lambda: now61 - 3600
check([each["tree"] for each in gate._entries("queue")] == ["enemy-ai-digger"]
    and [each["tree"] for each in old61._entries("queue")] == ["enemy-ai-digger"],
    "booted after its ticket and before its claim: the reclaimed take stays queued, this code and main's alike")
gate.boot_time = old61.boot_time = lambda: 0.0
behind61 = [queued61("maps", "scene", old61), queued61("psykinetic-release", "godot_export", old61)]
check(trees61("queue") == ["enemy-ai-digger", "maps", "psykinetic-release"] and not trees61("running"),
    "short of room: the reclaimed landing first, main's-code scene and export behind it (%s)" % trees61("queue"))
free61[0] = 40.0
check(until61(lambda: "enemy-ai-digger" in trees61("running")), "with room the reclaimed landing row starts though main is frozen: never held")
with contextlib.redirect_stdout(io.StringIO()):
    gate.release("enemy-ai-digger", "suite")
claimed61.join(5)
check(until61(lambda: {"maps", "psykinetic-release"} <= set(trees61("running")), 15.0),
    "the scene and the cut's export queued behind it on main's code start, as they do today (%s)" % trees61("running"))
check([(each["tree"], round(each["queued"])) for each in gate.places()] == [("enemy-ai-digger", round(now61 - 3 * 3600))],
    "the landing given back at the lock keeps its place again, at its first ticket")
old61.release("maps", "scene")
old61.release("psykinetic-release", "godot_export")
for each in behind61:
    each.join(5)

# A landing on main's code: queued while frozen after the place was kept, it sorts behind the
# reclaimed take (queued three hours before it, where it stood before the freeze) and behind
# nothing else, and starts as soon as that take is given back.
free61[0] = 5.0
lore61 = queued61("lore", "suite", old61)
digger61 = queued61("enemy-ai-digger")
check(trees61("queue") == ["enemy-ai-digger", "lore"],
    "a landing on main's code queued while frozen: behind the reclaimed take, queued three hours before it, and nothing else (%s)" % trees61("queue"))
free61[0] = 40.0
check(drain61(["enemy-ai-digger", "lore"]) == ["enemy-ai-digger", "lore"], "it starts next, its turn kept")
for each in (lore61, digger61):
    each.join(5)
clear61()
gate._write(gate._path(gate.PLACES, "lore.json"), {"tree": "lore", "kind": "suite", "queued": now61 - 7200,
    "kept_at": now61 - gate.PLACE_KEEP_SECONDS - 100, "frozen_seen": now61 - gate.PLACE_KEEP_SECONDS - 100, "owner": "psykinetic-release"})
check(gate.claim_place("lore", "suite") is None and not os.path.exists(gate._path(gate.PLACES, "lore.json")),
    "a place unclaimed past %d s from the freeze's last sight: dropped" % gate.PLACE_KEEP_SECONDS)
clear61()

# The coordinator's row: two trees refused at the freeze with older tickets and three rows queued
# meanwhile on main's code come back in strict ticket order at the unfreeze, the later refused
# woken first.
freeze61(5)
now61 = time.time()
refused61("animation", now61 - 300, now61 - 120)
refused61("dungeon", now61 - 200, now61 - 100)
gate.release("animation", "suite")
gate.release("dungeon", "suite")
unfreeze61()
free61[0] = 5.0
held61 = [queued61(tree, "suite", old61) for tree in ("q-first", "q-second", "q-third")]
held61.append(queued61("dungeon"))
time.sleep(0.3)
held61.append(queued61("animation"))
order61 = trees61("queue")
check(order61 == ["animation", "dungeon", "q-first", "q-second", "q-third"] and not trees61("running"),
    "the two refused back in the queue at their old tickets ahead of the three queued on main's code (%s)" % order61)
free61[0] = 40.0
started61 = drain61(["animation", "dungeon", "q-first", "q-second", "q-third"])
check(started61 == ["animation", "dungeon", "q-first", "q-second", "q-third"],
    "they start in strict ticket order, not as their waiters woke, main's code and this one's alike (%s)" % started61)
for each in held61:
    each.join(5)
clear61()
unfreeze61()
gate._memory, gate.total_ram_gb, gate.POLL_SECONDS = mem61, total61, poll61
old61.boot_time = boot61
gate.MARGIN_GB, gate.COMMIT_MARGIN_GB = margins61
shutil.rmtree(main_dir61, ignore_errors=True)
if local61 is None:
    os.environ.pop("LAND_LOCAL", None)
else:
    os.environ["LAND_LOCAL"] = local61
if was61 is None:
    os.environ.pop(gate.LAND_LOCK_ENV, None)
else:
    os.environ[gate.LAND_LOCK_ENV] = was61
if saved61 is not None:
    gate._write(gate._path("kinds.json"), saved61)

print("== status counts the landing takes on the older room check (394 amended (64)) ==")
# The coordinator, 11-16 after 4b86b0b2f: the rule against solo scenes on a free lock stays until
# every waiter judges room by 63's code; status says how many still don't, and which.
lock64 = os.path.join(STATE, "room64", "land.lock")
os.makedirs(lock64 + ".waiters", exist_ok=True)
check(gate.ROOM_CHECK_REVISION == 48, "the room check's first revision is 48 (394 amended (63))")
check(gate.old_room_takes([], [], lock64) is None, "no landing take: no line")


def entry64(tree, gate_rev, kind="suite_remote", lock_wait=False):
    entry = {"tree": tree, "kind": kind, "pid": os.getpid(), "pid_since": gate.started_at(os.getpid()),
        "queued": time.time() - 120, "started": time.time() - 60, "ram_gb": 1.7, "commit_gb": 1.0, "gpu": False,
        "using_gb": 0.0, "using_commit_gb": 0.0, "watched": False}
    if gate_rev is not None:
        entry["gate"] = gate_rev
    if lock_wait:
        entry["lock_wait"] = True
    return entry


queued64 = [entry64("q-old", 47), entry64("q-new", 48), entry64("q-unknown", None), entry64("q-scene", 40, kind="scene")]
got64 = gate.old_room_takes([], queued64, lock64)
check(got64 == (["q-old (revision 47)", "q-unknown (revision unknown)"], 3),
    "queued: revision 47 and none named, 48 not, a scene not counted (%s)" % (got64,))
gate._write(os.path.join(lock64 + ".waiters", "w-mended.json"), {"since": time.time() - 60, "last": time.time(), "gate": 48})
gate._write(os.path.join(lock64 + ".waiters", "w-stale.json"), {"since": time.time() - 60, "last": time.time(), "gate": 47})
running64 = [entry64("w-mended", 47, lock_wait=True), entry64("w-stale", 48, lock_wait=True), entry64("w-unwritten", 47, lock_wait=True)]
got64 = gate.old_room_takes(running64, [], lock64)
check(got64 == (["w-stale (revision 47)", "w-unwritten (revision 47)"], 3),
    "on the lock: its own lock_turn's revision first (a gate copy at 47, a checkout at 48: not named), else its entry's (%s)" % (got64,))
for name in os.listdir(gate._path("running")):
    gate._retried(os.remove, gate._path("running", name))
for name in os.listdir(gate._path("queue")):
    gate._retried(os.remove, gate._path("queue", name))
gate._write(gate._path("running", "perf-x-suite_remote-%d.json" % os.getpid()), entry64("perf-x", 47, lock_wait=True))
lock_was64 = gate.LAND_LOCK
gate.LAND_LOCK = lock64
mem64 = gate._memory
gate._memory = lambda: (30.0, 40.0)
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.lock_turn("perf-x", lock64, True)
check((gate._read(os.path.join(lock64 + ".waiters", "perf-x.json")) or {}).get("gate") == gate.GATE_REVISION,
    "lock_turn writes the revision that judged it in its waiter record")
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.status()
line64 = [each for each in said.getvalue().splitlines() if each.startswith("older room check")]
check(line64 == ["older room check: 0 of 1 landing takes (394 amended (64))"],
    "status, its one waiter on this code: a count of none, no names (%s)" % line64)
gate._write(os.path.join(lock64 + ".waiters", "perf-x.json"), {"since": time.time() - 60, "last": time.time()})
said = io.StringIO()
with contextlib.redirect_stdout(said):
    gate.status()
line64 = [each for each in said.getvalue().splitlines() if each.startswith("older room check")]
check(len(line64) == 1 and line64[0].startswith("older room check: 1 of 1 landing takes (394 amended (64)): perf-x (revision 47) judge")
    and "the free-lock rule stays until none" in line64[0], "a waiter record older code wrote (no revision): named by its entry's (%s)" % line64)
gate.LAND_LOCK = lock_was64
gate._memory = mem64
for name in os.listdir(gate._path("running")):
    gate._retried(os.remove, gate._path("running", name))
shutil.rmtree(os.path.dirname(lock64), ignore_errors=True)

print("== a scene on saturn: scene_remote (978) ==")
check(gate.KINDS["scene_remote"]["ram_gb"] == 0.3 and gate.KINDS["scene_remote"].get("uncounted") and gate.KINDS["scene_remote"].get("remote")
    and gate.KINDS["scene_remote"].get("fixed_limit") and gate.KINDS["scene_remote"].get("remote_of") == "scene",
    "its row: 0.3 GB, uncounted, remote (no hung check), a fixed limit, asked as scene")
check(gate.GATE_REVISION >= 50, "the revision raised with it (older code counts it as a local job)")
for verb in ("run", "take", "attach"):
    args = [verb, "perf", "scene_remote"] + (["--", sys.executable, "-c", "pass"] if verb == "run" else ["--pid", "1"])
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        code = gate.main(args)
    check(code == 2 and "never by name" in said.getvalue(), "%s scene_remote by name: refused (%d)" % (verb, code))
check(gate.SATURN_JOBS_TREES == ("*",), "switched on for every tree (Jeff's pick 2 = A; the one line)")
check(gate.HERE_SCENES == ("tests/sound_kit_test.tscn",), "sound_kit_test needs this PC's sound takes: always here")
scene_cmd = gate.RUN_SH + ["tests/a_test.tscn"]
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = ""
why = []
check(gate.scene_on_saturn("perf-a", scene_cmd, why) is None and why == ["the tree is not named for saturn"], "no tree named: here, said (%s)" % why)
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = "perf-a,perf-b"
check(gate.scene_on_saturn("perf-a", scene_cmd) == ["tests/a_test.tscn"], "a tree named: its scenes")
check(gate.scene_on_saturn("perf-c", scene_cmd) is None, "another tree: here")
check(gate.scene_on_saturn("perf-a", gate.RUN_SH + ["--serial", "tests/a_test.tscn", "tests/b_test.tscn"])
    == ["--serial", "tests/a_test.tscn", "tests/b_test.tscn"], "--serial with scenes: sent as they are")
for bad, what in ((gate.RUN_SH + ["--serial"], "--serial alone"), (gate.RUN_SH, "no scene (the whole suite)"),
        (gate.RUN_SH + ["tests/../a_test.tscn"], "a path out of tests/"), (gate.RUN_SH + ["tests/a_test.tscn", "--x"], "an option of its own"),
        ([sys.executable, "-c", "pass"], "not run.sh")):
    check(gate.scene_on_saturn("perf-a", bad) is None, "%s: here" % what)
for name in ("LAND_LOCAL", "PSYKINETIC_LOCAL"):
    os.environ[name] = "1"
    why = []
    check(gate.scene_on_saturn("perf-a", scene_cmd, why) is None and why == ["%s is set" % name], "%s set: here, said (%s)" % (name, why))
    os.environ.pop(name)
why = []
check(gate.scene_on_saturn("perf-a", gate.RUN_SH + ["tests/a_test.tscn", "tests/sound_kit_test.tscn"], why) is None
    and why == ["tests/sound_kit_test.tscn needs this PC"], "a run naming sound_kit_test: here, said (%s)" % why)
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = "*"
check(gate.scene_on_saturn("anyone", scene_cmd) == ["tests/a_test.tscn"], "\"*\": every tree")
os.environ["HEAVY_JOBS_DIR"] = gate.REAL_STATE_DIR
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = "nobody"
check(gate.saturn_jobs_allowed("anyone") == ("*" in gate.SATURN_JOBS_TREES), "a test's trees ignored with the real state folder: the real line read")
os.environ["HEAVY_JOBS_DIR"] = STATE
os.environ["HEAVY_JOB_TEST_SATURN_TREES"] = "perf-a"

asked_jobs = os.path.join(STATE, "asked_jobs.txt")


def asks():
    try:
        with open(asked_jobs) as handle:
            return len(handle.read())
    except OSError:
        return 0


def jobs_probe(code, sleep=0):
    return [sys.executable, "-c", "import sys, time; open(%r, 'a').write('x'); time.sleep(%r); sys.exit(%d)" % (asked_jobs, sleep, code)]


saved_jobs = (gate.JOBS_PROBE, gate.JOBS_PROBE_SECONDS, gate.REMOTE_JOBS, gate.RUN_SH, gate._memory)
gate._memory = lambda: (60.0, 80.0)
t0 = time.time()
gate.JOBS_PROBE = jobs_probe(0)
check(gate.saturn_jobs_answer(t0) is True and asks() == 1, "answers: yes, asked once")
check(gate.saturn_jobs_answer(t0 + 59) is True and asks() == 1, "its yes kept a minute: not asked again")
gate.JOBS_PROBE = jobs_probe(8)
check(gate.saturn_jobs_answer(t0 + 61) is False and asks() == 2, "a minute on: asked again, no answer")
gate.JOBS_PROBE = jobs_probe(0)
check(gate.saturn_jobs_answer(t0 + 61 + 299) is False and asks() == 2, "its no kept five minutes: not asked, still no")
check(gate.saturn_jobs_answer(t0 + 61 + 301) is True and asks() == 3, "five minutes on: asked again")
gate.JOBS_PROBE, gate.JOBS_PROBE_SECONDS = jobs_probe(0, sleep=5), 1.0
started = time.time()
check(gate.saturn_jobs_answer(t0 + 61 + 301 + 61) is False and time.time() - started < 4.5, "a probe that hangs: no, at its bound")
gate.JOBS_PROBE_SECONDS = saved_jobs[1]

# The run: a stand-in for tools/remote_jobs.sh (its argv, its kind and its exit) and for run.sh here.
said_remote = os.path.join(STATE, "remote.txt")
said_local = os.path.join(STATE, "local.txt")
remote_exit = os.path.join(STATE, "remote_exit.txt")
gate.REMOTE_JOBS = [sys.executable, "-c", "import json, os, sys; json.dump([sys.argv[1:], os.environ.get(%r)], open(%r, 'w'));"
    " sys.exit(int(open(%r).read()))" % (gate.KIND_ENV, said_remote, remote_exit)]
gate.RUN_SH = [sys.executable, "-c", "import json, os, sys; json.dump([sys.argv[1:], os.environ.get(%r)], open(%r, 'w'))" % (
    gate.KIND_ENV, said_local)]
gate.JOBS_PROBE = jobs_probe(0)


def scene_run(tree, code, expect=None):
    for each in (said_remote, said_local, gate._path("saturn_jobs.json")):
        if os.path.exists(each):
            os.remove(each)
    with open(remote_exit, "w") as handle:
        handle.write(str(code))
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run(tree, "scene", gate.RUN_SH + ["tests/a_test.tscn", "tests/b_test.tscn"], expect)
    remote = json.load(open(said_remote)) if os.path.exists(said_remote) else None
    local = json.load(open(said_local)) if os.path.exists(said_local) else None
    return got, remote, local, said.getvalue()


got, remote, local, said = scene_run("perf-a", 0)
check(got == 0 and remote == [["--tree", "perf-a", "--limit", "1200", "--", "tests/a_test.tscn", "tests/b_test.tscn"], "scene_remote"]
    and local is None and "on saturn (scene_remote, 978)" in said,
    "a pass on saturn: its scenes, a 20-minute limit, as scene_remote; none here (%s %s)" % (got, remote))
got, remote, local, said = scene_run("perf-a", 1)
check(got == 1 and local is None, "a fail on saturn is the run's fail: never a quiet rerun here (%s)" % got)
got, remote, local, said = scene_run("perf-a", 0, expect=5)
check(got == 0 and remote is not None and remote[0][3] == "300", "--expect 5: saturn's limit 300 s (%s)" % (remote,))
got, remote, local, said = scene_run("perf-a", 7)
check(got == 0 and local == [["tests/a_test.tscn", "tests/b_test.tscn"], "scene"] and "scene here (saturn's run gave exit 7)" in said
    and (gate._read(gate._path("saturn_jobs.json")) or {}).get("answer") == "yes",
    "exit 7: run here as a scene, saturn still kept as answering (%s %s)" % (got, local))
got, remote, local, said = scene_run("perf-a", 8)
check(got == 0 and local is not None and (gate._read(gate._path("saturn_jobs.json")) or {}).get("answer") == "no",
    "exit 8: run here, saturn's no kept")
before = asks()
with open(remote_exit, "w") as handle:
    handle.write("0")
os.remove(said_local)
os.remove(said_remote)
said = io.StringIO()
with contextlib.redirect_stderr(said):
    got = gate.run("perf-a", "scene", gate.RUN_SH + ["tests/a_test.tscn"])
check(got == 0 and asks() == before and os.path.exists(said_local) and not os.path.exists(said_remote)
    and "perf-a scene here (saturn does not answer)" in said.getvalue(),
    "within the kept no: here at once, saturn not asked, the line saying so")
gate.JOBS_PROBE = jobs_probe(8)
got, remote, local, said = scene_run("perf-a", 0)
check(got == 0 and remote is None and local == [["tests/a_test.tscn", "tests/b_test.tscn"], "scene"]
    and "perf-a scene here (saturn does not answer)" in said,
    "saturn not answering: the local gated scene, its line naming the path (%s)" % said.strip())
gate.JOBS_PROBE = jobs_probe(0)
got, remote, local, said = scene_run("perf-c", 0)
check(got == 0 and remote is None and local is not None and "perf-c scene here (the tree is not named for saturn)" in said,
    "a tree not named: here, said")
check(gate.take("perf-a", "scene", os.getpid()) == 0, "perf-a takes its own scene (take/release form)")
before = asks()
got, remote, local, said = scene_run("perf-a", 0)
check(got == 0 and remote is None and local is not None and asks() == before and "inside this tree's take" in said,
    "a tree holding its own scene take runs in it, here; saturn not asked (%s %s)" % (got, remote))
gate.release("perf-a", "scene")
with open(gate._path("heavy_jobs.log")) as handle:
    jobs_log = handle.read()
check("	here	perf-a	scene	" in jobs_log and "	perf-a	scene_remote	" in jobs_log, "the gate's log names the scene_remote runs and the falls back here")

print("== a load check and an import on saturn (978 amended (3), TASK 29 L2) ==")
for name in ("load_check_remote", "import_remote"):
    row = gate.KINDS[name]
    check(row.get("remote") and row.get("uncounted") and row.get("fixed_limit") and row["max_running"] == 4
        and name in gate.PAST_QUEUE_KINDS and gate.PAST_QUEUE_SINCE.get(name) == 52,
        "%s: a light remote row, four at once (TASK 109 3b), past the queue from gate 52" % name)
# TASK 109 3b: the code sets their cap over a kinds.json holding the old one (every run writes its row back).
saved_kinds = gate._read(gate._path("kinds.json"))
table = gate.kinds()
table["load_check_remote"] = dict(table["load_check_remote"], max_running=1)
table["scene"] = dict(table["scene"], max_running=3)
gate._write_kinds(table)
check(gate.kinds()["load_check_remote"]["max_running"] == 4 and gate.kinds()["scene"]["max_running"] == 3,
    "kinds.json's max_running 1 for load_check_remote: the code's 4 holds; another kind's edit in kinds.json still tunes it")
if saved_kinds is None:
    os.remove(gate._path("kinds.json"))
else:
    gate._write_kinds(saved_kinds)
lcr = dict(gate.KINDS["load_check_remote"], kind="load_check_remote")
busy = [dict(running(1, 1), kind="suite_remote"), dict(running(1, 1), kind="scene"), dict(running(1, 1), kind="scene")]
check(gate.jumps(lcr, [dict(gate.KINDS["godot_export"], kind="godot_export", ram_gb=1.5, commit_gb=1.5)],
    busy + [dict(running(0.3, 0.1), kind="load_check_remote")] * 3, 40.0, 40.0)[0],
    "three load_check_remote running (waiting in saturn's queue): a fourth goes past the queue")
ok_lcr, _, why_lcr = gate.jumps(lcr, [], busy + [dict(running(0.3, 0.1), kind="load_check_remote")] * 4, 40.0, 40.0)
check(not ok_lcr and "4 past the queue at a time" in why_lcr, "four running: a fifth waits (%s)" % why_lcr)
ok_lcr, _, why_lcr = gate.jumps(dict(gate.KINDS["load_check"], kind="load_check"), [], [dict(running(0.5, 0.1), kind="load_check")], 40.0, 40.0)
check(not ok_lcr and "one past the queue at a time" in why_lcr, "a local load_check still one at a time (%s)" % why_lcr)
# TASK 109 3c: a remote row's status line is its saturn queue line, never HUNG?.
said_pid = 424242
os.makedirs(os.path.dirname(gate.remote_said_path(said_pid)), exist_ok=True)
check(gate.remote_said({"pid": said_pid}).startswith("on saturn (no line of its back here"), "no said file: on saturn, no sign of a hang")
for lines, want in ((["remote_jobs: perf's load check on saturn: HEAD abc", "remote: perf's job waits: behind shot's job"],
        "waiting on saturn's queue: behind shot's job"),
        (["remote: perf's job waits: behind shot's job", "remote: perf's job still waits (5 min of 15): 2 jobs run, 2 at most"],
        "waiting on saturn's queue: 2 jobs run, 2 at most"),
        (["remote: perf's job waits: behind shot's job", "remote: perf's job admitted after 40s", "LOAD res://a.gd ok"],
        "on saturn: admitted, running there"),
        (["remote_jobs: perf's load check on saturn: HEAD abc"], "on saturn: sent, no wait in its queue said")):
    with open(gate.remote_said_path(said_pid), "w") as handle:
        handle.write("\n".join(lines) + "\n")
    check(gate.remote_said({"pid": said_pid}) == want, "status of a remote row: %s" % want)
os.remove(gate.remote_said_path(said_pid))
check(gate.KINDS["load_check_remote"]["remote_of"] == "load_check" and gate.KINDS["import_remote"]["remote_of"] == "godot_import",
    "each asked as its local kind, never by name")
check(gate.GATE_REVISION >= 52, "GATE_REVISION 52 or later")
lc_cmd = ["/usr/bin/timeout", "240", "godot", "--headless", "--audio-driver", "Dummy", "--path", ".", "--log-file", "C:/t/godot.log",
    "--script", "res://tools/load_check.gd", "--", "res://scripts/a.gd", "res://net/b.gd"]
check(gate.load_check_on_saturn("perf-a", lc_cmd) == ["res://scripts/a.gd", "res://net/b.gd"], "load_check.sh's run: its scripts")
for bad, what in ((lc_cmd[:-2] + ["res://../a.gd"], "a path out of the checkout"), (lc_cmd[:12] + ["res://scripts/a.gd"], "no -- before the scripts"),
        (lc_cmd[:13], "no script"), (lc_cmd[:-2] + ["res://scripts/a.tscn"], "not a .gd"), (lc_cmd[2:3] + ["--headless"], "not load_check.gd"),
        (["/usr/bin/timeout", "--kill-after=5", "240"] + lc_cmd[2:], "a timeout of options")):
    check(gate.load_check_on_saturn("perf-a", bad) is None, "load_check: %s: here" % what)
check(gate.import_on_saturn("perf-a", ["godot", "--headless", "--path", ".", "--import"]), "CLAUDE.md's import: saturn's")
check(gate.import_on_saturn("perf-a", ["/usr/bin/timeout", "900", "godot", "--headless", "--audio-driver", "Dummy", "--path", ".", "--import"]),
    "the land script's import: saturn's")
for bad, what in ((["godot", "--headless", "--path", ".", "--import", "--quit"], "a flag of its own"),
        (["godot", "--headless", "--path", "C:/x", "--import"], "another folder"), (["godot", "--headless", "--path", "."], "no --import"),
        (["godot", "--headless", "--import", "."], "no --path ."), (["godot"], "Godot alone")):
    check(not gate.import_on_saturn("perf-a", bad), "import: %s: here" % what)
for name in ("LAND_LOCAL", "PSYKINETIC_LOCAL"):
    os.environ[name] = "1"
    why, why2 = [], []
    check(gate.load_check_on_saturn("perf-a", lc_cmd, why) is None and why == ["%s is set" % name]
        and not gate.import_on_saturn("perf-a", ["godot", "--path", ".", "--import"], why2) and why2 == ["%s is set" % name],
        "%s set: both here, said" % name)
    os.environ.pop(name)
why = []
check(gate.load_check_on_saturn("perf-c", lc_cmd, why) is None and why == ["the tree is not named for saturn"], "a tree not named: here, said")

saved_tools = (gate.REMOTE_LOAD_CHECK, gate.REMOTE_IMPORT, gate.IMPORT_FLAGS)
gate.REMOTE_LOAD_CHECK = gate.REMOTE_JOBS
gate.REMOTE_IMPORT = gate.REMOTE_JOBS
stub = os.path.join(STATE, "stub_godot.py")
with open(stub, "w") as handle:
    handle.write("import json, os, sys\njson.dump([sys.argv[1:], os.environ.get(%r)], open(%r, 'w'))\n" % (gate.KIND_ENV, said_local))
gate.IMPORT_FLAGS = saved_tools[2] + (stub,)


def tool_run(tree, kind, command, code):
    for each in (said_remote, said_local, gate._path("saturn_jobs.json")):
        if os.path.exists(each):
            os.remove(each)
    with open(remote_exit, "w") as handle:
        handle.write(str(code))
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run(tree, kind, command)
    remote = json.load(open(said_remote)) if os.path.exists(said_remote) else None
    local = json.load(open(said_local)) if os.path.exists(said_local) else None
    return got, remote, local, said.getvalue()


lc_stub = [sys.executable, stub, "--script", "res://tools/load_check.gd", "--", "res://scripts/a.gd"]
got, remote, local, said = tool_run("perf-a", "load_check", lc_stub, 0)
check(got == 0 and remote == [["--tree", "perf-a", "--limit", "900", "--", "res://scripts/a.gd"], "load_check_remote"] and local is None
    and "perf-a load_check on saturn (load_check_remote, 978)" in said,
    "a load check on saturn: its scripts, 900 s there, as load_check_remote; none here (%s %s)" % (got, remote))
got, remote, local, said = tool_run("perf-a", "load_check", lc_stub, 1)
check(got == 1 and local is None, "its fail is the check's: never rerun here (%s)" % got)
got, remote, local, said = tool_run("perf-a", "load_check", lc_stub, 7)
check(got == 0 and local is not None and local[1] == "load_check" and "perf-a load_check here (saturn's run gave exit 7)" in said,
    "exit 7: the load check here, as load_check (%s)" % (local,))
imp_stub = [sys.executable, stub, "--headless", "--path", ".", "--import"]
got, remote, local, said = tool_run("perf-a", "godot_import", imp_stub, 0)
check(got == 0 and remote == [["--tree", "perf-a", "--limit", "900", "--"], "import_remote"] and local is None
    and "perf-a godot_import on saturn (import_remote, 978)" in said,
    "an import on saturn, as import_remote; none here (%s %s)" % (got, remote))
got, remote, local, said = tool_run("perf-a", "godot_import", imp_stub, 1)
check(got == 1 and local is None, "an import that fails there (or its files refused here): its fail, never rerun here (%s)" % got)
got, remote, local, said = tool_run("perf-a", "godot_import", imp_stub, 8)
check(got == 0 and local is not None and local[1] == "godot_import" and (gate._read(gate._path("saturn_jobs.json")) or {}).get("answer") == "no",
    "exit 8: the import here, saturn's no kept (%s)" % (local,))
got, remote, local, said = tool_run("perf-c", "godot_import", imp_stub, 0)
check(got == 0 and remote is None and local is not None and "perf-c godot_import here (the tree is not named for saturn)" in said,
    "a tree not named: its import here, said")

print("== saturn's quiet window: scenes, imports, load checks (394 amended (73)) ==")
os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "02:30"
got, remote, local, said = tool_run("perf-a", "load_check", lc_stub, 0)
check(got == 0 and remote is None and local is not None and local[1] == "load_check"
    and "load_check here (saturn's quiet window 02:05-03:05" in said and "not a fault" in said,
    "inside the window a load check runs here at once, the line saying why (%s %s)" % (got, local))
saved_look, gate.QUIET_LOOK_SECONDS = gate.QUIET_LOOK_SECONDS, 0.2
for what, call in (("a scene", lambda: scene_run("perf-a", 0)), ("an import", lambda: tool_run("perf-a", "godot_import", imp_stub, 0))):
    os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "02:30"
    for each in (said_remote, said_local):
        if os.path.exists(each):
            os.remove(each)
    out = []
    waiting = threading.Thread(target=lambda: out.append(call()), daemon=True)
    waiting.start()
    time.sleep(1.5)
    held = waiting.is_alive() and not os.path.exists(said_remote) and not os.path.exists(said_local)
    os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "03:05"
    waiting.join(30)
    got, remote, local, said = out[0] if out else (None, None, None, "")
    check(held and got == 0 and remote is not None and local is None and "waits: saturn's quiet window 02:05-03:05" in said
        and "quiet window over" in said,
        "%s waits inside the window, nothing run anywhere, then goes to saturn at 03:05 (%s %s)" % (what, got, remote))
gate.QUIET_LOOK_SECONDS = saved_look
os.environ.pop("HEAVY_JOB_TEST_QUIET_NOW", None)

print("== the guard: an import on saturn leaves this checkout's .godot stale (978 amended (3)) ==")
checkout = os.path.join(STATE, "checkout")
os.makedirs(os.path.join(checkout, ".godot", "editor"), exist_ok=True)
os.environ["HEAVY_JOB_TEST_CHECKOUT"] = checkout
mark = os.path.join(checkout, gate.SATURN_IMPORT_MARK)
cache = os.path.join(checkout, ".godot", "editor", "filesystem_cache10")
check(gate.saturn_import_mark() is None, "no mark: none")
with open(mark, "w") as handle:
    handle.write("treeabc shadef 2026-12-08T22:30:00\n")
check(gate.saturn_import_mark() == "treeabc shadef 2026-12-08T22:30:00", "a mark and no filesystem cache: it stands")
with open(cache, "w") as handle:
    handle.write("x")
os.utime(mark, (time.time() - 60, time.time() - 60))
check(gate.saturn_import_mark() is None, "an import here since (the filesystem cache newer): void, with nothing cleared")
os.utime(cache, (time.time() - 120, time.time() - 120))
check(gate.saturn_import_mark() is not None, "the cache older than the mark: it stands")
for kind in ("godot_import", "scene_remote", "load_check_remote", "import_remote", "suite_remote", "trellis_mesh"):
    check(gate.import_here_first("perf-a", kind) == 0 and os.path.exists(mark), "%s: nothing here reads .godot, not held" % kind)
saved_godot = os.environ.pop("GODOT_PATH", None)
said = io.StringIO()
with contextlib.redirect_stderr(said):
    got = gate.import_here_first("perf-a", "scene")
check(got == 2 and "last imported on saturn (treeabc" in said.getvalue() and "import here first: PSYKINETIC_LOCAL=1 sh tools/heavy_job.sh run perf-a godot_import" in said.getvalue(),
    "no GODOT_PATH: not run, the hand import named (%s)" % got)
said = io.StringIO()
with contextlib.redirect_stderr(said):
    got = gate.import_here_first("perf-a", "scene", no_queue=True)
check(got == 0 and "the land lock is held" in said.getvalue() and os.path.exists(mark), "under the land lock: it runs on it, said, nothing queued")
os.environ["GODOT_PATH"] = sys.executable  # "python --headless ...": an import that fails.
said = io.StringIO()
with contextlib.redirect_stderr(said):
    got = gate.import_here_first("perf-a", "scene")
check(got != 0 and "the import here gave exit" in said.getvalue() and os.path.exists(mark), "an import here that fails: not run, the mark kept (%s)" % got)
truth = shutil.which("true") or (os.path.exists("C:/Program Files/Git/usr/bin/true.exe") and "C:/Program Files/Git/usr/bin/true.exe")
if truth:
    os.environ["GODOT_PATH"] = truth
    os.environ["PSYKINETIC_LOCAL"] = "outer"
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run("perf-c", "scene", [sys.executable, "-c", "pass"])
    with open(gate._path("heavy_jobs.log")) as handle:
        jobs_log = handle.read()
    check(got == 0 and "importing here first (godot_import, here)" in said.getvalue() and "\tperf-c\tgodot_import\t" in jobs_log
        and not os.path.exists(mark) and os.environ.get("PSYKINETIC_LOCAL") == "outer",
        "a scene here on a marked checkout: the import here first through the gate, the mark gone, then the scene (%s)" % got)
    os.environ.pop("PSYKINETIC_LOCAL")
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run("perf-c", "scene", [sys.executable, "-c", "pass"])
    check(got == 0 and "importing here first" not in said.getvalue(), "unmarked: the scene alone")
else:
    check(1, "no true.exe to stand in for Godot")
# The coordinator's TASK 109 (3): a stand-in Godot (no real one, TASK 95) whose import crashes at its
# end as Windows says it (0xC0000005: exit 5 to a shell), once, or every time.
if os.name == "nt":
    fake_dir = os.path.join(STATE, "fake_godot")
    os.makedirs(fake_dir, exist_ok=True)
    crashed_once = os.path.join(fake_dir, "crashed")
    fakes = {"once": "@echo off\r\nif exist \"%s\" exit /b 0\r\necho x> \"%s\"\r\nexit /b -1073741819\r\n" % (crashed_once, crashed_once),
        "always": "@echo off\r\nexit /b -1073741819\r\n"}
    for each, text in fakes.items():
        with open(os.path.join(fake_dir, each + ".cmd"), "w", newline="") as handle:
            handle.write(text)
    with open(mark, "w") as handle:
        handle.write("treeabc shadef 2026-12-20T17:00:00\n")
    os.environ["GODOT_PATH"] = os.path.join(fake_dir, "once.cmd")
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run("perf-c", "scene", [sys.executable, "-c", "pass"])
    with open(gate._path("heavy_jobs.log")) as handle:
        jobs_log = handle.read()
    check(got == 0 and "the import here crashed at its end (exit 3221225477): once more, the second decides" in said.getvalue()
        and "the command crashed at its end (exit 3221225477, 5 to a shell); not stopped by the gate" in said.getvalue()
        and "an import's second run decides" in said.getvalue() and os.path.exists(crashed_once) and not os.path.exists(mark),
        "an import here that crashes at its end: once more, the second's 0 decides, the mark gone, the scene run (%s)" % got)
    check("\tdone\tperf-c\tgodot_import\texit 3221225477 (crashed at its end), " in jobs_log
        and "\tstale\tperf-c\tscene\tthe import here crashed at its end (exit 3221225477): once more" in jobs_log,
        "heavy_jobs.log: the done line says it crashed at its end, and the second import is logged")
    with open(mark, "w") as handle:
        handle.write("treeabc shadef 2026-12-20T17:01:00\n")
    os.environ["GODOT_PATH"] = os.path.join(fake_dir, "always.cmd")
    said = io.StringIO()
    with contextlib.redirect_stderr(said):
        got = gate.run("perf-c", "scene", [sys.executable, "-c", "pass"])
    check(got == 5 and said.getvalue().count("once more, the second decides") == 1 and "the import here gave exit 5: not run" in said.getvalue()
        and os.path.exists(mark), "an import that crashes twice: the scene not run, the mark kept, no third import (%s)" % got)
    os.remove(mark)
else:
    check(1, "the crash at an import's end is Windows' (0xC0000005): rows run on Windows")
if saved_godot is None:
    os.environ.pop("GODOT_PATH", None)
else:
    os.environ["GODOT_PATH"] = saved_godot
os.environ["HEAVY_JOB_TEST_CHECKOUT"] = UNMARKED  # TASK 95: back to the test's own, never this checkout.
(gate.REMOTE_LOAD_CHECK, gate.REMOTE_IMPORT, gate.IMPORT_FLAGS) = saved_tools
(gate.JOBS_PROBE, gate.JOBS_PROBE_SECONDS, gate.REMOTE_JOBS, gate.RUN_SH, gate._memory) = saved_jobs
os.environ.pop("HEAVY_JOB_TEST_SATURN_TREES", None)
for name in os.listdir(gate._path("running")):
    gate._retried(os.remove, gate._path("running", name))

print("== a landing wholly on saturn: suite_saturn (TASK 29, 878 amended (5)) ==")
saturn_row = gate.KINDS["suite_saturn"]
check(saturn_row["ram_gb"] == 0.5 and saturn_row["commit_gb"] == 0.5 and saturn_row.get("uncounted") and saturn_row.get("remote")
    and saturn_row.get("fixed_limit") and saturn_row["max_minutes"] == 60 and saturn_row["excludes"] == ["bench"] and saturn_row["max_running"] == 1,
    "its row: 0.5 GB (the tool tests' own, measured), uncounted, remote, a fixed 60-minute limit, never beside a bench")
check(gate.landing_kind("suite_saturn") and gate.waits_on_lock({"kind": "suite_saturn"}) and "suite_saturn" in gate.FROZEN_PASSED_KINDS,
    "a landing's kind: land_lock.sh beats it, it waits on the land lock held, a freeze passes it as suite_remote")
check("suite_saturn" in gate.KINDS["bench"]["excludes"], "a bench never beside it")
check(gate.GATE_REVISION >= 51, "the revision raised with it (older code would not know it waits on the land lock)")

print("== saturn's quiet window (394 amended (73)) ==")
check(gate.SATURN_QUIET == "02:05 03:05" and gate.quiet_window() == (125, 185), "its one line: 02:05 to 03:05, every kind")
check(gate.quiet_now("perf", 124) == "" and gate.quiet_now("perf", 185) == "" and "02:05-03:05" in gate.quiet_now("perf", 125)
    and "not a fault" in gate.quiet_now("perf", 184) and "Jeff's UPS" in gate.quiet_now("perf", 150),
    "inside from 02:05 to 03:04, its line says why and that it is not a fault; 02:04 and 03:05 outside")
os.environ["HEAVY_JOB_TEST_QUIET"] = "23:30 00:30"
check(gate.quiet_now("perf", 23 * 60 + 45) and gate.quiet_now("perf", 10) and not gate.quiet_now("perf", 31)
    and not gate.quiet_now("perf", 23 * 60 + 29), "a window over midnight: inside either side of it")
os.environ.pop("HEAVY_JOB_TEST_QUIET", None)
said = io.StringIO()
with contextlib.redirect_stdout(said):
    window = gate.main(["quiet", "--window"])
check(window == 0 and said.getvalue().strip() == "0205 0305", "quiet --window: HHMM HHMM, for saturn's own script (%s)" % said.getvalue().strip())
os.environ["PSYKINETIC_QUIET_PASS"] = "cut:Jeff"
check(gate.quiet_now("psykinetic-release", 150) == "" and gate.quiet_now("perf", 150) != "",
    "PSYKINETIC_QUIET_PASS=cut:<word> passes release's take alone")
def passes_logged():
    with open(gate._path("heavy_jobs.log")) as handle:
        return [line for line in handle if "\tquiet_pass\tpsykinetic-release\t" in line]
before = passes_logged()
gate.quiet_now("psykinetic-release", 151)
check(before and all("on Jeff's word" in line for line in before) and len(passes_logged()) == len(before),
    "the pass is logged with whose word it rode on, once a run (%s)" % (before[-1:],))
os.environ["PSYKINETIC_QUIET_PASS"] = "cut"
check(gate.quiet_now("psykinetic-release", 150) != "", "a pass that names no word passes nothing")
os.environ["PSYKINETIC_QUIET_PASS"] = "cut:"
check(gate.quiet_now("psykinetic-release", 150) != "", "nor an empty word")
os.environ.pop("PSYKINETIC_QUIET_PASS", None)
os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "02:30"
said = io.StringIO()
with contextlib.redirect_stdout(said):
    inside = gate.main(["quiet", "perf"])
os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "03:05"
check(inside == 0 and "02:05-03:05" in said.getvalue() and gate.main(["quiet", "perf"]) == 1, "quiet <tree>: exit 0 with its line inside, 1 outside")

# A landing's take waits in the queue inside the window, holding nothing, and starts at its end.
for name in os.listdir(gate._path("running")):
    gate._retried(os.remove, gate._path("running", name))
saved_poll, saved_memory = gate.POLL_SECONDS, gate._memory
gate.POLL_SECONDS, gate._memory = 0.1, (lambda: (60.0, 80.0))
os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "02:30"
lander = threading.Thread(target=lambda: gate.take("perf-q", "suite_saturn", os.getpid()), daemon=True)
lander.start()
time.sleep(2.0)
held = lander.is_alive() and not any(each["tree"] == "perf-q" for each in gate._entries("running")) and any(
    each["tree"] == "perf-q" for each in gate._entries("queue"))
os.environ["HEAVY_JOB_TEST_QUIET_NOW"] = "03:05"
lander.join(30)
check(held and not lander.is_alive() and any(each["tree"] == "perf-q" for each in gate._entries("running")),
    "a landing's take (suite_saturn) waits queued inside the window, running nothing, and starts at 03:05")
gate.release("perf-q", "suite_saturn")
gate.POLL_SECONDS, gate._memory = saved_poll, saved_memory
os.environ.pop("HEAVY_JOB_TEST_QUIET_NOW", None)

shutil.rmtree(STATE, ignore_errors=True)
print("\nRESULT: %s" % ("PASS" if failed == 0 else "FAIL (%d failed)" % failed))
sys.exit(1 if failed else 0)
