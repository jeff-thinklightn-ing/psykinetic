#!/usr/bin/env python3
"""The resource gate for heavy jobs (decision 394, Jeff's rule): before a
session starts a heavy job (mesh or image generation, a test suite, a bench,
a Godot import or export) it asks this gate, shared by every tree and
art-gen, which lets it start only when there is room:

  * free RAM, less what running jobs have yet to take of their estimates,
    at least the job's estimate plus MARGIN_GB (8: the machine keeps 8 GB
    free);
  * free commit (what Windows can still promise, RAM and pagefile, before
    allocations fail), less the same, at least the estimate plus
    COMMIT_MARGIN_GB;
  * for a GPU kind, free GPU memory (nvidia-smi) at least its GPU estimate;
  * fewer than MAX_RUNNING heavy jobs running (one godot_import not counted:
    394 amended (22)), never two GPU jobs, and no
    more of a kind than its max_running (suite 1: a suite runs its scenes
    in parallel and fills the CPU, and two together took ten times as long
    each; bench 1, as the bench lock);
  * none of the kinds it excludes running: a bench and a suite never run
    together (a bench's timings beside a suite are the suite's, not the
    build's: one build measured 20 to 42 ms a frame by what ran beside it),
    nor a bench and a soak; a soak (sim steps counted, no timings: town_soak,
    town_balance) runs beside a suite, below normal priority, one at a time
    (394 amended (8): economy's 150-minute soak as a bench held five
    landings and a cut); a scene (one test scene run alone, a session
    checking its change) runs beside a suite too, below normal priority, two
    at most, never beside a bench (394 amended (17): solo scene runs outside
    the gate took a landing's CPU, and three landings' net_test timing
    checks failed one night, each passing again on a retry).

An entry names its processes by id and start time (pid_since, waiter_since,
adopted_since): one whose id now belongs to another process, or queued
before the machine last started, is stale and dropped (394 amended (8)).

Otherwise it waits in a queue, first come first served: only the job at
its head may start, so a big job is not starved by small ones; except that
a job may go past those before it that wait only on their own kind (a
suite behind a suite: may_pass), when it is of another kind, or that are
held only by such rows before them (394 amended (21)). A job run
through `run` is watched: if free RAM falls under the margin while it runs
and it is the newest job running, its own wrapper stops its own child (no
one else's process: never kill by name, never another session's) and puts
it back in the queue, MAX_RESTARTS times at most. Each kind's estimate is
updated from the most `run` sees the whole process tree hold at once (394
amended (27); RAM_MEASURE), rising at once and falling slowly. A `run` by a tree that already
holds a take of the kind (land.sh under its landing's take), or whose
take's holder is this run's own ancestor process whatever the tree's name
(394 amended (11): maps landed from a side worktree, wt-umbrage, under a
take as "maps", and land.sh, named for its folder, queued behind its own
take 29.6 minutes holding the land lock), adopts the take instead of
queueing: it measures the take's entry, so what it is owed
shrinks as it really uses memory, and it is never stopped (its landing
holds the land lock, which must never wait on the gate). A run gives its
command HEAVY_JOB_HELD (its entry's name): a run, take or release started
under it (frame_budget.ps1 inside a gated bench script) neither queues nor
releases, since the outer run holds the room and measures its whole tree;
before this, such a run queued behind its own parent forever.

A run has a time limit (limit_seconds): its --expect minutes, else
OVERRUN_FACTOR times the median of its kind's last RUN_HISTORY clean runs
(never under OVERRUN_FLOOR_SECONDS), else its kind's max_minutes. Past it,
or using under HUNG_CPU of a core for HUNG_SECONDS (kinds off the GPU), its
own wrapper stops it, logs "overrun" or "hung" and exits 5, not queued
again: a bench stuck on a parse error, or crawling, held the one bench
slot 10 h on 2026-10-17 and 7.6 h on 2026-10-18 with landings behind it.
A soak meant to run for hours says so with --expect; the soak kind's limit
is its max_minutes (180) whatever its runs took (fixed_limit).

A suite out of reach (memory held outside the gate) at its turn (394
amended (27); for LEAN_AFTER_SECONDS, a kind not lean_first) runs lean (394 amended (9), (10), (12)): land.sh reads HEAVY_JOB_KIND,
suite_lean3, and runs fewer scenes at once and its other parts (net_test,
state_test, server_boot_test) after the suite, not beside it, net_test's
groups one after another; under suite_lean3's own estimate, when that one
is in reach. It is still a suite in running/ (its caps and exclusions, and
an older heavy_job.py's, hold), marked "estimate": suite_lean3, whose row
its peak and time update. Each new lean shape takes a new name, so it
starts from a seed: suite_lean (fewer scenes alone) recorded 13.8 GB,
suite_lean2 (the parts after the suite) 11.8. Maps' suite
waited 23 minutes at 18 GB free for 14.6 + 8 on 2026-10-24, about twenty
sessions, a browser and Jeff's Ableton holding the rest.

A take is not watched: it owes its whole estimate while held, and its
kind's estimate is never measured. A process its holder starts after the
take (art-gen's ComfyUI server, which loads the models) is attached to it
(`attach`, 394 amended (20)): each look at the running jobs reads its
working set and commit as the take's use, so the gate counts that memory as
the job's, not as held outside the gate, and release records the attached
processes' peaks (Windows' own peak counters) as the kind's estimate. A
kind with no measured row is judged on commit at UNMEASURED_COMMIT_FACTOR
times its RAM estimate, unless its first row names its commit: comfy_batch,
only ever taken, sat on its first 6 GB while its server used up the commit
(2026-11-04 00:09-00:23: free commit 1-2 GB with 15 GB of RAM free, nine
scenes stopped, three died at launch with 0xC0000142).

State and log live outside the repo, in STATE_DIR (HEAVY_JOBS_DIR to put
them elsewhere, as the test does): running/ and queue/ hold a file a job,
kinds.json the estimates and caps (edit a kind's max_running there to
tune it), heavy_jobs.log a line an event (`summary`).

  heavy_job.py run <tree> <kind> [--expect MIN] [--visible] [--no-queue-under-lock DIR] -- <command...>
                                                   wait, run, release; the command's exit code (5: stopped,
                                                   over its limit or hung; a long soak passes --expect MIN);
                                                   a windowed Godot in <command> runs off-screen and silent
                                                   unless --visible (664 amended (2)); with the land lock
                                                   at DIR held by <tree> (lock_owned), it runs only inside
                                                   a take, else exits 6 unqueued (394 amended (31))
  heavy_job.py take <tree> <kind> [--pid N]        wait, then hold a place (scripts that cannot wrap);
                                                   N a Windows process id (Git Bash: $(cat /proc/$$/winpid))
  heavy_job.py attach <tree> <kind> --pid N        a process started under <tree>'s take of <kind> (a
                                                   model server): measured as the take's (394 amended (20))
  heavy_job.py release <tree> <kind>               give back what take held
  heavy_job.py holds <tree> <kind>                 exit 0 if <tree> holds a <kind> (run or take)
  heavy_job.py beat <owner> [<kind>]               the land lock's <owner>'s take of <kind> (any
                                                   landing's: suite, suite_*) alive now: TAKE_STALE_SECONDS
                                                   count from here (exit 1: none held; 394 amended (31))
  heavy_job.py front <tree> <kind> --by release --why "<reason>"
                                                   release alone: that queued entry first among the
                                                   waiters, never past what runs (394 amended (25))
  heavy_job.py status                             running, queued, free memory
  heavy_job.py kinds                               the kinds and their estimates
  heavy_job.py summary [YYYY-MM-DD]                what waited or was stopped that day (today)
  heavy_job.py note <tree> launch <detail...>      log a test scene that died at launch (decision 530),
                                                   or `timeout`, one killed for time (90 amended (1)),
                                                   with free RAM and commit; prints the line's detail

Standard library only (ctypes for Windows), so any Python can run it by path.
"""
import ctypes
import datetime
import glob
import json
import os
import re
import subprocess
import sys
import time

REAL_STATE_DIR = r"C:\dev\psykinetic-trees\heavy_jobs"
STATE_DIR = os.environ.get("HEAVY_JOBS_DIR", REAL_STATE_DIR)
MARGIN_GB = 8.0
## Commit (RAM and pagefile, 100 GB here) kept free to start a job: past
## it allocations fail and programs crash. 4, not 8 (394 amended (16)): with
## a session's MCP servers holding 13 GB of commit, 8 kept even a lean suite
## out for hours while RAM had room; COMMIT_STOP_GB guards the run instead.
COMMIT_MARGIN_GB = 4.0
## Free commit under this many watches running (LOW_WATCHES) stops the
## newest job, as free RAM under MARGIN_GB does (394 amended (16)).
COMMIT_STOP_GB = 2.0
MAX_RUNNING = 3
## Running jobs of an "uncounted" kind (godot_import: short, below normal
## priority) left out of MAX_RUNNING, this many at most (394 amended (22)),
## of each such kind (394 amended (46): an import beside never holds up a
## load_check, nor one the other).
UNCOUNTED_MOST = 1
## Kinds that start past the queue (394 amended (48); the coordinator's approval and conditions,
## 2026-11-13): a load check is meant to cost seconds before a take queues, and waited first-come
## behind the whole queue (perf's, 19th and 25th, as long as a landing). One starts at once when
## its own decide() allows it (room for its 0.5 GB estimate plus Jeff's 8 GB margin, no bench
## running, under its max_running and UNCOUNTED_MOST) and no row ahead waits on memory or would
## lose the room it is about to start in (jumps). Its queue entry is written only when it must
## wait, so a waiter from before 46 (37 to 41), whose local suite fails on a queued load_check
## (KeyError in lean_row), never meets one in the ordinary case. 394 amended (49), the
## coordinator's ruling: imports too (1.41 GB, 24 s median; 108 on 11-13 waited 58 hours in all),
## one at a time (UNCOUNTED_MOST), first come among their own kind, never beside a local suite.
PAST_QUEUE_KINDS = ("load_check", "godot_import", "load_check_remote", "import_remote")
## The gate revision from which each such kind starts past the queue. A row of its kind queued by
## older code waits first-come, so it never starts past the queue: away from the head it holds
## none of its kind that may (dungeon's load_check, 11-14 04:05, waited out its 15 minutes behind
## buildings', queued by revision 42, which 43 judged "would start now").
PAST_QUEUE_SINCE = {"load_check": 43, "godot_import": 44, "load_check_remote": 52, "import_remote": 52}
## The running entries this process started past the queue (394 amended (49): run() logs a
## long one by name).
JUMPED = set()


def name_of(tree, kind, pid):
    """A running entry's file name, as wait_turn writes it."""
    return "%s-%s-%s.json" % (tree, kind, pid or os.getpid())


## Kinds a past-the-queue kind never starts beside when it goes past the queue, running or
## queued ahead able to start (394 amended (49)): a local suite keeps its timing checks (the
## cut's suite on main, a landing with saturn down), and a bench its numbers (a bench allows an
## import at its turn, not one that went past the queue); beside suite_remote is fine.
JUMP_NEVER_BESIDE = {"godot_import": ("suite", "bench")}
## A run that started past the queue and ran this long is logged by name ("jump_long", 49).
JUMP_LONG_SECONDS = 300
## A job holding the gate this long is flagged in status, the log and the
## summary (a bench held 588 minutes on 2026-10-17 before anyone saw it).
LONG_HOLD_SECONDS = 3600
## Set by `run` for its command: the name of its running entry.
HELD_ENV = "HEAVY_JOB_HELD"
## Set by `run` for its command: the kind whose estimate it runs under
## (suite_lean3 for a lean suite, 394 amended (9), (10), (12)).
KIND_ENV = "HEAVY_JOB_KIND"
## A job out of reach this long runs as its kind's lean variant, if any;
## at once for a kind marked "lean_first" (394 amended (23): the suite, whose
## full run hasn't fitted beside the sessions' own memory since 11-07, so each
## landing waited these five minutes for nothing).
LEAN_AFTER_SECONDS = 5 * 60
## A run's processes are listed (memory, command line) when its commit
## passes the last listing's by this much, at most this often (394 amended
## (10)): what held the memory at its peak, printed and kept in peaks/.
PEAK_LIST_STEP_GB = 0.25
PEAK_LIST_SECONDS = 15.0
MAX_GPU_RUNNING = 1
POLL_SECONDS = 5.0
WATCH_SECONDS = 2.0
## Free RAM under the margin this many watches running stops the newest job.
LOW_WATCHES = 2
MAX_RESTARTS = 2
## A take running this long is forgotten, even while the shell that took it
## lives on (a session's shell, a loop that never released): a landing takes
## under 10 minutes, and a land lock is stale at 15.
## Since 394 amended (31) it counts from the take's last beat when later
## (`beat`; tools/land_lock.sh take beats its tree's suite take each try, so a
## take held while its tree waits on the land lock is never dropped: perf's
## 360 amended (1) and combat's 340 amended (2) lost theirs so, 11-11).
TAKE_STALE_SECONDS = 30 * 60
## The guard (394 amended (37)): the gate code's revision, written into every
## entry it makes. Older gate code is still run from checkouts that predate
## a change (perf-hitch's waiter, before 31, dropped perf's beaten take at
## 30 minutes on 11-12; art-kit's 01:29 waiter dropped ui's and
## pc-character's). An entry without it, or with a lower one, was written by
## older code: `status` names it with its checkout, the daily summary counts
## it by tree. Raise it with any change older code would get wrong, and with
## any change to how a waiter judges itself or the rows ahead of it (394
## amended (41): 36 changed that without raising it, and its waiters and older
## ones judged each other wrong).
GATE_REVISION = 52  # 978 amended (3): load_check_remote and import_remote start past the queue from 52.
## This checkout, written into every entry (which folder to rebase).
CHECKOUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
## A landing's take this old with no beat and no run adopting it: its land
## lock tries are not beating it (a broken or old land_lock.sh), flagged in
## `status` and counted in the daily summary by tree (release's ask, 11-12).
UNBEATEN_SECONDS = 10 * 60
## Who has been told of already (old_gate, unbeaten): each once in the log.
NOTED_FILE = "noted.json"
## A wait this long goes in the log (and so in `summary`) with its reason.
LONG_WAIT_SECONDS = 5 * 60
## A timing run (a bench or a soak) queued this long is named in status and the
## daily summary (394 amended (56)): landings keep passing it (45), so its tree
## asks the coordinator for saturn or a laptop rather than wait on. 11-14:
## builder's bench waited five hours at the head, passed by 868 landings.
TIMING_KINDS = ("bench", "soak")
TIMING_WAIT_SECONDS = 60 * 60
TIMING_WAIT_ADVICE = "landings keep passing it: ask the coordinator for saturn or a laptop (394 amended (56))"
## The state's own lock, if its holder died holding it.
LOCK_STALE_SECONDS = 30
## A run's limit: this many times its kind's median clean run, at least the
## floor; how many runs the median reads.
OVERRUN_FACTOR = 3.0
OVERRUN_FLOOR_SECONDS = 30 * 60
RUN_HISTORY = 9
## A run off the GPU using under this share of one core over the last
## HUNG_SECONDS (and running that long) is hung.
HUNG_CPU = 0.03
HUNG_SECONDS = 10 * 60
## Exit code of a run its wrapper stopped as over its limit or hung.
STOPPED_CODE = 5
## A command that crashed at its end (the coordinator's TASK 109 (3)): Windows' access violation
## (0xC0000005, which a shell reads as exit 5, STOPPED_CODE's number though nothing stopped it), a
## segfault on Linux (-11 to Python, 139 to a shell). Godot's first import into a stale .godot does
## so now and then after finishing (3 of 4657 gated imports to 12-20); a second import gives 0.
CRASHED_AT_END = (0xC0000005, -11, 139)
## The last run's child's own exit code, before shell_code (None: no child ended); import_here_first reads it.
LAST_CHILD_CODE = [None]
## A job going past one it conflicts with (backfill, 394 amended (18))
## counts on its longest recorded run times this.
BACKFILL_MARGIN = 1.25
## The kinds and their first estimates (GB), before any is measured;
## max_minutes: the limit before the kind has recorded runs.
KINDS = {
    "trellis_mesh": {"ram_gb": 9.0, "gpu_gb": 12.0, "gpu": True},
    # Its commit near trellis_mesh's measured 20.8 GB until attach measures
    # its server (394 amended (20)).
    "comfy_batch": {"ram_gb": 6.0, "gpu_gb": 10.0, "gpu": True, "commit_gb": 20.0},
    "suite": {"ram_gb": 6.5, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 90,
        "lean": "suite_lean3", "lean_first": True},  # tests/land.sh: 6.3 GB measured
    # A suite run lean (394 amended (9), (10), (12)): its estimate and runs only;
    # it runs as a suite (lean_row), never as a kind of its own.
    "suite_lean3": {"ram_gb": 8.0, "gpu_gb": 0.0, "gpu": False, "max_minutes": 90, "variant_of": "suite"},
    # A landing whose Godot tests run on saturn (tools/remote_tests.sh; Jeff,
    # 2026-11-11): only the exported server's boot and the tool tests run on
    # this PC, so it asks for their room, not a suite's. A kind of its own, so
    # the suite's estimate never learns from a run that held no suite; land.sh
    # picks it when saturn answers, and a landing takes it by the name
    # `tools/remote_tests.sh kind` prints. "remote": its work is on another
    # machine, so this PC's CPU says nothing of whether it is hung (ssh and
    # tee idle while saturn runs the suite); its limit is fixed instead, over
    # the sum of remote_tests.sh's own timeouts. Uncounted under MAX_RUNNING
    # (394 amended (52)): its parts here are the tool tests and one server
    # boot, light, and a landing counted from its tests' start held one of the
    # three places, so sixteen scenes of 37 s went one at a time behind two
    # landings (11-14 09:28). One at a time still (UNCOUNTED_MOST: a second
    # running one counts), its estimate still owed against the margin.
    "suite_remote": {"ram_gb": 3.0, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 60,
        "fixed_limit": True, "remote": True, "uncounted": True},
    # TASK 29: a landing whose Godot parts all run on saturn (server_boot_test and the
    # protocol line too; land_template3 takes it through `LAND_TEMPLATE=3 remote_tests.sh
    # kind`): here git, ssh, the checks and the tool tests alone. Its first estimate is
    # the tool tests' own, measured as the landing runs them (0.5 GB at once, 12-08);
    # the gate's record of its runs takes over from there. Otherwise as suite_remote.
    "suite_saturn": {"ram_gb": 0.5, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 60,
        "fixed_limit": True, "remote": True, "uncounted": True, "commit_gb": 0.5},
    "bench": {"ram_gb": 3.0, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["suite", "suite_remote", "suite_saturn", "soak", "scene", "load_check"],
        "max_minutes": 90},  # load_check: 394 amended (46).
    # Not counted under MAX_RUNNING, one at a time (394 amended (22)): six
    # imports waited on the count beside a suite and two scenes, 2026-11-04.
    "godot_import": {"ram_gb": 2.0, "gpu_gb": 0.0, "gpu": False, "max_minutes": 90,
        "uncounted": True, "below_normal": True},
    "godot_export": {"ram_gb": 3.0, "gpu_gb": 0.0, "gpu": False, "max_minutes": 90},
    # A soak (394 amended an eighth time) counts sim steps, not time: it
    # runs beside a suite, at below-normal priority so the suite's scenes
    # come first, never beside a bench (whose timings it would skew); its
    # limit is max_minutes, not its median run, since --days sets its length.
    "soak": {"ram_gb": 2.5, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 180,
        "fixed_limit": True, "below_normal": True},
    # A test scene run alone (394 amended (17)): beside a suite, below
    # normal priority so the landing's scenes and net_test come first.
    # max_expect (394 amended (32)): a scene's --expect is at most 20 minutes;
    # a longer run is a soak (11-11 19:52-20:50: a "scene" row with a
    # 300-minute limit, 192 runs chained inside it, held a slot of three).
    "scene": {"ram_gb": 1.5, "gpu_gb": 0.0, "gpu": False, "max_running": 2, "excludes": ["bench"], "max_minutes": 30,
        "below_normal": True, "max_expect": 20},
    # A test that starts several Godots, run alone (394 amended (24)): net_test
    # (its servers and four clients, 11.7 GB at once). Its own estimate: as a
    # scene it tripled the scene estimate every tree waits on, as a suite it
    # would pull the full suite's down and take the landings' one slot.
    "net": {"ram_gb": 13.6, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 30,
        "below_normal": True},
    # tools/load_check.sh (394 amended (46), 278 amended (7)): one headless
    # Godot loading a take's changed scripts with the autoloads in, seconds
    # long, about 0.5 GB. Beside anything but a bench, one at a time, outside
    # MAX_RUNNING (a check a tree runs before it queues should not wait
    # behind the three it would queue behind); Jeff's 8 GB margin holds.
    "load_check": {"ram_gb": 0.5, "gpu_gb": 0.0, "gpu": False, "max_running": 1, "excludes": ["bench"], "max_minutes": 5,
        "uncounted": True},
    # A scene run alone on saturn (978, G1 of TASK 14's saturn design): asked
    # as "scene" and run as this (run(), scene_on_saturn) when the tree may and
    # saturn answers; never named by a caller ("remote_of"). Here it is a
    # snapshot, a send and an ssh waiting, so a light row, uncounted as
    # suite_remote is, its CPU no sign of a hang ("remote"), its limit fixed:
    # saturn's queue (15 min at most), the import and the scenes' own limit
    # (20 min, a scene's max_expect) inside it. Saturn keeps its own ledger.
    "scene_remote": {"ram_gb": 0.3, "gpu_gb": 0.0, "gpu": False, "max_running": 2, "max_minutes": 40,
        "fixed_limit": True, "remote": True, "uncounted": True, "remote_of": "scene"},
    # A load check and an import on saturn (978 amended (3), TASK 29 L2): asked as
    # "load_check" and "godot_import" and run as these (run(), load_check_on_saturn,
    # import_on_saturn) when the tree may and saturn answers. Here a snapshot, a send and an ssh
    # waiting (and an import's files written back, term (4)), so scene_remote's light row; past the
    # queue as their local kinds are. Four at once each (the coordinator's TASK 109 3b, was one): the
    # work is on saturn, whose ledger orders them, and one waiting there held this PC's one slot
    # (12-20 17:12: eight load checks queued here behind two waiting in saturn's queue); its own
    # kind, not kinds.json, sets it (CODE_CAPPED_KINDS). Limit: saturn's queue (15 min at most),
    # then REMOTE_TOOL_LIMIT_S (its first import twice, the check) inside it.
    "load_check_remote": {"ram_gb": 0.3, "gpu_gb": 0.0, "gpu": False, "max_running": 4, "max_minutes": 40,
        "fixed_limit": True, "remote": True, "uncounted": True, "remote_of": "load_check"},
    "import_remote": {"ram_gb": 0.3, "gpu_gb": 0.0, "gpu": False, "max_running": 4, "max_minutes": 40,
        "fixed_limit": True, "remote": True, "uncounted": True, "remote_of": "godot_import"},
}
## A many-Godot test, by its command (394 amended (24)): a run of one under
## another kind is refused, named, before it queues.
MANY_GODOT_TESTS = ("net_test",)


def many_godot_test(command):
    """The MANY_GODOT_TESTS name a [command] runs, or None: a file named it
    (net_test.sh, res://tests/net_test.tscn), never a name it is part of.
    Matched as a substring, combat's free_net_test.tscn (one Godot, 0.75
    GB) was refused as a scene and waited 51 minutes as a net run (11-10)."""
    for part in command:
        for word in re.split(r"[\\/\s'\"=:]+", str(part)):
            for name in MANY_GODOT_TESTS:
                if word == name or word.startswith(name + "."):
                    return name
    return None


## A kind never measured (no kinds.json row) is judged on commit at this
## times its RAM estimate, unless its first row names commit_gb (394
## amended (20)).
UNMEASURED_COMMIT_FACTOR = 2.0
## What a kind's RAM estimate is measured by (394 amended (27)): AT_ONCE, the
## most its processes held together (each watch's sum, never under the largest
## one process's own peak), or SUMMED_PEAKS, each process's own peak added up
## (the measure before): a suite's processes peak at different moments, so
## the sum ran 2-3 GB over what the suite ever held (11-10: 14.0-20.5 GB summed,
## 11.8-17.7 at once) and held every landing lean. Both are kept in kinds.json
## (MEASURE_FIELDS) under the same rule (updated_estimate); ram_gb is the one
## named here, so setting SUMMED_PEAKS puts every kind back at once. Commit is
## measured at once already (the job object's own peak, exact).
AT_ONCE, SUMMED_PEAKS = "at once", "summed peaks"
RAM_MEASURE = AT_ONCE
MEASURE_FIELDS = {AT_ONCE: "ram_once_gb", SUMMED_PEAKS: "ram_peaks_gb"}
## A kind's at-once estimate, first seeded from its last done lines in the log
## (replayed under updated_estimate), this many at most.
SEED_RUNS = 20
GB = 1024.0 ** 3


# --- The decision (pure: the test gives it numbers) -------------------------

def reserved_gb(running):
    """What running jobs are still owed: each one's estimate less what it
    already uses (a take, unwatched, owes its whole estimate)."""
    return sum(max(0.0, job["ram_gb"] - job.get("using_gb", 0.0)) for job in running)


def commit_of(row):
    """A kind's or job's commit estimate: commit_gb, else its RAM estimate.
    They differ for a GPU job: what it puts on the card is charged to
    Windows' commit too, with no RAM behind it (perf measured 6 GB moved to
    the card: commit 8.1 -> 14.1 GB, working set unchanged)."""
    return row.get("commit_gb", row["ram_gb"])


def reserved_commit_gb(running):
    """What running jobs are still owed of commit, as reserved_gb of RAM."""
    return sum(max(0.0, commit_of(job) - job.get("using_commit_gb", job.get("using_gb", 0.0))) for job in running)


def decide(job, running, head, free_ram_gb, free_gpu_gb, free_commit_gb=None):
    """Whether [job] may start now: (True, "") or (False, why). [job]: its
    kind's row, with "kind"; [running]: the jobs running ({kind, ram_gb,
    using_gb, gpu}); [head]: whether it is first in the queue; free memory
    in GB (free_gpu_gb or free_commit_gb None: not known)."""
    if not head:
        return False, "behind others in the queue"
    # Takes waiting on the land lock (394 amended (36)) run nothing yet: not
    # counted, except by a row whose waiter predates 36 (own_cap).
    going = counted_going(job, running)
    if counted(going) >= MAX_RUNNING and not (job.get("uncounted") and uncounted(going, job.get("kind")) < UNCOUNTED_MOST):
        return False, "%d heavy jobs running" % counted(going)
    for each in running:
        if each.get("kind") in job.get("excludes", []):
            return False, "a %s running (never beside a %s)" % (each.get("kind"), job.get("kind"))
    if waits_on_lock(job):
        waiting = sum(1 for each in running if each.get("lock_wait"))
        if waiting >= LOCK_WAIT_MOST:
            return False, "%d %s takes already wait on the land lock, at most %d (394 amended (36))" % (
                waiting, job.get("kind"), LOCK_WAIT_MOST)
    else:
        cap = job.get("max_running")
        if cap is not None and sum(1 for each in going if each.get("kind") == job.get("kind")) >= cap:
            return False, "%d %s running, at most %d at once" % (cap, job.get("kind"), cap)
    if job["gpu"] and sum(1 for each in running if each["gpu"]) >= MAX_GPU_RUNNING:
        return False, "a GPU job is running"
    room = free_ram_gb - reserved_gb(running)
    if room < job["ram_gb"] + MARGIN_GB:
        return False, "%.1f GB free (%.1f GB owed to running jobs), %.1f + %.0f GB wanted" % (
            free_ram_gb, reserved_gb(running), job["ram_gb"], MARGIN_GB)
    if free_commit_gb is not None and free_commit_gb - reserved_commit_gb(running) < commit_of(job) + COMMIT_MARGIN_GB:
        return False, "commit: %.1f GB free (%.1f GB owed to running jobs), %.1f + %.0f GB wanted; a bigger pagefile raises it" % (
            free_commit_gb, reserved_commit_gb(running), commit_of(job), COMMIT_MARGIN_GB)
    if job["gpu"] and free_gpu_gb is not None and free_gpu_gb < job["gpu_gb"]:
        return False, "%.1f GB GPU free, %.1f GB wanted" % (free_gpu_gb, job["gpu_gb"])
    return True, ""


# Saturn's nightly quiet window (394 amended (73); the coordinator's ruling of 12-21, after Jeff's UPS
# alarmed for overload between 02:30 and 03:00, saturn's landings and this PC's nightly model load
# together on it). Inside it: no landing's take starts (its row waits in the queue, holding nothing),
# the land lock answers a take as a freeze does (land_lock.sh), a landing's saturn prepare refuses
# (remote_tests.sh), no picture run starts on saturn (remote_jobs.sh refuses it, exit 7), a scene or
# an import waits to its end before going to saturn, and a load check runs here (seconds). A job
# already running finishes. The one config: "HH:MM HH:MM", the local clock (this PC's and saturn's,
# both Pacific). Here and not in a file beside it: a land script queues and locks with origin/main's
# copies of this file, land_lock.sh and bench_lock.sh alone (perf's template 3), so a landing never
# misses it; every other caller asks `heavy_job.py quiet`.
SATURN_QUIET = "02:05 03:05"
## Release's pass at a cut on Jeff's word: PSYKINETIC_QUIET_PASS=cut:<whose word>, honoured only for
## the take of QUIET_PASS_TREE, and logged with that word.
QUIET_PASS_ENV = "PSYKINETIC_QUIET_PASS"
QUIET_PASS_TREE = "psykinetic-release"
QUIET_PASS_LOGGED = []
## How often a scene or import waiting out the window looks again.
QUIET_LOOK_SECONDS = 30


def quiet_window():
    """The window's (start, end), minutes of the day: SATURN_QUIET's, or a test's (HEAVY_JOB_TEST_QUIET)."""
    text = _test_env("HEAVY_JOB_TEST_QUIET") or SATURN_QUIET
    start, end = (int(each[:2]) * 60 + int(each[3:5]) for each in text.split())
    return start, end


def quiet_passed(tree):
    """Whose word [tree]'s pass rides on ("cut:<word>" from QUIET_PASS_TREE alone), else ""."""
    given = os.environ.get(QUIET_PASS_ENV, "")
    if tree != QUIET_PASS_TREE or not given.startswith("cut:") or not given[4:].strip():
        return ""
    return given[4:].strip()


def quiet_now(tree=None, now=None):
    """Inside saturn's quiet window and not passed for [tree]: the line that says so; else ""."""
    if now is None:
        given = _test_env("HEAVY_JOB_TEST_QUIET_NOW")
        if given:
            minute = int(given[:2]) * 60 + int(given[3:5])
        else:
            at = time.localtime()
            minute = at.tm_hour * 60 + at.tm_min
    else:
        minute = now
    start, end = quiet_window()
    inside = start <= minute < end if start <= end else (minute >= start or minute < end)
    if not inside:
        return ""
    word = quiet_passed(tree)
    if word:
        if tree not in QUIET_PASS_LOGGED:
            QUIET_PASS_LOGGED.append(tree)
            log("quiet_pass", tree, "-", "saturn's quiet window passed: %s=cut on %s's word" % (QUIET_PASS_ENV, word))
        return ""
    return "saturn's quiet window %02d:%02d-%02d:%02d (heavy_job.py SATURN_QUIET; Jeff's UPS, 12-21): not a fault; waits to %02d:%02d" % (
        start // 60, start % 60, end // 60, end % 60, end // 60, end % 60)


# 394 amended (36): a saturn landing's take waits on the land lock "held, waiting":
# the landing flow takes the gate first, and with suite_remote's max_running
# of 1 a take waiting on the lock held every other saturn row out (perf-saturn,
# 16 minutes at 04:36 on 11-12, with Store A and the satchel behind it).
# Waiting takes run nothing: they count neither against MAX_RUNNING nor the
# kind's max_running (one remote run at a time is the land lock's, whose holder
# alone runs land.sh); at most LOCK_WAIT_MOST wait at once, and only the oldest
# waiting one owes its estimate (as_owed): it takes the lock next among them.
# A take stops waiting when land.sh adopts it (_adopt_take).
LOCK_WAIT_KINDS = ("suite_remote", "suite_saturn")
LOCK_WAIT_MOST = 3
# 394 amended (41): a queued entry says its waiter knows 36's rule ("lock_rule":
# LOCK_RULE). One without it was queued by older code, which counts land-lock
# waiters as running jobs and holds a suite_remote at max_running; those behind
# judge it so (judged_row's "own_cap"), as its waiter judges itself. Judged by
# 36's rule instead, environment's suite (old code, held by the one running
# suite) "could start", and pc-character's import (36 code) waited behind it,
# with every import and scene behind that: 11-12 evening, 36 minutes and more.
LOCK_RULE = 1


def waits_on_lock(job):
    """Whether [job] is held by 36's land-lock rule (at most LOCK_WAIT_MOST
    takes waiting on the lock) rather than its kind's max_running: a
    LOCK_WAIT_KINDS row whose waiter knows that rule (394 amended (41))."""
    return job.get("kind") in LOCK_WAIT_KINDS and not job.get("own_cap")


def counted_going(job, running):
    """The running jobs [job]'s waiter counts against MAX_RUNNING and its
    kind's max_running: all but the takes waiting on the land lock, or all of
    them for a row queued by code from before 36 (own_cap, 394 amended (41))."""
    return list(running) if job.get("own_cap") else [each for each in running if not each.get("lock_wait")]
# The land lock's order (394 amended (36)): among landings trying for a free lock, the
# one whose gate take started first (a front moves that start) goes first; a
# waiter counts while its last try is under LOCK_LIVE_SECONDS old (150 s: two
# missed tries of a script polling each 60 s; 90 s once every script polls at
# 30 s). A first waiter whose reservation doesn't fit keeps the lock free for
# itself UNFED_PASS_SECONDS (3 minutes, release's), then a waiter that fits
# may pass it ("passed" in the gate's log); it still goes first once it fits.
LOCK_LIVE_SECONDS = 150
## 394 amended (63): how often a lock kept free for a waiter short of room says so in <lock>.log.
LOCK_SHORT_LOG_SECONDS = 120
## 394 amended (64): the first GATE_REVISION whose land lock room check charges a waiter its own
## reservation only (394 amended (63)). A landing take judged by older code keeps a free lock
## unfed while the next waiter's reservation is charged too, so the coordinator's rule (no solo
## scene of one's own while the lock stands free) holds until `status` counts none.
ROOM_CHECK_REVISION = 48
UNFED_PASS_SECONDS = 180


def as_owed(running):
    """[running] as the gate judges it (394 amended (36)): each take waiting on the land
    lock but the oldest owes nothing (a copy with no estimate), the oldest
    its whole estimate, as before."""
    waiting = sorted((each for each in running if each.get("lock_wait")), key=lambda each: each.get("started", 0.0))
    head = waiting[0] if waiting else None
    return [dict(each, ram_gb=0.0, commit_gb=0.0) if each.get("lock_wait") and each is not head else each
        for each in running]


def lock_order(waiters, me, now, fits):
    """Whether the landing [me] may take a free land lock now (394 amended (36)), from
    [waiters] ({tree: {"since", "last", "unfed_since"?}}, [me]'s own among
    them) and whether its reservation [fits]: (go, why, passed), passed the
    names of fed-up heads it goes past. Never go unfed."""
    live = sorted(((record["since"], tree) for tree, record in waiters.items()
        if tree == me or now - record.get("last", 0.0) <= LOCK_LIVE_SECONDS))
    order = [tree for _, tree in live]
    ahead = order[:order.index(me)] if me in order else order
    if not fits:
        return False, "no room yet for its reservation: the lock kept for it", []
    starved = []
    for tree in ahead:
        unfed = waiters[tree].get("unfed_since")
        if unfed is not None and now - unfed >= UNFED_PASS_SECONDS:
            starved.append(tree)
            continue
        return False, "free, but %s is ahead of you (its gate take started %s, last tried %.0f s ago)%s" % (
            tree, time.strftime("%H:%M:%S", time.localtime(waiters[tree]["since"])), now - waiters[tree].get("last", now),
            "; it has waited %.0f s for room" % (now - unfed) if unfed is not None else ""), []
    return True, "", starved


def uncounted(running, kind=None):
    """How many running jobs are of an uncounted kind (394 amended (22)), or
    of [kind] alone."""
    return sum(1 for each in running
        if KINDS.get(each.get("kind"), {}).get("uncounted") and kind in (None, each.get("kind")))


def counted(running):
    """The running jobs MAX_RUNNING counts: all but UNCOUNTED_MOST of each
    uncounted kind (394 amended (46))."""
    kinds_running = {each.get("kind") for each in running if KINDS.get(each.get("kind"), {}).get("uncounted")}
    return len(running) - sum(min(UNCOUNTED_MOST, uncounted(running, kind)) for kind in kinds_running)


def lean_row(table, kind):
    """[kind]'s lean variant (394 amended (9)) from the kinds [table]: its
    row (caps, exclusions) with its variant's estimates and runs, and
    "estimate" naming the variant; None when it has none."""
    variant = table[kind].get("lean")
    if not variant or variant not in table:
        return None
    measured = table[variant]
    row = dict(table[kind], kind=kind, ram_gb=measured["ram_gb"], commit_gb=commit_of(measured),
        runs_s=measured.get("runs_s", []), estimate=variant)
    row.pop("lean", None)
    return row


def queued_row(table, entry, default):
    """The row the queue [entry] is judged by, by those queued beside it:
    its kind's from [table] ([default] for a kind it lacks), or its lean
    variant's once its ticket says it went lean (394 amended (15)). Judged
    at the full suite's 15.4 + 8 GB, companions' lean take looked out of
    reach to the suites behind it, which went past it each time the one
    running ended (sound's, then economy's, 2026-10-25)."""
    kind = entry["kind"]
    if entry.get("estimate", kind) != kind and kind in table:
        lean = lean_row(table, kind)
        if lean is not None and lean["estimate"] == entry["estimate"]:
            return lean
    return dict(table.get(kind, default), kind=kind)


def due_row(table, entry, default, running, free_ram_gb, free_commit_gb=None, row=None, now=None):
    """The row the queue [entry] runs as at its turn (394 amended (27)): its
    queued_row ([row] if given), or its lean row while it has not gone lean
    and goes_lean says it would. A suite chooses lean only when it starts;
    till then those queued beside it (and its own waiter) judge it by what it
    would run as: a full suite out of reach would look passable (may_pass)
    to the suites behind it, which would go lean and start first."""
    row = queued_row(table, entry, default) if row is None else row
    kind = entry["kind"]
    if entry.get("estimate", kind) != kind or not row.get("lean"):
        return row
    lean = lean_row(table, kind)
    waited = (time.time() if now is None else now) - entry.get("queued", time.time() if now is None else now)
    return lean if goes_lean(row, lean, waited, running, free_ram_gb, free_commit_gb) else row


def judged_row(table, entry, default, running, free_ram_gb, free_commit_gb=None, now=None):
    """The queue [entry] as those behind it judge it: its due_row, with its
    tree and, if its waiter gave one, its --expect as "expect_s" (394
    amended (28))."""
    row = dict(due_row(table, entry, default, running, free_ram_gb, free_commit_gb, now=now), tree=entry["tree"])
    if entry.get("expect_s") is not None:
        row["expect_s"] = entry["expect_s"]
    if entry.get("lock_rule") is None:
        # Queued by code from before 36: judged by that code's rule (394 amended (41)).
        row["own_cap"] = True
    row["gate"] = entry.get("gate")
    return row


def old_code_passable(row, running, free_ram_gb, free_commit_gb):
    """Whether judged queue [row] holds nobody behind it now (394 amended (55)): queued by code
    from before 41 (own_cap: its waiter counts the takes waiting on the land lock against
    MAX_RUNNING), it waits on that count alone: this code's rules would start it at once, and
    by its own it cannot start. 11-14 22:09: dungeon-knightrec's scene, queued from a checkout
    at revision 37, counted three suite_remote takes waiting on the lock and held all 16 scenes
    behind it for half an hour. Rows behind pass it; it keeps its place and starts when its own
    count lets it, and nobody else's waiter stops or edits it. One its own rules would start
    now, or one waiting on memory, its cap or an exclusion by this code's rules too, holds as
    any row, so a row passing it never starts beside it on room it would have taken."""
    if not row.get("own_cap") or free_ram_gb is None:
        return False
    if decide(row, running, True, free_ram_gb, None, free_commit_gb)[0]:
        return False
    judged = dict(row)
    judged.pop("own_cap", None)
    return decide(judged, running, True, free_ram_gb, None, free_commit_gb)[0]


def first_come_only(row):
    """Whether queue [row], of a kind that starts past the queue, was queued by code from
    before its kind did (PAST_QUEUE_SINCE): it waits for its turn, never past the queue."""
    since = PAST_QUEUE_SINCE.get(row.get("kind"))
    return since is not None and (row.get("gate") or 0) < since


def at_least(table, row, why):
    """[why] for a full suite held by memory, with what it would run as at
    its turn: a full suite out of reach whose lean run is out of reach too is
    judged full, and its line said "18.4 + 8 GB wanted" while it would start
    lean at 6.4 (the coordinator and buildings, 11-11). Text only: the
    judging is unchanged."""
    if not why or "GB wanted" not in why or not row.get("lean") or row.get("estimate", row.get("kind")) != row.get("kind"):
        return why
    lean = lean_row(table, row["kind"])
    if lean is None:
        return why
    return "%s (it runs lean at its turn: %.1f + %.0f GB)" % (why, lean["ram_gb"], MARGIN_GB)


def holder_name(queue, place):
    """How a wait names the queue row at [place] that holds it: "the head,
    <tree> <kind>" for the first, else "<tree> <kind> (<n>th in the queue)"."""
    entry = queue[place]
    if place == 0:
        return "the head, %s %s" % (entry["tree"], entry["kind"])
    return "%s %s (%s in the queue)" % (entry["tree"], entry["kind"], _ordinal(place + 1))


def goes_lean(row, lean, waited_s, running, free_ram_gb, free_commit_gb=None):
    """Whether a job of [row] waiting [waited_s] runs as [lean] (its lean
    variant, or None): out of reach that long, and the lean one in reach.
    A wait on the queue, or on its own kind, never makes it lean. A kind
    marked "lean_first" waits no time first (394 amended (23)): it still runs
    full whenever the full run is in reach."""
    after = 0 if row.get("lean_first") else LEAN_AFTER_SECONDS
    return (lean is not None and waited_s >= after
        and out_of_reach(row, running, free_ram_gb, free_commit_gb)
        and not out_of_reach(lean, running, free_ram_gb, free_commit_gb))


def bench_passable(row, running):
    """Whether queued [row] is a bench that cannot start for what runs (394
    amended (45)): a kind it excludes (a suite, suite_remote, scene or soak)
    or another bench. Such a bench holds nobody: the rows behind it that can
    start go past it as if it weren't there, and it starts when nothing it
    excludes runs and memory allows; nothing it excludes starts while it
    runs, and release's front still moves any row. perf's 817 bench, first
    in the queue at 08:38 on 11-13 while saturn suites ran back to back, held
    eleven rows (scenes and two landings) up to 58 minutes until perf pulled
    it. A bench in the day waits longer; its status line counts who passed."""
    return row.get("kind") == "bench" and bool(blockers(row, running))


def count_passed(queue, ahead, running):
    """A job starting: each bench in [ahead] (judged rows of [queue]'s
    entries before it, in order) it went past by bench_passable gets one more
    on its entry's passed_by, for status (394 amended (45))."""
    for entry, row in zip(queue, ahead):
        if bench_passable(row, running):
            path = _path("queue", entry["file"])
            saved = _read(path)
            if saved is not None:
                saved["passed_by"] = saved.get("passed_by", 0) + 1
                _write(path, saved)


def passed_old_code(tree, kind, queue, ahead, running, free_ram_gb, free_commit_gb):
    """A job starting: one "passed" line in the gate's log for each old-code row in [ahead]
    (judged rows of [queue]'s entries before it) it went past (394 amended (55))."""
    for entry, row in zip(queue, ahead):
        if old_code_passable(row, running, free_ram_gb, free_commit_gb):
            log("passed", tree, kind, "past %s %s (old code: %s; rebase %s) (394 amended (55))" % (
                entry["tree"], entry["kind"], old_code_why(entry), _where(entry)))


def old_code_why(entry):
    """Which old code wrote queue [entry]: its revision against main's, or none."""
    return ("revision %d, main's %d" % (entry["gate"], main_revision())) if "gate" in entry else "no revision (before 37)"


## TASK 109 3c: a remote run's lines, teed by tools/remote_jobs.sh to this file a run (its wrapper's
## pid), read by status for its last queue line: a remote row's CPU here is no sign of a hang.
REMOTE_SAID_ENV = "PSYKINETIC_REMOTE_SAID"
REMOTE_QUEUE_LINE = re.compile(r"^remote: .*'s job (?:waits: (.*)|still waits \([^)]*\): (.*)|(admitted) after .*)$")


def remote_said_path(pid):
    return _path("said", "%s.txt" % pid)


def remote_said(entry):
    """What a remote row (978) is doing on saturn, for status: its last queue line there."""
    try:
        with open(remote_said_path(entry.get("pid")), errors="replace") as handle:
            lines = handle.read().splitlines()
    except OSError:
        return "on saturn (no line of its back here; its CPU here is no sign of a hang)"
    for line in reversed(lines):
        found = REMOTE_QUEUE_LINE.match(line.strip())
        if found:
            if found.group(3):
                return "on saturn: admitted, running there"
            return "waiting on saturn's queue: %s" % (found.group(1) or found.group(2))
    return "on saturn: sent, no wait in its queue said"


def kind_blocked(job, running):
    """Whether [job] waits only on its own kind: one it excludes running, or
    as many of its kind as its max_running."""
    if any(each.get("kind") in job.get("excludes", []) for each in running):
        return True
    if waits_on_lock(job):
        return sum(1 for each in running if each.get("lock_wait")) >= LOCK_WAIT_MOST
    cap = job.get("max_running")
    return cap is not None and sum(1 for each in counted_going(job, running) if each.get("kind") == job.get("kind")) >= cap


def out_of_reach(job, running, free_ram_gb, free_commit_gb=None):
    """Whether [job] could not start even were every gated job done: its
    estimate and margin over free RAM plus what running jobs use (or the
    same for commit). It waits on memory held outside the gate (sessions,
    browsers, a model server), which no job in the queue gives back."""
    back = sum(each.get("using_gb", 0.0) for each in running)
    if free_ram_gb + back < job["ram_gb"] + MARGIN_GB:
        return True
    back = sum(each.get("using_commit_gb", each.get("using_gb", 0.0)) for each in running)
    return free_commit_gb is not None and free_commit_gb + back < commit_of(job) + COMMIT_MARGIN_GB


## A row out of reach this long is logged once ("reach", in the daily summary; 394 amended (57)).
REACH_LOG_SECONDS = 1800


def reach_why(job, running, free_ram_gb, free_commit_gb=None):
    """Why an out-of-reach [job] waits, in place of whatever decide() met first (394 amended (57),
    the coordinator's ask, 2026-11-16): companions' net, first in the queue over an hour, said "3
    heavy jobs running" for three hours while it wanted 22.7 GB and could have had 18.9 with every
    gated job done. The figures with every gated job done against what it wants, and that memory
    outside the gate holds it, so jobs that fit go past it."""
    ram = free_ram_gb + sum(each.get("using_gb", 0.0) for each in running)
    text = "out of reach: %.1f GB RAM" % ram
    wanted = "%.1f" % (job["ram_gb"] + MARGIN_GB)
    if free_commit_gb is not None:
        commit = free_commit_gb + sum(each.get("using_commit_gb", each.get("using_gb", 0.0)) for each in running)
        text += " / %.1f GB commit" % commit
        wanted += " / %.1f" % (commit_of(job) + COMMIT_MARGIN_GB)
    return ("%s with every gated job done, %s wanted (its estimate and the margin); memory held outside the "
        "gate (sessions, browsers) holds it, so jobs that fit go past it" % (text, wanted))


def may_pass(job, ahead, running, free_ram_gb=None, free_commit_gb=None, table=None, now=None, length_s=None):
    """Whether [job] may start though [ahead] (the rows queued before it)
    came first: none, or each is out of reach (out_of_reach: a 29 GB mesh
    job on a machine with 32 GB free held ten landings behind it), or waits
    only on its own kind (kind_blocked: a suite behind a suite, a bench
    beside one) and [job] is of another kind that neither excludes. A wait
    for memory the queue will give back, or for the running count, is first
    come first served for everyone: a big job is not starved; once in reach
    it holds those behind it again. With [table] (the kinds), [now] and
    [length_s] (backfill_length), it may also go past one it conflicts with
    when it ends first (backfill)."""
    return passes(job, ahead, running, free_ram_gb, free_commit_gb, table, now, length_s)[0]


def passes(job, ahead, running, free_ram_gb=None, free_commit_gb=None, table=None, now=None, length_s=None):
    """may_pass's answer as (ok, past, why): past, the rows [job] goes past by
    backfill, each with "due", when its blockers should end; why, when it
    may not, what backfill would have needed ("" if backfill never applied).

    A row ahead held only by the queue (394 amended (21)) counts as one held
    by kind: it may not start, as [job] may not, because a row before it
    waits on kind (a soak behind a bench behind a suite: the soak may not go
    past the bench, and nothing ran that excludes a soak). Before, it looked
    like a head waiting on memory and held all behind it: four scenes and
    six imports, allowed beside the suite running, waited behind economy's
    soak while 13.5 GB stood free (2026-11-04 10:00). The rows that hold it
    are ahead of [job] too, so [job] still meets each: a head waiting on
    memory or the count holds it, its own kind holds it, one it conflicts
    with only by backfill."""
    return passes_held(job, ahead, running, free_ram_gb, free_commit_gb, table, now, length_s)[:3]


def passes_held(job, ahead, running, free_ram_gb=None, free_commit_gb=None, table=None, now=None, length_s=None):
    """passes's answer and, when [job] may not start, the index in [ahead]
    of the row that holds it (394 amended (28)): (ok, past, why, holder),
    holder None when it may. Each row ahead is judged by its own length
    (backfill_length: its waiter's --expect, from its queue entry)."""
    held = []
    dues = ahead_dues(ahead, running, table, now, free_ram_gb, free_commit_gb)
    for other in ahead:
        held.append(kind_blocked(other, running) or not _passes(
            other, ahead[:len(held)], held, running, free_ram_gb, free_commit_gb, table, now, backfill_length(other),
            dues)[0])
    return _passes(job, ahead, held, running, free_ram_gb, free_commit_gb, table, now, length_s, dues)


def _passes(job, ahead, held, running, free_ram_gb, free_commit_gb, table, now, length_s, dues=None):
    """passes over [ahead], [held] saying for each whether it waits on kind,
    its own or by those before it.

    One of [job]'s own kind ahead holds it only while that one waits on its
    kind (kind_blocked: its cap reached, or one it excludes running; 394
    amended (28)). Held otherwise, it waits on a row before it, which [job]
    meets too, or on its own length at a backfill: then a shorter job of
    the same kind may go first. Playtest's tour (--expect 25, 1500 s) could
    never go past terrain's bench while suites ran back to back, and every
    scene behind it waited 84 minutes (11-10). A bench that cannot start
    holds nobody (bench_passable, 394 amended (45))."""
    past = []
    for place, (other, waits) in enumerate(zip(ahead, held)):
        if old_code_passable(other, running, free_ram_gb, free_commit_gb):
            continue  # 394 amended (55): it waits only on its own older rules.
        if free_ram_gb is not None and out_of_reach(other, running, free_ram_gb, free_commit_gb):
            continue
        if bench_passable(other, running):
            continue
        if not waits:
            return False, [], "", place
        if other.get("kind") == job.get("kind") and kind_blocked(other, running):
            return False, [], "", place
        if conflicts(job, other):
            ok, due, why = may_backfill(other, running, table, now, length_s, dues[place] if dues else None)
            if not ok:
                return False, [], why, place
            past.append(dict(other, due=due))
    return True, past, "", None


def memory_short(job, running, free_ram_gb, free_commit_gb=None):
    """Whether [job] waits on memory now, as decide() judges it: RAM over
    what running jobs are owed, or commit, short of its estimate and margin."""
    if free_ram_gb - reserved_gb(running) < job["ram_gb"] + MARGIN_GB:
        return True
    return free_commit_gb is not None and free_commit_gb - reserved_commit_gb(running) < commit_of(job) + COMMIT_MARGIN_GB


## 394 amended (59), the coordinator's go and conditions, 2026-11-16: while the land lock reads
## frozen (a cut), a queued landing's suite cannot land till the unfreeze. Each refused take came
## back every five minutes, stood at the head a second as a row that "would start now", and held
## the load_checks behind it (11-16 15:23-15:25: nine such takes, seven perf's, in two minutes).
## The light kinds (PAST_QUEUE_KINDS) pass such a row as an out-of-reach one. The lock's files are
## only read (tools/land_lock.sh: the pending mark <lock>.freeze, or the lock held with "main
## frozen" in its what), each live only while beaten within its stale time, so a mark nobody beats
## any more frees nothing. The freeze's owner's own rows (release's cut suite) are never passed,
## running takes are never touched, and the frozen rows keep their places and order: the
## unfreeze changes nothing about who lands next. Memory still goes first come for the light job
## itself (decide()), and the rule stops at the first look after the mark goes.
LAND_LOCK_ENV = "PSYKINETIC_LAND_LOCK"
LAND_LOCK_DEFAULT = "/c/dev/land.lock"
## land_lock.sh's PSYKINETIC_LOCK_STALE: a lock or mark unbeaten this long is passed.
LAND_LOCK_STALE_SECONDS = 1500
## The kinds a landing's take queues as (a lean suite keeps its kind, its estimate apart).
FROZEN_PASSED_KINDS = ("suite", "suite_remote", "suite_saturn")


def _host_path(path):
    """[param path] as this Python opens it: Git Bash's /c/... as C:/... on Windows."""
    if os.name == "nt" and len(path) > 2 and path[0] == "/" and path[2] == "/" and path[1].isalpha():
        return path[1].upper() + ":" + path[2:]
    return path


def _read_text(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read().strip()
    except OSError:
        return ""


def main_frozen(now=None):
    """The freeze's owner while the land lock reads frozen (394 amended (59)): its pending mark
    (<lock>.freeze) beaten within LAND_LOCK_STALE_SECONDS, or the lock held with "main frozen" in
    its what and beaten as recently; else "". Read only."""
    now = time.time() if now is None else now
    lock = _host_path(os.environ.get(LAND_LOCK_ENV) or LAND_LOCK_DEFAULT)
    for folder, stamp, live in ((lock + ".freeze", "beat", lambda: True),
            (lock, "since", lambda: "main frozen" in _read_text(os.path.join(lock, "what")).lower())):
        beat = _read_text(os.path.join(folder, stamp))
        try:
            age = now - float(beat)
        except ValueError:
            continue
        if os.path.isdir(folder) and age <= LAND_LOCK_STALE_SECONDS and live():
            return _read_text(os.path.join(folder, "owner")) or "?"
    return ""


def frozen_passable(row, owner):
    """Whether queued [row] is a landing's suite that cannot land while the freeze of [owner]
    lasts (394 amended (59)): passed by the light kinds. The owner's own rows never are."""
    return bool(owner) and row.get("kind") in FROZEN_PASSED_KINDS and row.get("tree") != owner


## 394 amended (61), the coordinator's go and conditions, 2026-11-16: a landing keeps its queue
## place across a freeze. Four cuts that day each refused the head of a queue about twenty deep:
## each take's lock answered exit 3, its script gave the take back and queued again with a new
## ticket at the back, and at the unfreeze the rows came back in whatever order their waiters woke
## (enemy-ai's digger, three hours queued, sent back at 19:00). A take of suite or suite_remote
## given back while main is frozen (main_frozen(), the pending mark counting), its tree never
## having taken the land lock since it started (the lock's log), keeps its place: a record
## (places/<tree>.json) of its queue time, which the tree's next take of those kinds reuses as its
## ticket, so it sorts where it stood. A record holds nothing and blocks nothing: no row is held
## for it and none waits on it; it is only a ticket to reuse. Unclaimed PLACE_KEEP_SECONDS after
## it was kept or main was last seen frozen, it is dropped. One per tree; no tree's land script
## changes. Rejected: holding another tree's landing row at its place while frozen (the first
## take of this, 19:37-20:35 that day): waiters on older gate code judged the held row able to
## start and waited behind it, release's cut export among them.
PLACES = "places"
PLACE_KEEP_SECONDS = 3600.0
## How far back the lock's log is read for a take by the tree (lines).
LOCK_LOG_TAIL = 400


def freeze_mark(now=None):
    """(owner, age in s, live) of the land lock's freeze, its pending mark or the lock held with
    "main frozen" in its what, alive or not (394 amended (61)), the live one first; else None. Read
    only."""
    now = time.time() if now is None else now
    lock = _host_path(os.environ.get(LAND_LOCK_ENV) or LAND_LOCK_DEFAULT)
    found = []
    for folder, stamp, live in ((lock + ".freeze", "beat", lambda: True),
            (lock, "since", lambda: "main frozen" in _read_text(os.path.join(lock, "what")).lower())):
        if not os.path.isdir(folder) or not live():
            continue
        try:
            age = now - float(_read_text(os.path.join(folder, stamp)))
        except ValueError:
            age = float("inf")
        found.append((_read_text(os.path.join(folder, "owner")) or "?", age, age <= LAND_LOCK_STALE_SECONDS))
    found.sort(key=lambda each: (not each[2], each[1]))
    return found[0] if found else None


def lock_taken_since(tree, since):
    """Whether the land lock's log (<lock>.log) names [tree] taking the lock at or after [since]
    (an epoch time), within its last LOCK_LOG_TAIL lines (394 amended (61)). Read only."""
    lock = _host_path(os.environ.get(LAND_LOCK_ENV) or LAND_LOCK_DEFAULT)
    try:
        with open(lock + ".log", encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()[-LOCK_LOG_TAIL:]
    except OSError:
        return False
    for line in lines:
        hit = re.match(r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) taken by (\S+)", line)
        if hit and hit.group(2) == tree:
            try:
                at = time.mktime(time.strptime(hit.group(1), "%Y-%m-%d %H:%M:%S"))
            except (ValueError, OverflowError):
                continue
            if at >= since - 1.0:
                return True
    return False


def keep_place(tree, entry, owner, now=None):
    """Writes [tree]'s place record from its running [entry], given back while [owner]'s freeze
    lasts (394 amended (61)). Called under the state lock."""
    now = time.time() if now is None else now
    os.makedirs(_path(PLACES), exist_ok=True)
    _write(_path(PLACES, "%s.json" % tree), {"tree": tree, "kind": entry.get("asked") or entry["kind"],
        "queued": float(entry.get("ticket", entry["queued"])), "kept_at": now, "frozen_seen": now, "owner": owner})


def places():
    """The kept places (394 amended (61)), oldest queue time first."""
    if not os.path.isdir(_path(PLACES)):
        return []
    out = []
    for name in sorted(os.listdir(_path(PLACES))):
        record = _read(_path(PLACES, name)) if name.endswith(".json") else None
        if record is not None:
            out.append(dict(record, file=name))
    out.sort(key=lambda each: float(each.get("queued", 0.0)))
    return out


def place_live(record, now=None):
    now = time.time() if now is None else now
    return now - max(float(record.get("kept_at", 0.0)), float(record.get("frozen_seen", 0.0))) <= PLACE_KEEP_SECONDS


def claim_place(tree, kind, now=None):
    """The queue time [tree]'s kept place gives a take of [kind] (394 amended (61)), its record
    removed; None when it has none, the kind is no landing's, or the record has lapsed (dropped)."""
    if kind not in FROZEN_PASSED_KINDS:
        return None
    path = _path(PLACES, "%s.json" % tree)
    with StateLock():
        record = _read(path) if os.path.exists(path) else None
        if record is None:
            return None
        _retried(os.remove, path)
    if record.get("kind") not in FROZEN_PASSED_KINDS:
        return None
    if not place_live(record, now):
        log("place_dropped", tree, kind, "its place from %s's freeze, kept %.0f min ago, lapsed (394 amended (61))" % (
            record.get("owner", "?"), ((now or time.time()) - float(record.get("kept_at", 0.0))) / 60.0))
        return None
    return float(record["queued"])


def places_kept():
    """Whether any place record is kept (394 amended (61)): a listing, read only."""
    try:
        return any(name.endswith(".json") for name in os.listdir(_path(PLACES)))
    except OSError:
        return False


def touch_places(now=None):
    """While main is frozen, each kept place's frozen_seen, at most once a minute (394 amended
    (61)): a record lapses PLACE_KEEP_SECONDS after the freeze was last seen. Under the state lock."""
    now = time.time() if now is None else now
    for record in places():
        if now - float(record.get("frozen_seen", 0.0)) >= 60.0:
            path = _path(PLACES, record["file"])
            saved = _read(path)
            if saved is not None:
                saved["frozen_seen"] = now
                _write(path, saved)


def jumps(job, ahead, running, free_ram_gb, free_commit_gb=None):
    """Whether [job], of PAST_QUEUE_KINDS, may start past the rows [ahead]
    (394 amended (48)): (ok, holder, why), holder the index of the row that
    keeps it in the queue. Never past a row that waits on memory (its room
    first: the queue's order for memory is everyone's), nor one that could
    start now but not with [job] beside it (the head's take is never made to
    wait on memory [job] just took, nor a bench on [job] itself). A row held
    by the count, its own kind or a running bench holds it not. Out-of-reach
    rows and passable benches are passed, as by everyone."""
    if job.get("kind") not in PAST_QUEUE_KINDS or free_ram_gb is None:
        return False, None, ""
    never = JUMP_NEVER_BESIDE.get(job.get("kind"), ())
    if any(each.get("kind") in never for each in running):
        return False, None, "a %s running: never beside one past the queue (394 amended (49))" % "/".join(never)
    most = (job.get("max_running") or 1) if job.get("remote") else 1
    if sum(1 for each in running if each.get("kind") == job.get("kind")) >= most:
        return False, None, "%s running: %s past the queue at a time (394 amended (49)%s)" % (
            "a %s" % job.get("kind") if most == 1 else "%d of %s" % (most, job.get("kind")),
            "one" if most == 1 else "%d" % most, "" if most == 1 else "; TASK 109 3b")
    beside = running + [{"kind": job.get("kind"), "ram_gb": job["ram_gb"], "commit_gb": commit_of(job),
        "using_gb": 0.0, "using_commit_gb": 0.0, "gpu": job.get("gpu", False)}]
    frozen = main_frozen() if any(each.get("kind") in FROZEN_PASSED_KINDS for each in ahead) else ""
    for place, other in enumerate(ahead):
        if place > 0 and other.get("kind") == job.get("kind") and first_come_only(other):
            continue  # It waits for its turn, not for room; at the head it holds as any row.
        if other.get("kind") == job.get("kind"):
            return False, place, "one of its own kind ahead: first come among them (394 amended (49))"
        if out_of_reach(other, running, free_ram_gb, free_commit_gb) or bench_passable(other, running):
            continue
        if frozen_passable(other, frozen):
            continue  # 394 amended (59): main frozen, it cannot land till the unfreeze.
        if decide(other, running, True, free_ram_gb, None, free_commit_gb)[0]:
            if other.get("kind") in never:
                return False, place, "it would start now, and never beside this %s (394 amended (49))" % job.get("kind")
            if not decide(other, beside, True, free_ram_gb, None, free_commit_gb)[0]:
                return False, place, "it would start now, and not beside this %s" % job.get("kind")
        elif memory_short(other, running, free_ram_gb, free_commit_gb):
            return False, place, "it waits on memory, first come"
    return True, None, ""


def conflicts(job, other):
    """Whether either of [job] and [other] excludes the other's kind."""
    return other.get("kind") in job.get("excludes", []) or job.get("kind") in other.get("excludes", [])


def median_s(runs):
    runs = sorted(runs)
    middle = len(runs) // 2
    return runs[middle] if len(runs) % 2 else (runs[middle - 1] + runs[middle]) / 2.0


def backfill_length(row, expect_minutes=None):
    """How long a job of [row] is counted on to run when it goes past
    another (backfill): its --expect, else its kind's longest recorded run
    times BACKFILL_MARGIN; None (never goes past) with neither. A row
    judged from a queue entry carries that waiter's --expect as "expect_s"
    (394 amended (28)): without it, those behind judged a 25-minute tour by
    its kind's 3.6-minute runs."""
    if expect_minutes is not None:
        return expect_minutes * 60.0
    if row.get("expect_s") is not None:
        return float(row["expect_s"])
    runs = row.get("runs_s", [])
    return max(runs) * BACKFILL_MARGIN if runs else None


def blockers(job, running):
    """The running jobs that keep [job] out by kind: those it excludes or
    that exclude it, and its own kind's once at its cap."""
    found = [each for each in running if conflicts(job, each)]
    if waits_on_lock(job):
        waiting = [each for each in running if each.get("lock_wait")]
        return found + (waiting if len(waiting) >= LOCK_WAIT_MOST else [])
    cap = job.get("max_running")
    same = [each for each in counted_going(job, running) if each.get("kind") == job.get("kind")]
    if cap is not None and len(same) >= cap:
        found += same
    return found


def ahead_dues(ahead, running, table, now, free_ram_gb=None, free_commit_gb=None):
    """head_due of each row in [ahead], each against the rows before it."""
    dues = []
    for place, row in enumerate(ahead):
        dues.append(head_due(row, ahead[:place], dues, running, table, now, free_ram_gb, free_commit_gb))
    return dues


def runs_of(table, row):
    """[row]'s recorded runs: its estimate's in [table] (a lean suite's
    own), else those it carries."""
    return (table or {}).get(row.get("estimate", row.get("kind")), {}).get("runs_s") or row.get("runs_s") or []


def head_due(head, before, dues, running, table, now, free_ram_gb=None, free_commit_gb=None):
    """When [head] could start at the earliest, as those going past it count
    it (394 amended (40)): (due, why, counted). due: its blockers' ends (each
    running one's start plus its estimate's median), and after them the rows
    queued in [before] that it conflicts with, which run first by queue order,
    each at its kind's median: rows of a kind capped at one running add up,
    from the end of that kind's running job; a kind allowed more adds its
    longest. A row the head itself may go past ([dues], each row's own
    head_due, against the head's length), one out of reach, and one with no
    runs recorded count nothing, and kinds that may run beside each other
    count the longest: a lower bound, so an error only makes going past it
    stricter. due None: nobody goes past, [why] says why ("" when nothing
    holds the head by kind or queue). counted: the rows counted, by kind.

    Before, only the running blockers counted. builder's bench sat 13th
    behind about 12 remote landings, its start some 90 minutes off, while a
    7-minute scene was told "going past it needs 407 s, the suite_remote is
    due in 352 s": a dozen scenes waited an hour and more for nothing
    (2026-11-12); terrain's bench did the same on 11-10."""
    if table is None or now is None:
        return None, "", {}
    ends = []
    unknown = ""
    sums = {}
    counted = {}
    for each in blockers(head, running):
        if each.get("lock_wait"):
            # A landing's take waiting on the land lock (394 amended (36)): it runs
            # after the one holding it, as a row queued ahead does.
            runs = runs_of(table, each)
            if runs:
                kind = each.get("kind")
                sums[kind] = sums.get(kind, 0.0) + median_s(runs)
                counted[kind] = counted.get(kind, 0) + 1
            continue
        runs = table.get(each.get("estimate", each.get("kind")), {}).get("runs_s", [])
        if not runs or each.get("started") is None:
            unknown = unknown or "going past it needs the %s's runs recorded" % each.get("kind")
            continue
        end = each["started"] + median_s(runs)
        if end <= now:
            unknown = unknown or "the %s running is past its usual length, its end unknown" % each.get("kind")
            continue
        ends.append(end)
    head_length = backfill_length(head)
    if head_length is None and runs_of(table, head):
        head_length = max(runs_of(table, head)) * BACKFILL_MARGIN
    # The head's earliest start from what runs alone: it may go past a row
    # queued ahead only when it would end, started then, before that row starts.
    base = _due_after(ends, sums, running, table, now)
    for place, row in enumerate(before):
        if not conflicts(head, row):
            continue
        if free_ram_gb is not None and out_of_reach(row, running, free_ram_gb, free_commit_gb):
            continue
        runs = runs_of(table, row)
        if not runs:
            continue
        row_due = dues[place][0] if dues is not None and place < len(dues) else None
        if row_due is not None and head_length is not None and (base or now) + head_length <= row_due:
            continue  # The head may go past it.
        kind = row.get("kind")
        if row.get("max_running") == 1:
            sums[kind] = sums.get(kind, 0.0) + median_s(runs)
        else:
            sums[kind] = max(sums.get(kind, 0.0), median_s(runs))
        counted[kind] = counted.get(kind, 0) + 1
    if not sums:
        if unknown:
            return None, unknown, {}
        if not ends:
            return None, "", {}
        return max(ends), "", {}
    return _due_after(ends, sums, running, table, now), "", counted


def _due_after(ends, sums, running, table, now):
    """head_due's sum: the latest of [ends] and, for each kind in [sums], the
    end of that kind's running job (else now) plus its sum; None with
    neither."""
    if not ends and not sums:
        return None
    due = max(ends) if ends else now
    for kind, total in sums.items():
        start = now
        for each in running:
            if each.get("kind") != kind or each.get("started") is None or each.get("lock_wait"):
                continue
            runs = table.get(each.get("estimate", kind), {}).get("runs_s", [])
            if runs:
                start = max(start, each["started"] + median_s(runs))
        due = max(due, start + total)
    return due


def counted_text(counted):
    """head_due's counted rows as words: "3 suite_remote and 1 soak"."""
    return " and ".join("%d %s" % (counted[kind], kind) for kind in sorted(counted))


def may_backfill(head, running, table, now, length_s, due=None):
    """Whether a job [length_s] long may start ahead of [head], which it
    conflicts with (394 amended (18)): [head] waits on kind or the queue, and
    could not start (head_due, [due] when its caller has it: 394 amended
    (40)) before the job would end. A blocker with no runs recorded or past
    its median has no known end: nobody goes past, unless rows queued ahead
    of the head put its start further off. (ok, due, why): due, when the
    head could start."""
    if table is None or now is None:
        return False, None, ""
    if length_s is None:
        return False, None, "going past it needs runs of this kind recorded"
    if due is None:
        due = head_due(head, [], [], running, table, now)
    at, why, counted = due
    if at is None:
        return False, None, why
    if now + length_s > at:
        kinds = "/".join(sorted(set(each.get("kind") for each in blockers(head, running)))) or "queue"
        if counted:
            return False, None, "going past it needs %.0f s, the %s may start in %.0f s (the %s running, then %s ahead of it)" % (
                length_s, head.get("kind"), at - now, kinds, counted_text(counted))
        return False, None, "going past it needs %.0f s, the %s is due in %.0f s" % (length_s, kinds, at - now)
    return True, at, ""


def short_of_memory(free_ram_gb, free_commit_gb=None):
    """What a running job is short of: "RAM" under MARGIN_GB, "commit" under
    COMMIT_STOP_GB (394 amended (16)), else ""."""
    if free_ram_gb < MARGIN_GB:
        return "RAM"
    if free_commit_gb is not None and free_commit_gb < COMMIT_STOP_GB:
        return "commit"
    return ""


def should_stop(me, running, free_ram_gb, free_commit_gb=None):
    """Whether the watched job [me] stops its child: free RAM is under the
    margin, or free commit under COMMIT_STOP_GB, and no running job started
    after it."""
    if not short_of_memory(free_ram_gb, free_commit_gb):
        return False
    return all(each["started"] <= me["started"] for each in running)


def shell_code(code):
    """A child's exit code as a shell sees it: 0 to 255, and never 0 when it
    failed. A Git Bash process killed by a signal hands Windows its wait
    status (signal 9: 2304, 9 << 8), which a shell takes modulo 256 as 0:
    economy's landing pushed 7504160b over a suite killed mid-run
    (2026-10-23). Such a status becomes 128 + the signal; any other code out
    of range (a negative NTSTATUS, a multiple of 256) becomes 1."""
    if 0 <= code <= 255:
        return code
    signal = (code >> 8) & 0x7F
    if code > 0 and code & 0xFF == 0 and 0 < signal < 65:
        return 128 + signal
    return code & 0xFF or 1


def limit_seconds(row, expect_minutes=None):
    """How long a run of [row]'s kind may hold the gate: [expect_minutes]
    when given, else OVERRUN_FACTOR times the median of its recorded runs
    ("runs_s"), never under the floor, else its max_minutes; None: no limit."""
    if expect_minutes is not None:
        return expect_minutes * 60.0
    if row.get("fixed_limit") and row.get("max_minutes") is not None:
        return row["max_minutes"] * 60.0  # A soak: its length is its own --days.
    runs = row.get("runs_s", [])
    if runs:
        return max(OVERRUN_FLOOR_SECONDS, OVERRUN_FACTOR * median_s(runs))
    if row.get("max_minutes") is not None:
        return row["max_minutes"] * 60.0
    return None


def hung(samples, now, started):
    """Whether a run is hung: running HUNG_SECONDS, and over the last
    HUNG_SECONDS of [samples] ((time, cpu seconds), oldest first) its CPU
    under HUNG_CPU of a core. Also the share, or None before it is known."""
    if now - started < HUNG_SECONDS:
        return False, None
    then = [each for each in samples if each[0] <= now - HUNG_SECONDS]
    if not then or samples[-1][1] is None or then[-1][1] is None:
        return False, None
    share = (samples[-1][1] - then[-1][1]) / max(1e-9, samples[-1][0] - then[-1][0])
    return share < HUNG_CPU, share


def short_command(command):
    """A process's command line for the peak listing: the program's name,
    not its path; a Godot's arguments less --path and its log file; at most
    160 characters."""
    words = command.split('"')
    if command.startswith('"') and len(words) > 2:
        program, rest = words[1], '"'.join(words[2:])
    else:
        program, _, rest = command.partition(" ")
    program = re.split(r"[\\/]", program)[-1]
    rest = re.sub(r'--log-file\s+("[^"]*"|\S+)\s*|--path\s+\S+\s*', "", rest).strip()
    return ("%s %s" % (program, rest)).strip()[:160]


def updated_estimate(old_gb, peak_gb):
    """A kind's estimate after a run that peaked at [peak_gb]: up to it at
    once, down toward it slowly."""
    return round(max(peak_gb, 0.8 * old_gb + 0.2 * peak_gb), 2)


def record_ram(saved, at_once_gb, peaks_gb):
    """[saved] (a kinds.json row) after a run that held [at_once_gb] at once
    and whose processes' own peaks summed to [peaks_gb] (394 amended (27)):
    each measure's estimate under updated_estimate, from ram_gb where it has
    none yet; ram_gb the one RAM_MEASURE names."""
    for field, measured, last in (("ram_once_gb", at_once_gb, "last_once_gb"), ("ram_peaks_gb", peaks_gb, "last_peak_gb")):
        if measured > 0.0:
            saved[field] = updated_estimate(saved.get(field, saved["ram_gb"]), measured)
            saved[last] = round(measured, 2)
    saved["ram_gb"] = saved.get(MEASURE_FIELDS[RAM_MEASURE], saved["ram_gb"])
    return saved


def seeded_once(kind, variant_of, lines):
    """[kind]'s at-once estimate from the log's [lines] (394 amended (27)):
    its last SEED_RUNS done lines with a working set at once (a variant's: its
    kind's lean ones), replayed under updated_estimate; None if it has none."""
    runs = []
    for line in lines:
        parts = line.rstrip("\n").split("\t")
        if len(parts) != 5 or parts[1] != "done" or parts[3] != (variant_of or kind):
            continue
        if parts[4].endswith(", lean") != bool(variant_of):
            continue
        found = re.search(r"working set at once ([0-9.]+) GB", parts[4])
        if found:
            runs.append(float(found.group(1)))
    estimate = None
    for each in runs[-SEED_RUNS:]:
        estimate = each if estimate is None else updated_estimate(estimate, each)
    return estimate


def seed_measures():
    """Gives each measured kinds.json row its two estimates once (394 amended
    (27)): ram_peaks_gb its ram_gb (summed peaks till now), ram_once_gb from
    the log (seeded_once, else ram_gb), and ram_gb the one RAM_MEASURE names.
    Whether it wrote."""
    table = _read(_path("kinds.json")) or {}
    if all("ram_once_gb" in row for row in table.values() if "ram_gb" in row):
        return False
    with StateLock():
        table = _read(_path("kinds.json")) or {}
        lines = []
        try:
            with open(_path("heavy_jobs.log"), encoding="utf-8", errors="replace") as handle:
                lines = [line for line in handle if "\tdone\t" in line and "working set at once" in line]
        except OSError:
            pass
        wrote = False
        for name, row in table.items():
            if "ram_gb" not in row or "ram_once_gb" in row:
                continue
            row.setdefault("ram_peaks_gb", row["ram_gb"])
            once = seeded_once(name, KINDS.get(name, {}).get("variant_of"), lines)
            row["ram_once_gb"] = round(once, 2) if once is not None else row["ram_gb"]
            row["ram_gb"] = row[MEASURE_FIELDS[RAM_MEASURE]]
            wrote = True
        if wrote:
            _write_kinds(table)
            log("measure", "heavy_job", "kinds", "RAM estimates seeded, by %s: %s" % (RAM_MEASURE, ", ".join(
                "%s %.1f (summed peaks %.1f)" % (name, row["ram_once_gb"], row["ram_peaks_gb"])
                for name, row in sorted(table.items()) if "ram_once_gb" in row)))
        return wrote


# --- The machine -------------------------------------------------------------

def free_ram_gb():
    return _memory()[0]


def total_ram_gb():
    """The machine's physical RAM in GB, or None where not known."""
    if os.name == "nt":
        kilobytes = ctypes.c_ulonglong(0)
        if ctypes.windll.kernel32.GetPhysicallyInstalledSystemMemory(ctypes.byref(kilobytes)):
            return kilobytes.value / (1024.0 * 1024.0)
        return None
    try:
        with open("/proc/meminfo") as meminfo:
            for line in meminfo:
                if line.startswith("MemTotal:"):
                    return int(line.split()[1]) * 1024 / GB
    except OSError:
        pass
    return None


def _test_free_gb():
    """394 amended (50): HEAVY_JOB_TEST_FREE_GB, a test's own free memory (RAM and commit, in GB),
    honoured only when HEAVY_JOBS_DIR names a state folder that is not the real one (REAL_STATE_DIR);
    with the real folder, or none named, it is ignored and the machine's free memory read. The margin
    and every estimate are unchanged. heavy_job_test's real `heavy_job.sh take`, a process of its
    own, read the PC's free memory and waited past its 60 s when this PC was short (buildings'
    landing, 11-13 21:36)."""
    given, folder = os.environ.get("HEAVY_JOB_TEST_FREE_GB"), os.environ.get("HEAVY_JOBS_DIR")
    if not given or not folder:
        return None
    real = os.path.normcase(os.path.abspath(REAL_STATE_DIR))
    if os.path.normcase(os.path.abspath(folder)) == real:
        return None
    try:
        if os.path.exists(folder) and os.path.exists(REAL_STATE_DIR) and os.path.samefile(folder, REAL_STATE_DIR):
            return None
        return float(given)
    except (OSError, ValueError):
        return None


def _memory():
    """(free RAM, free commit) in GB; free commit, what Windows can still
    promise (RAM and pagefile) before allocations fail, None elsewhere."""
    given = _test_free_gb()
    if given is not None:
        return given, given
    if os.name == "nt":
        return _memory_status()[:2]
    with open("/proc/meminfo") as meminfo:
        for line in meminfo:
            if line.startswith("MemAvailable:"):
                return int(line.split()[1]) * 1024 / GB, None
    return 0.0, None


def _memory_status():
    """Windows: (free RAM, free commit, committed, commit limit) in GB."""
    if os.name == "nt":
        class Status(ctypes.Structure):
            _fields_ = [("length", ctypes.c_ulong), ("load", ctypes.c_ulong),
                ("total_phys", ctypes.c_ulonglong), ("avail_phys", ctypes.c_ulonglong),
                ("total_page", ctypes.c_ulonglong), ("avail_page", ctypes.c_ulonglong),
                ("total_virtual", ctypes.c_ulonglong), ("avail_virtual", ctypes.c_ulonglong),
                ("avail_extended", ctypes.c_ulonglong)]
        status = Status()
        status.length = ctypes.sizeof(Status)
        ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status))
        return (status.avail_phys / GB, status.avail_page / GB, (status.total_page - status.avail_page) / GB,
            status.total_page / GB)
    return 0.0, None, 0.0, 0.0


## The machine's memory record (394 amended (43)): one line a minute in
## memory.log, kept two days, by whichever gate process looks first. On
## 2026-11-12 at 23:44 Claude Code stopped idle sessions' background shells
## for low memory while the gate saw about 20 GB of RAM and 22 GB of commit
## free; its threshold is not documented, so the next one is read here.
MEMORY_LOG = "memory.log"
MEMORY_EVERY_SECONDS = 60.0
MEMORY_KEEP_SECONDS = 2 * 86400.0
## memory.log is pruned to its last MEMORY_KEEP_SECONDS once over this.
MEMORY_PRUNE_BYTES = 512 * 1024
## A sampler's lock older than this was left by a process that died.
MEMORY_LOCK_STALE_SECONDS = 60.0


def _process_names():
    """{pid: executable name} of every process now (a Toolhelp snapshot);
    {} off Windows."""
    names = {}
    if os.name != "nt":
        return names
    class Entry(ctypes.Structure):
        _fields_ = [("size", ctypes.c_ulong), ("usage", ctypes.c_ulong), ("pid", ctypes.c_ulong),
            ("heap", ctypes.c_size_t), ("module", ctypes.c_ulong), ("threads", ctypes.c_ulong),
            ("parent", ctypes.c_ulong), ("priority", ctypes.c_long), ("flags", ctypes.c_ulong),
            ("exe", ctypes.c_wchar * 260)]
    kernel = ctypes.windll.kernel32
    kernel.CreateToolhelp32Snapshot.restype = ctypes.c_void_p
    snapshot = kernel.CreateToolhelp32Snapshot(0x2, 0)  # TH32CS_SNAPPROCESS
    if not snapshot or snapshot == ctypes.c_void_p(-1).value:
        return names
    entry = Entry()
    entry.size = ctypes.sizeof(Entry)
    more = kernel.Process32FirstW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
    while more:
        names[int(entry.pid)] = entry.exe
        more = kernel.Process32NextW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
    kernel.CloseHandle(ctypes.c_void_p(snapshot))
    return names


def memory_group(exe):
    """Which of memory.log's groups an executable's memory counts in."""
    name = exe.lower()
    if name == "claude.exe" or name == "claude":
        return "claude"
    if name.startswith("godot"):
        return "godot"
    return "rest"


def machine_memory(names=None, read=None, status=None):
    """The machine's memory now (394 amended (43)): {free_ram_gb,
    free_commit_gb, committed_gb, limit_gb, claude_n, claude_gb, godot_n,
    godot_gb, rest_gb}, the groups' private commit as Windows counts it
    (rest: the commit charge less the two, so what can't be read counts
    there); None off Windows. [names], [read] and [status]: the test's."""
    if status is None:
        if os.name != "nt":
            return None
        status = _memory_status()
    free_ram, free_commit, committed, limit = status
    names = _process_names() if names is None else names
    read = read or process_memory
    out = {"free_ram_gb": free_ram, "free_commit_gb": free_commit, "committed_gb": committed, "limit_gb": limit,
        "claude_n": 0, "claude_gb": 0.0, "godot_n": 0, "godot_gb": 0.0}
    for pid, exe in names.items():
        group = memory_group(exe)
        if group == "rest":
            continue
        numbers = read(pid)
        if numbers is None:
            continue
        out[group + "_n"] += 1
        out[group + "_gb"] += numbers[1]
    out["rest_gb"] = max(0.0, committed - out["claude_gb"] - out["godot_gb"])
    return out


def memory_line(now, numbers):
    """One memory.log line: the local time, then key=value fields."""
    return "%s\tfree_ram_gb=%.1f\tfree_commit_gb=%.1f\tcommitted_gb=%.1f\tlimit_gb=%.1f\tclaude=%d:%.1f\tgodot=%d:%.1f\trest_gb=%.1f\n" % (
        datetime.datetime.fromtimestamp(now).isoformat(timespec="seconds"), numbers["free_ram_gb"], numbers["free_commit_gb"],
        numbers["committed_gb"], numbers["limit_gb"], numbers["claude_n"], numbers["claude_gb"], numbers["godot_n"],
        numbers["godot_gb"], numbers["rest_gb"])


def read_memory_log(day=None):
    """memory.log's lines as dicts (time a datetime; claude_n/_gb and
    godot_n/_gb split out), those of [day] (YYYY-MM-DD) only if given."""
    out = []
    try:
        with open(_path(MEMORY_LOG)) as handle:
            for line in handle:
                parts = line.rstrip("\n").split("\t")
                if day and not parts[0].startswith(day):
                    continue
                try:
                    row = {"time": datetime.datetime.fromisoformat(parts[0])}
                    for field in parts[1:]:
                        key, value = field.split("=", 1)
                        if ":" in value:
                            count, size = value.split(":", 1)
                            row[key + "_n"], row[key + "_gb"] = int(count), float(size)
                        else:
                            row[key] = float(value)
                except (ValueError, IndexError):
                    continue
                out.append(row)
    except OSError:
        pass
    return out


def sample_memory(now=None, read=None):
    """Writes memory.log's next line if a minute has gone since its last
    (394 amended (43)); whether it wrote. Its own lock (memory.lock), never
    the state lock, so a caller holding that one can call it. [read]: the
    test's machine_memory."""
    now = time.time() if now is None else now
    path = _path(MEMORY_LOG)
    try:
        if now - os.path.getmtime(path) < MEMORY_EVERY_SECONDS:
            return False
    except OSError:
        pass
    lock = _path("memory.lock")
    try:
        os.makedirs(STATE_DIR, exist_ok=True)
        os.close(os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY))
    except OSError:
        try:
            if now - os.path.getmtime(lock) > MEMORY_LOCK_STALE_SECONDS:
                os.remove(lock)
        except OSError:
            pass
        return False
    try:
        try:
            if now - os.path.getmtime(path) < MEMORY_EVERY_SECONDS:
                return False  # Another wrote it while this one took the lock.
        except OSError:
            pass
        numbers = (read or machine_memory)()
        if numbers is None:
            return False
        with open(path, "a") as handle:
            handle.write(memory_line(now, numbers))
        if os.path.getsize(path) > MEMORY_PRUNE_BYTES:
            kept_from = datetime.datetime.fromtimestamp(now - MEMORY_KEEP_SECONDS).isoformat(timespec="seconds")
            with open(path) as handle:
                kept = [line for line in handle if line[:19] >= kept_from]
            with open(path + ".new", "w") as handle:
                handle.writelines(kept)
            os.replace(path + ".new", path)
        return True
    except OSError:
        return False
    finally:
        try:
            os.remove(lock)
        except OSError:
            pass


def machine_note(free_ram, free_commit, running):
    """A start line's tail (394 amended (43)): the free memory its decision
    read and what running jobs were still owed then."""
    return "free RAM %.1f GB, commit %s; owed RAM %.1f GB, commit %.1f GB" % (
        free_ram, "%.1f GB" % free_commit if free_commit is not None else "unknown",
        reserved_gb(running), reserved_commit_gb(running))


def gpu_gb():
    """(free, used) GPU memory in GB, or (None, None) with no nvidia-smi."""
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=memory.free,memory.used", "--format=csv,noheader,nounits"],
            capture_output=True, text=True, timeout=10).stdout.strip().splitlines()
        free, used = out[0].split(",")
        return float(free) / 1024.0, float(used) / 1024.0
    except (OSError, ValueError, IndexError, subprocess.SubprocessError):
        return None, None


def alive(pid, since=None):
    """Whether process [pid] runs, and, given [since] (its started_at when
    the entry was written), is still that process: an id Windows has given
    to another since (after a reboot, or a long day) is not (394 amended
    (8))."""
    if not pid:
        return False
    if os.name == "nt":
        kernel = ctypes.windll.kernel32
        kernel.OpenProcess.restype = ctypes.c_void_p
        handle = kernel.OpenProcess(0x1000, False, int(pid))  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return False
        code = ctypes.c_ulong()
        kernel.GetExitCodeProcess(ctypes.c_void_p(handle), ctypes.byref(code))
        kernel.CloseHandle(ctypes.c_void_p(handle))
        if code.value != 259:  # STILL_ACTIVE
            return False
    else:
        try:
            os.kill(int(pid), 0)
        except OSError:
            return False
    return since is None or started_at(pid) in (None, since)


class _Counters(ctypes.Structure):
    _fields_ = [("cb", ctypes.c_ulong), ("faults", ctypes.c_ulong),
        ("peak_working_set", ctypes.c_size_t), ("working_set", ctypes.c_size_t),
        ("quota_peak_paged", ctypes.c_size_t), ("quota_paged", ctypes.c_size_t),
        ("quota_peak_nonpaged", ctypes.c_size_t), ("quota_nonpaged", ctypes.c_size_t),
        ("pagefile", ctypes.c_size_t), ("peak_pagefile", ctypes.c_size_t)]


def process_memory(pid):
    """Process [pid]'s (working set, commit, peak working set, peak
    commit) in GB, as Windows counts them; None if it is not to be read."""
    if not pid or os.name != "nt":
        return None
    kernel = ctypes.windll.kernel32
    kernel.OpenProcess.restype = ctypes.c_void_p
    process = kernel.OpenProcess(0x1000 | 0x0010, False, int(pid))  # QUERY_LIMITED | VM_READ
    if not process:
        return None
    counters = _Counters()
    counters.cb = ctypes.sizeof(counters)
    ok = kernel.K32GetProcessMemoryInfo(ctypes.c_void_p(process), ctypes.byref(counters), counters.cb)
    kernel.CloseHandle(ctypes.c_void_p(process))
    if not ok:
        return None
    return (counters.working_set / GB, counters.pagefile / GB, counters.peak_working_set / GB, counters.peak_pagefile / GB)


def measure_attached(entry, read=process_memory):
    """A take's [entry] with its attached processes (394 amended (20))
    read by [read] (process_memory): its using_gb and using_commit_gb their
    sums now, attached_peak_gb and attached_peak_commit_gb the most seen
    (their own peak counters); one gone, or its id reused, counts nothing.
    Whether the entry changed."""
    if not entry.get("attached"):
        return False
    using, commit = 0.0, 0.0
    peak, peak_commit = entry.get("attached_peak_gb", 0.0), entry.get("attached_peak_commit_gb", 0.0)
    for each in entry["attached"]:
        if not alive(each.get("pid"), each.get("since")):
            continue
        numbers = read(each["pid"])
        if numbers is None:
            continue
        using += numbers[0]
        commit += numbers[1]
        each["peak_gb"] = max(each.get("peak_gb", 0.0), numbers[2])
        each["peak_commit_gb"] = max(each.get("peak_commit_gb", 0.0), numbers[3])
    peak = max(peak, sum(each.get("peak_gb", 0.0) for each in entry["attached"]))
    peak_commit = max(peak_commit, sum(each.get("peak_commit_gb", 0.0) for each in entry["attached"]))
    # At once (394 amended (27)): their sum now, never under one's own peak.
    entry["attached_once_gb"] = round(max(entry.get("attached_once_gb", 0.0), using,
        max([each.get("peak_gb", 0.0) for each in entry["attached"]] or [0.0])), 3)
    now = (round(using, 3), round(commit, 3), round(peak, 3), round(peak_commit, 3))
    was = (entry.get("using_gb"), entry.get("using_commit_gb"), entry.get("attached_peak_gb"), entry.get("attached_peak_commit_gb"))
    entry["using_gb"], entry["using_commit_gb"], entry["attached_peak_gb"], entry["attached_peak_commit_gb"] = now
    return now != was


def started_at(pid):
    """When process [pid] was created, as Windows counts it (100 ns since
    1601), or None (not Windows, or not to be read)."""
    if not pid or os.name != "nt":
        return None
    kernel = ctypes.windll.kernel32
    kernel.OpenProcess.restype = ctypes.c_void_p
    handle = kernel.OpenProcess(0x1000, False, int(pid))
    if not handle:
        return None
    times = [ctypes.c_ulonglong() for _ in range(4)]
    ok = kernel.GetProcessTimes(ctypes.c_void_p(handle), *[ctypes.byref(each) for each in times])
    kernel.CloseHandle(ctypes.c_void_p(handle))
    return times[0].value if ok else None


def ancestors(pid):
    """[pid] and its ancestors' ids, nearest first (394 amended (11)). A
    parent counts only if it was created before its child: a dead parent's
    id given to a newer process is no ancestor. Windows (a Toolhelp
    snapshot) or /proc; elsewhere [pid] alone."""
    parents = {}
    if os.name == "nt":
        class Entry(ctypes.Structure):
            _fields_ = [("size", ctypes.c_ulong), ("usage", ctypes.c_ulong), ("pid", ctypes.c_ulong),
                ("heap", ctypes.c_size_t), ("module", ctypes.c_ulong), ("threads", ctypes.c_ulong),
                ("parent", ctypes.c_ulong), ("priority", ctypes.c_long), ("flags", ctypes.c_ulong),
                ("exe", ctypes.c_wchar * 260)]
        kernel = ctypes.windll.kernel32
        kernel.CreateToolhelp32Snapshot.restype = ctypes.c_void_p
        snapshot = kernel.CreateToolhelp32Snapshot(0x2, 0)  # TH32CS_SNAPPROCESS
        if snapshot and snapshot != ctypes.c_void_p(-1).value:
            entry = Entry()
            entry.size = ctypes.sizeof(Entry)
            more = kernel.Process32FirstW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
            while more:
                parents[entry.pid] = entry.parent
                more = kernel.Process32NextW(ctypes.c_void_p(snapshot), ctypes.byref(entry))
            kernel.CloseHandle(ctypes.c_void_p(snapshot))
    out = [int(pid)]
    while len(out) < 64:
        child = out[-1]
        if os.name == "nt":
            parent = parents.get(child)
        else:
            try:
                with open("/proc/%d/stat" % child) as stat:
                    parent = int(stat.read().rsplit(")", 1)[1].split()[1])
            except (OSError, ValueError, IndexError):
                parent = None
        if not parent or parent in out:
            break
        born, parent_born = started_at(child), started_at(parent)
        if born is not None and (parent_born is None or parent_born > born):
            break
        out.append(parent)
    return out


def boot_time():
    """When this machine last started (time.time() seconds), or 0.0 where
    not known: an entry queued before it is from before a reboot."""
    if os.name != "nt":
        return 0.0
    ctypes.windll.kernel32.GetTickCount64.restype = ctypes.c_ulonglong
    return time.time() - ctypes.windll.kernel32.GetTickCount64() / 1000.0


class Job:
    """[child] (this wrapper's own) and every process it starts, in a
    Windows job object: they join it as they are made, whatever runs them
    (a shell's background subshells, timeout, an exec), so the job's memory
    is theirs and stopping it stops them all. Elsewhere, the child alone."""

    def __init__(self, child):
        self.child = child
        self.handle = None
        if os.name == "nt":
            kernel = ctypes.windll.kernel32
            kernel.CreateJobObjectW.restype = ctypes.c_void_p
            handle = kernel.CreateJobObjectW(None, None)
            if handle and kernel.AssignProcessToJobObject(ctypes.c_void_p(handle), ctypes.c_void_p(int(child._handle))):
                self.handle = handle

    class _Ids(ctypes.Structure):
        _fields_ = [("assigned", ctypes.c_ulong), ("listed", ctypes.c_ulong), ("ids", ctypes.c_size_t * 1024)]

    def _ids(self):
        """The job's live processes' ids (JobObjectBasicProcessIdList)."""
        if self.handle is None:
            return []
        ids = self._Ids()
        if not ctypes.windll.kernel32.QueryInformationJobObject(ctypes.c_void_p(self.handle), 3, ctypes.byref(ids),
                ctypes.sizeof(ids), None):
            return []
        return [int(ids.ids[i]) for i in range(ids.listed)]

    def processes(self):
        """How many of the job's processes still run."""
        return len(self._ids())

    def listing(self):
        """The job's live processes now, biggest first: (private commit GB,
        working set GB, command line) each (394 amended (10))."""
        ids = self._ids()
        if not ids:
            return []
        kernel = ctypes.windll.kernel32
        sizes = {}
        for pid in ids:
            process = kernel.OpenProcess(0x1000 | 0x0010, False, pid)
            if not process:
                continue
            counters = self._Counters()
            counters.cb = ctypes.sizeof(counters)
            if kernel.K32GetProcessMemoryInfo(ctypes.c_void_p(process), ctypes.byref(counters), counters.cb):
                sizes[pid] = (counters.pagefile / GB, counters.working_set / GB)
            kernel.CloseHandle(ctypes.c_void_p(process))
        lines = {}
        try:
            found = subprocess.run(["powershell.exe", "-NoProfile", "-Command",
                "Get-CimInstance Win32_Process -Filter '%s' | ForEach-Object { \"$($_.ProcessId)`t$($_.CommandLine)\" }"
                % " OR ".join("ProcessId=%d" % pid for pid in sizes)], capture_output=True, text=True, timeout=20)
            for line in found.stdout.splitlines():
                pid, _, command = line.partition("\t")
                if pid.strip().isdigit():
                    lines[int(pid)] = command.strip()
        except (OSError, subprocess.SubprocessError):
            pass
        return sorted(((private, working, short_command(lines.get(pid, "pid %d" % pid)))
            for pid, (private, working) in sizes.items()), reverse=True)

    _Counters = _Counters

    def using_gb(self):
        """The working set of the job's processes now."""
        return self.memory()[0]

    def memory(self):
        """The job's live processes' (working set now, commit now, the sum of
        their own peak working sets, the largest one process's own peak), GB.
        The peaks catch what a watch every WATCH_SECONDS misses (a model's
        weights read on the CPU a moment before they go to the card); the
        largest one is a floor under the working set at once (394 amended
        (27)): when it peaked, the job held at least that."""
        if self.handle is None:
            return 0.0, 0.0, 0.0, 0.0
        kernel = ctypes.windll.kernel32
        Counters = self._Counters
        kernel.OpenProcess.restype = ctypes.c_void_p
        total, commit, peaks, top = 0, 0, 0, 0
        for pid in self._ids():
            process = kernel.OpenProcess(0x1000 | 0x0010, False, pid)  # QUERY_LIMITED | VM_READ
            if not process:
                continue
            counters = Counters()
            counters.cb = ctypes.sizeof(Counters)
            if kernel.K32GetProcessMemoryInfo(ctypes.c_void_p(process), ctypes.byref(counters), counters.cb):
                total += counters.working_set
                commit += counters.pagefile
                peaks += counters.peak_working_set
                top = max(top, counters.peak_working_set)
            kernel.CloseHandle(ctypes.c_void_p(process))
        return total / GB, commit / GB, peaks / GB, top / GB

    def peak_gb(self):
        """The most memory the job's processes held at once (committed), as
        Windows counted it."""
        if self.handle is None:
            return 0.0

        class Limits(ctypes.Structure):
            _fields_ = [("user_time", ctypes.c_longlong), ("job_user_time", ctypes.c_longlong), ("flags", ctypes.c_ulong),
                ("min_ws", ctypes.c_size_t), ("max_ws", ctypes.c_size_t), ("processes", ctypes.c_ulong),
                ("affinity", ctypes.c_size_t), ("priority", ctypes.c_ulong), ("scheduling", ctypes.c_ulong),
                ("io", ctypes.c_ulonglong * 6), ("process_limit", ctypes.c_size_t), ("job_limit", ctypes.c_size_t),
                ("peak_process", ctypes.c_size_t), ("peak_job", ctypes.c_size_t)]
        limits = Limits()
        if not ctypes.windll.kernel32.QueryInformationJobObject(ctypes.c_void_p(self.handle), 9, ctypes.byref(limits),
                ctypes.sizeof(limits), None):  # 9: JobObjectExtendedLimitInformation
            return 0.0
        return limits.peak_job / GB

    def cpu_seconds(self):
        """The CPU time (user and kernel) the job's processes have used, the
        ended ones' too; None when not known."""
        if self.handle is None:
            return None

        class Accounting(ctypes.Structure):
            _fields_ = [("user", ctypes.c_longlong), ("kernel", ctypes.c_longlong),
                ("period_user", ctypes.c_longlong), ("period_kernel", ctypes.c_longlong),
                ("faults", ctypes.c_ulong), ("processes", ctypes.c_ulong), ("active", ctypes.c_ulong),
                ("terminated", ctypes.c_ulong)]
        accounting = Accounting()
        if not ctypes.windll.kernel32.QueryInformationJobObject(ctypes.c_void_p(self.handle), 1, ctypes.byref(accounting),
                ctypes.sizeof(accounting), None):  # 1: JobObjectBasicAccountingInformation
            return None
        return (accounting.user + accounting.kernel) / 1e7  # 100 ns units

    def stop(self):
        """Stops the child and everything it started."""
        if self.handle is not None:
            ctypes.windll.kernel32.TerminateJobObject(ctypes.c_void_p(self.handle), 1)
        else:
            self.child.kill()

    def close(self):
        if self.handle is not None:
            ctypes.windll.kernel32.CloseHandle(ctypes.c_void_p(self.handle))
            self.handle = None


# --- State --------------------------------------------------------------------

def _path(*parts):
    return os.path.join(STATE_DIR, *parts)


class StateLock:
    """The state's own lock, held for a moment while files change."""

    def __enter__(self):
        os.makedirs(_path("running"), exist_ok=True)
        os.makedirs(_path("queue"), exist_ok=True)
        lock = _path("state.lock")
        denied_since = None
        while True:
            try:
                os.close(os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY))
                return self
            except PermissionError:
                # Windows: the lock is being deleted (its holder's __exit__)
                # or a scanner has it open a moment: busy, as FileExistsError.
                # Still denied after LOCK_STALE_SECONDS is a real fault.
                denied_since = denied_since or time.time()
                if time.time() - denied_since > LOCK_STALE_SECONDS:
                    raise
                time.sleep(0.05)
            except FileExistsError:
                denied_since = None
                try:
                    if time.time() - os.path.getmtime(lock) > LOCK_STALE_SECONDS:
                        os.remove(lock)
                        continue
                except OSError:
                    pass
                time.sleep(0.05)

    def __exit__(self, *_):
        try:
            os.remove(_path("state.lock"))
        except OSError:
            pass


def _read(path):
    try:
        with open(path) as handle:
            return json.load(handle)
    except (OSError, ValueError):
        return None


def _write(path, data):
    temp = path + ".tmp"
    with open(temp, "w") as handle:
        json.dump(data, handle)
    _retried(os.replace, temp, path)


def _retried(action, *paths):
    """[action] (os.replace, os.remove) on [paths], tried again for a second
    while Windows says the file is in use: something (a scanner, a reader)
    has it open a moment. A waiter's rename to the back of the queue failed
    so once and ended the waiter (ui's landing, 2026-10-24)."""
    for attempt in range(20):
        try:
            return action(*paths)
        except PermissionError:
            time.sleep(0.05)
    return action(*paths)


## A kind's flags the code alone sets (394 amended (53)): never read from kinds.json nor
## written to it. A kind's flags live in the code's table, never in the state file, since
## waiters of every age read that file: every run wrote its whole row back, 52's
## "uncounted" with it, and a waiter of older code read the flag from the file while
## counting by its own table, so each of its suite_remote takes started past MAX_RUNNING
## (five at 10:13 on 11-14).
CODE_ONLY_KEYS = ("uncounted",)
## Kinds whose max_running the code sets over kinds.json's (TASK 109 3b): every run writes its whole
## row back, so a cap raised in KINDS would never reach a kinds.json that holds the old one.
CODE_CAPPED_KINDS = ("load_check_remote", "import_remote")


def _write_kinds(table):
    """kinds.json written with no row carrying a CODE_ONLY_KEYS flag."""
    _write(_path("kinds.json"), {name: ({key: value for key, value in row.items() if key not in CODE_ONLY_KEYS}
        if isinstance(row, dict) else row) for name, row in table.items()})


def kinds():
    saved = _read(_path("kinds.json")) or {}
    saved = {name: {key: value for key, value in row.items() if key not in CODE_ONLY_KEYS}
        for name, row in saved.items() if isinstance(row, dict)}
    table = {}
    for name, first in KINDS.items():
        row = dict(first, **saved.get(name, {}))
        if name in CODE_CAPPED_KINDS:
            row["max_running"] = first["max_running"]
        if name not in saved and "commit_gb" not in first:
            row["commit_gb"] = round(UNMEASURED_COMMIT_FACTOR * first["ram_gb"], 2)
        # Exclusions the code adds (a bench never beside a soak or a scene) hold over a
        # kinds.json written before them.
        row["excludes"] = sorted(set(first.get("excludes", [])) | set(saved.get(name, {}).get("excludes", [])))
        if not row["excludes"]:
            del row["excludes"]
        # The measure's own estimate (394 amended (27)), over a ram_gb an older
        # heavy_job.py wrote from summed peaks.
        if MEASURE_FIELDS[RAM_MEASURE] in row:
            row["ram_gb"] = row[MEASURE_FIELDS[RAM_MEASURE]]
        table[name] = _split(row, first["ram_gb"])
    for name, row in saved.items():
        table.setdefault(name, _split(dict(row), 0.0))
    return table


def _split(row, floor_gb):
    """A row measured before RAM and commit were told apart (one ram_gb,
    the larger of the two): that was its commit. A GPU kind's RAM is then
    taken as that less its GPU estimate (what it put on the card), never
    under [floor_gb] (its first estimate): trellis_mesh's 28.9 GB was about
    5 GB of RAM and 23.6 on the card. The next run measures both."""
    if "commit_gb" not in row:
        row["commit_gb"] = row["ram_gb"]
        if row.get("gpu"):
            row["ram_gb"] = round(max(floor_gb, row["ram_gb"] - row.get("gpu_gb", 0.0)), 2)
    return row


def _entries(folder):
    """The live entries of running/ or queue/, oldest first; stale ones
    (their process gone, or a running take past TAKE_STALE_SECONDS)
    removed."""
    out = []
    booted = boot_time()
    for name in sorted(os.listdir(_path(folder))):
        if not name.endswith(".json"):
            continue
        entry = _read(_path(folder, name))
        if entry is None:
            continue
        pid = entry.get("pid")
        # Each id with its process's start time, where the entry has one: an
        # id reused by another process is not its holder (394 amended (8)).
        stale = bool(pid) and not alive(pid, entry.get("pid_since"))
        stale = stale or entry.get("queued", booted) < booted  # From before a reboot.
        if folder == "queue" and entry.get("waiter"):
            stale = stale or not alive(entry["waiter"], entry.get("waiter_since"))
        # A take's asker (394 amended (44)): the script that asked, whose
        # waiter may outlive it; with it gone nobody would use the turn.
        gone = folder == "queue" and not stale and asker_gone(entry)
        stale = stale or gone
        # A real adoption (a run of land.sh's, alive) shields a take; the guard
        # (394 amended (37)), its holder named as adopter for older code's
        # check, does not: here the beats decide.
        adopted = not entry.get("guard") and alive(entry.get("adopted_by"), entry.get("adopted_since"))
        if folder == "running" and not entry.get("watched") and not adopted:
            held_since = max(entry.get("started", entry["queued"]), entry.get("beat", 0.0))
            stale = stale or time.time() - held_since > TAKE_STALE_SECONDS
        if stale:
            os.remove(_path(folder, name))
            log("stale", entry["tree"], entry["kind"], "%s dropped%s" % (folder,
                ": its asker, pid %s, is gone (394 amended (44)); waiter pid %s" % (entry["asker"], entry.get("waiter"))
                if gone else ""))
            continue
        if folder == "running" and not entry.get("watched") and measure_attached(entry):
            _write(_path(folder, name), entry)
        # 394 amended (54): a saturn take still under its guard (granted, its land.sh not yet
        # adopting it) is read as waiting on the land lock, whatever its flag: that is what 36's
        # mark means, set at the grant and cleared by the adoption. A take granted by a waiter of
        # older code (before 53, no mark) so stops holding a place for every judge of this code.
        # Set in memory by every judge of this code, and written to the file by the take's own
        # beat or an attach (each writes back the entry read here; release's reading): the same
        # flag 53 sets at the grant. The adoption clears it. (A take is beaten by its own tree's
        # checkout's code, so one granted by older code keeps no mark in its file.)
        if folder == "running" and entry.get("kind") in LOCK_WAIT_KINDS and entry.get("guard") and not entry.get("watched"):
            entry["lock_wait"] = True
        entry["file"] = name
        out.append(entry)
    _note_odd(folder, out)
    if folder == "queue":
        out.sort(key=_order)  # A fronted entry's "order" puts it first (394 amended (25)).
    return out


## main's GATE_REVISION as last read, and when (394 amended (43)).
_main_revision = [None, 0.0]
MAIN_REVISION_EVERY_SECONDS = 600.0


def main_revision():
    """The GATE_REVISION on origin/main (394 amended (43)): read from git at
    most every MAIN_REVISION_EVERY_SECONDS; this code's own if it can't be
    read. HEAVY_JOB_MAIN_REVISION sets it (the test's). A waiter on a
    branch not yet landed runs newer code than main's, and judged by its
    own revision it named every row old (11-12: 300 false "rebase it" lines
    naming revision 38, beside 249 true ones naming 37)."""
    given = os.environ.get("HEAVY_JOB_MAIN_REVISION")
    if given:
        return int(given)
    if _main_revision[0] is not None and time.time() - _main_revision[1] < MAIN_REVISION_EVERY_SECONDS:
        return _main_revision[0]
    found = None
    try:
        shown = subprocess.run(["git", "-C", os.path.dirname(os.path.abspath(__file__)), "show",
            "origin/main:tools/heavy_job.py"], capture_output=True, text=True, timeout=20)
        if shown.returncode == 0:
            match = re.search(r"^GATE_REVISION = (\d+)", shown.stdout, re.M)
            if match:
                found = int(match.group(1))
    except (OSError, subprocess.SubprocessError):
        pass
    _main_revision[0], _main_revision[1] = (found if found is not None else GATE_REVISION), time.time()
    return _main_revision[0]


def older_code(entry):
    """Whether [entry] was written by gate code older than main's: a lower
    GATE_REVISION than origin/main's (main_revision; 394 amended (43): not
    this code's own, which on a branch not yet landed is ahead of main's).
    An entry with none was written before 394 amended (37), by code from
    before 31 (which drops landing takes at 30 minutes) or from 31 to 36
    (which does not): the same on disk, so it is not named (394 amended
    (38)); unrevised() counts them."""
    return "gate" in entry and entry["gate"] < main_revision()


def unrevised(entry):
    """Whether [entry] carries no GATE_REVISION: written before 394 amended
    (37), its code's age unknown (394 amended (38))."""
    return "gate" not in entry


def old_room_takes(running, queue, lock=None):
    """394 amended (64): ([tree (revision), ...], how many) over the landing
    takes (LOCK_WAIT_KINDS) running or queued whose land lock room check is
    older than ROOM_CHECK_REVISION; None with no such take. A take waiting on
    the lock is judged by the revision its own lock_turn last wrote in
    <lock>.waiters/<tree>.json (the checkout's code, which may differ from
    the code that took the gate), else by its entry's; a queued one by its
    entry's. None written (before 394 amended (37)) counts as older."""
    takes = [each for each in running + queue if each["kind"] in LOCK_WAIT_KINDS]
    if not takes:
        return None
    folder = (lock or LAND_LOCK) + ".waiters"
    named = []
    for each in takes:
        gate = each.get("gate")
        if each.get("lock_wait"):
            record = _read(os.path.join(folder, each["tree"] + ".json")) or {}
            gate = record.get("gate", gate)
        if gate is None or gate < ROOM_CHECK_REVISION:
            named.append("%s (%s)" % (each["tree"], "revision unknown" if gate is None else "revision %d" % gate))
    return named, len(takes)


def unbeaten(entry, now=None):
    """Whether [entry], a landing's take (not a run), has gone
    UNBEATEN_SECONDS since its start with no beat and no run adopting it."""
    if entry.get("watched") or not landing_kind(entry["kind"]) or entry.get("beat"):
        return False
    if not entry.get("guard") and entry.get("adopted_by"):
        return False
    return (now or time.time()) - entry.get("started", entry.get("queued", 0.0)) > UNBEATEN_SECONDS


def _where(entry):
    return entry.get("checkout") or "its checkout unknown (written before 394 amended (37))"


def _note_odd(folder, entries):
    """Logs, once each, an entry written by older gate code (old_gate) and a
    landing's take gone unbeaten (unbeaten): the daily summary's counts by
    tree. Under the state lock, as _entries is."""
    odd = []
    for entry in entries:
        if older_code(entry):
            odd.append(("old_gate", entry, "%s, pid %s, gate revision %s, %s; rebase it (394 amended (38))" % (
                folder, entry.get("waiter") if folder == "queue" else entry.get("pid"), entry["gate"], _where(entry))))
        if folder == "queue" and self_waiting(entry):
            odd.append(("self_waiting", entry, "queued from the checkout holding the land lock (%s), pid %s, %s (883 amended)" % (
                lock_owner(LAND_LOCK), entry.get("waiter"), _where(entry))))
        if folder == "running" and unbeaten(entry):
            odd.append(("unbeaten", entry, "held %.0f min, since %s, with no beat from its land lock tries, pid %s, %s" % (
                (time.time() - entry.get("started", 0.0)) / 60, time.strftime("%H:%M", time.localtime(entry.get("started", 0.0))),
                entry.get("pid"), _where(entry))))
    if not odd:
        return
    noted = _read(_path(NOTED_FILE)) or {}
    changed = False
    for event, entry, detail in odd:
        key = "%s:%s:%s" % (event, folder, entry["file"])
        if key in noted:
            continue
        noted[key] = time.time()
        changed = True
        log(event, entry["tree"], entry["kind"], detail)
    if changed:
        day = time.time() - 86400
        _write(_path(NOTED_FILE), {key: when for key, when in noted.items() if when > day})


def asker_of(pid, caller):
    """A take's asker (394 amended (44)): heavy_job.sh's --caller, the script
    that ran `take` and waits on it, when that is a live process other than
    its --pid (whose own death drops the row already) and this waiter. Killing
    that script on Windows leaves heavy_job.sh and this waiter running:
    environment's landing script was stopped at about 23:30 on 11-12 and its
    waiter held its place 11,451 s, reached the head at 01:51 and handed the
    turn to nobody. None for a run (its waiter runs the command itself) or a
    caller that isn't a live process (Git Bash's own id, say)."""
    if not caller:
        return None
    caller = int(caller)
    if caller == os.getpid() or (pid and caller == int(pid)) or not alive(caller):
        return None
    return caller


def asker_gone(entry):
    """Whether [entry], a queue row, names an asker that has died."""
    return bool(entry.get("asker")) and not alive(entry["asker"], entry.get("asker_since"))


def guard_holder(pid, caller):
    """The process a take's guard names (394 amended (37)): its --pid, else
    its caller's (heavy_job.sh passes the shell that ran it: `take` itself
    ends at once, and a dead adopter shields nothing), else this process's
    parent. (pid, its start time) or (None, None)."""
    for each in (pid, caller):
        if each and alive(each):
            return int(each), started_at(each)
    chain = ancestors(os.getpid())
    if len(chain) > 1:
        return chain[1], started_at(chain[1])
    return None, None


def guard(entry, holder, since):
    """[entry], a take, shielded from older code's stale check (394 amended
    (37)): before 31 it dropped a take 30 minutes after its start, beaten or
    not, unless its adopted_by process lived. The holder is named so; new
    code ignores a guard (the beats decide), and older code drops it only
    once the holder has died."""
    if holder:
        entry.update({"adopted_by": holder, "adopted_since": since, "guard": True, "guard_by": holder, "guard_since": since})
    return entry


def _order(entry):
    """A queue entry's place: its "order" when release has fronted it, else
    when it queued (its ticket's leading nanoseconds)."""
    order = entry.get("order")
    if order is not None:
        return order
    head = entry["file"].split("-")[0]
    return int(head) if head.isdigit() else 0


def log(event, tree, kind, detail=""):
    os.makedirs(STATE_DIR, exist_ok=True)
    with open(_path("heavy_jobs.log"), "a") as handle:
        handle.write("%s\t%s\t%s\t%s\t%s\n" % (datetime.datetime.now().isoformat(timespec="seconds"), event, tree, kind, detail))


# --- Commands -----------------------------------------------------------------

## The swap (394 amended (33)): a take of "suite" whose landing saturn would
## run is granted as suite_remote, asked "suite". The probe is the landing's own
## `tools/remote_tests.sh kind`, run in the taker's checkout, at most once a
## minute and only when the row could start as either; PROBE_SECONDS caps it,
## and anything but a prompt "suite_remote" (a hang, an error, no script,
## LAND_LOCAL=1) leaves the row a suite, waiting as before.
PROBE_COMMAND = ["bash", "tools/remote_tests.sh", "kind"]
PROBE_SECONDS = 8.0
PROBE_EVERY_SECONDS = 60.0


def saturn_answers():
    """Whether the landing in this checkout would run on saturn now: True
    only on a prompt "suite_remote" from PROBE_COMMAND."""
    if os.environ.get("LAND_LOCAL"):
        return False
    if PROBE_COMMAND[:2] == ["bash", "tools/remote_tests.sh"] and not os.path.isfile(PROBE_COMMAND[1]):
        return False
    try:
        done = subprocess.run(PROBE_COMMAND, stdin=subprocess.DEVNULL, capture_output=True, text=True,
            timeout=PROBE_SECONDS)
    except (subprocess.TimeoutExpired, OSError):
        return False
    return done.returncode == 0 and done.stdout.strip().splitlines()[-1:] == ["suite_remote"]


## A scene on saturn (978): which trees may (the coordinator's correction 7: whether the kinds
## landed stand as Jeff's OK for every session is his pick 2 on
## C:/dev/review/decisions/saturn-looks.md; his answer is this one line: () none, ("*",) every
## tree, or the trees he names). His answer, 11-25 11:37: A, every tree once the tools have landed.
## G1 landed off (b8b1dcd66); switched on for every tree in a take of its own (TASK 17, the
## coordinator's call of 12-03, after Jeff's own "saturn ok" in perf's session).
SATURN_JOBS_TREES = ("*",)
## Scenes that need what only this PC has: run here whatever the line says (saturn has no
## sound takes; sound_kit_test reads them, the cut runs it here after the sound sync).
HERE_SCENES = ("tests/sound_kit_test.tscn",)
## `tools/remote_jobs.sh available` (978): exit 0 when saturn answers, bounded at 8 s there and
## JOBS_PROBE_SECONDS here; its "no" kept JOBS_NO_SECONDS, its "yes" JOBS_YES_SECONDS
## (the coordinator's correction 4), in saturn_jobs.json.
JOBS_PROBE = ["bash", "tools/remote_jobs.sh", "available"]
JOBS_PROBE_SECONDS = 12.0
JOBS_NO_SECONDS = 300.0
JOBS_YES_SECONDS = 60.0
## The run itself, its scenes appended; its exits: 7 run it here (the line says why), 8 saturn
## did not answer (kept as a "no").
REMOTE_JOBS = ["bash", "tools/remote_jobs.sh", "scene"]
JOBS_HERE_CODE = 7
JOBS_NO_ANSWER_CODE = 8
SCENE_ARG = re.compile(r"^tests/[A-Za-z0-9_]+\.tscn$")
## A scene run's command, its scenes after it (tests/run.sh, 278 amended (6)).
RUN_SH = ["bash", "tests/run.sh"]
## 978 amended (3): a load check's and an import's runs there, their arguments appended, and their
## limit on saturn once admitted (an import twice at 300 s on a first use, the check's 240 s).
REMOTE_LOAD_CHECK = ["bash", "tools/remote_jobs.sh", "load_check"]
REMOTE_IMPORT = ["bash", "tools/remote_jobs.sh", "import"]
REMOTE_TOOL_LIMIT_S = 900
## tools/load_check.sh's command: Godot running this script on the scripts after "--".
LOAD_CHECK_GD = "res://tools/load_check.gd"
SCRIPT_ARG = re.compile(r"^res://[A-Za-z0-9_./-]+\.gd$")
## An import saturn may take: Godot with these flags alone, "--import" and "--path ." among them.
IMPORT_FLAGS = ("--headless", "--audio-driver", "Dummy", "--path", ".", "--import")
## The coordinator's guard on 978 amended (3): an import on saturn leaves this checkout's .godot as
## it was, and tools/remote_jobs.sh then writes this mark in it. The mark stands while it is newer
## than every .godot/editor/filesystem_cache* here: Godot rewrites one at the end of every import's
## scan, gated or not (the cut's, a land script's, the editor's), and no plain run does (12-08 on
## saturn: two imports rewrote it, three load checks and a scene left it), so any import here voids
## it with no code to clear it.
SATURN_IMPORT_MARK = os.path.join(".godot", "imported_on_saturn")
FILESYSTEM_CACHES = os.path.join(".godot", "editor", "filesystem_cache*")
## Kinds whose run here starts no Godot on this checkout's .godot (an import makes its own).
NO_LOCAL_GODOT_KINDS = ("godot_import", "trellis_mesh", "comfy_batch")


def _test_env(name):
    """A test's own value of environment variable [name], honoured only when HEAVY_JOBS_DIR names a
    state folder that is not the real one (as _test_free_gb's); None otherwise."""
    given, folder = os.environ.get(name), os.environ.get("HEAVY_JOBS_DIR")
    if given is None or not folder:
        return None
    try:
        if os.path.normcase(os.path.abspath(folder)) == os.path.normcase(os.path.abspath(REAL_STATE_DIR)) or (
                os.path.exists(folder) and os.path.exists(REAL_STATE_DIR) and os.path.samefile(folder, REAL_STATE_DIR)):
            return None
    except OSError:
        return None
    return given


def saturn_jobs_allowed(tree):
    """Whether [tree]'s scenes may run on saturn (978): SATURN_JOBS_TREES, the one line Jeff's
    answer sets; a test names its own trees (HEAVY_JOB_TEST_SATURN_TREES, comma separated)."""
    trees = SATURN_JOBS_TREES
    given = _test_env("HEAVY_JOB_TEST_SATURN_TREES")
    if given is not None:
        trees = tuple(each for each in given.split(",") if each)
    return "*" in trees or tree in trees


def _saturn_refusal(tree):
    """Why [tree]'s job stays here whatever it is (978): LAND_LOCAL or PSYKINETIC_LOCAL set, or
    the tree not named for saturn; None when saturn may take it."""
    for name in ("LAND_LOCAL", "PSYKINETIC_LOCAL"):
        if os.environ.get(name):
            return "%s is set" % name
    if not saturn_jobs_allowed(tree):
        return "the tree is not named for saturn"
    return None


def _godot_args(command):
    """[command]'s arguments to Godot: past a leading timeout and its seconds, and Godot's path."""
    rest = list(command)
    if rest and os.path.basename(rest[0]).lower() in ("timeout", "timeout.exe"):
        if len(rest) < 3 or not re.match(r"^[0-9]+[smh]?$", rest[1]):
            return None
        rest = rest[2:]
    return rest[1:] if rest else None


def load_check_on_saturn(tree, command, why=None):
    """The scripts of [command] when it is tools/load_check.sh's Godot run and saturn may take it
    (978 amended (3)): `--script res://tools/load_check.gd -- res://x.gd...`, every script a
    res:// path in the checkout. None: run it here; [why], a list, gets the reason when it is
    such a run (as scene_on_saturn's)."""
    args = _godot_args(command)
    if not args or LOAD_CHECK_GD not in args:
        return None
    at = args.index(LOAD_CHECK_GD)
    if at < 1 or args[at - 1] != "--script" or args[at + 1:at + 2] != ["--"]:
        return None
    scripts = args[at + 2:]
    if not scripts or not all(SCRIPT_ARG.match(each) and ".." not in each for each in scripts):
        return None
    said = _saturn_refusal(tree)
    if said is not None:
        if why is not None:
            why.append(said)
        return None
    return scripts


def import_on_saturn(tree, command, why=None):
    """Whether [command] is an import of this checkout saturn may take (978 amended (3)): Godot
    with IMPORT_FLAGS alone, "--import" and "--path ." among them (a leading timeout allowed);
    False: run it here, [why] as load_check_on_saturn's."""
    args = _godot_args(command)
    if not args or "--import" not in args or any(each not in IMPORT_FLAGS for each in args):
        return False
    if "--path" not in args or args[args.index("--path") + 1:args.index("--path") + 2] != ["."]:
        return False
    said = _saturn_refusal(tree)
    if said is not None:
        if why is not None:
            why.append(said)
        return False
    return True


def saturn_import_mark(folder=None):
    """The mark's text (978 amended (3), the coordinator's guard) while this checkout's last import
    ran on saturn: the mark newer than every FILESYSTEM_CACHES file; None otherwise. [folder]: the
    checkout, the command's own (the working folder), or a test's (HEAVY_JOB_TEST_CHECKOUT)."""
    folder = folder or _test_env("HEAVY_JOB_TEST_CHECKOUT") or os.getcwd()
    mark = os.path.join(folder, SATURN_IMPORT_MARK)
    try:
        marked = os.path.getmtime(mark)
        with open(mark) as handle:
            said = handle.read().strip()
    except OSError:
        return None
    for each in glob.glob(os.path.join(folder, FILESYSTEM_CACHES)):
        try:
            if os.path.getmtime(each) >= marked:
                return None
        except OSError:
            pass
    return said or "marked"


def import_here_first(tree, kind, no_queue=False):
    """0 when [kind]'s run here may go on (978 amended (3), the coordinator's guard): it starts no
    Godot here, or this checkout's last import was its own. Else the import runs here first, through
    the gate as godot_import kept here (PSYKINETIC_LOCAL), its line saying why, and the mark goes;
    its exit, or 2, when it fails or cannot run (no GODOT_PATH; under the land lock, where nothing
    waits on the gate, the run goes on with the line alone)."""
    if kind in NO_LOCAL_GODOT_KINDS or kinds().get(kind, {}).get("remote"):
        return 0
    said = saturn_import_mark()
    if said is None:
        return 0
    words = "this checkout was last imported on saturn (%s), so its .godot is stale here" % said
    hand = "PSYKINETIC_LOCAL=1 sh tools/heavy_job.sh run %s godot_import -- \"$GODOT_PATH\" --headless --path . --import" % tree
    if no_queue:
        print("heavy_job: %s %s: %s; it runs on it (the land lock is held: nothing waits on the gate); import here after: %s"
            % (tree, kind, words, hand), file=sys.stderr)
        log("stale", tree, kind, "imported on saturn; run under the lock")
        return 0
    godot = os.environ.get("GODOT_PATH")
    if not godot:
        print("heavy_job: %s %s: %s, and GODOT_PATH is unset: not run; import here first: %s" % (tree, kind, words, hand), file=sys.stderr)
        log("refused", tree, kind, "imported on saturn, no GODOT_PATH")
        return 2
    print("heavy_job: %s %s: %s: importing here first (godot_import, here)" % (tree, kind, words), file=sys.stderr)
    log("stale", tree, kind, "imported on saturn: an import here first")
    saved = os.environ.get("PSYKINETIC_LOCAL")
    os.environ["PSYKINETIC_LOCAL"] = "1"
    command = [godot, "--headless", "--audio-driver", "Dummy", "--path", ".", "--import"]
    try:
        code = run(tree, "godot_import", command)
        if code != 0 and LAST_CHILD_CODE[0] in CRASHED_AT_END:
            # The coordinator's TASK 109 (3): Godot's crash at the end of a finished import is met by
            # one more import, as saturn's runner and a landing's prepare do; the second's exit decides.
            print("heavy_job: %s %s: the import here crashed at its end (exit %s): once more, the second decides"
                % (tree, kind, LAST_CHILD_CODE[0]), file=sys.stderr)
            log("stale", tree, kind, "the import here crashed at its end (exit %s): once more" % LAST_CHILD_CODE[0])
            code = run(tree, "godot_import", command)
    finally:
        if saved is None:
            os.environ.pop("PSYKINETIC_LOCAL", None)
        else:
            os.environ["PSYKINETIC_LOCAL"] = saved
    if code != 0:
        print("heavy_job: %s %s: the import here gave exit %d: not run" % (tree, kind, code), file=sys.stderr)
        return code
    try:
        os.remove(os.path.join(_test_env("HEAVY_JOB_TEST_CHECKOUT") or os.getcwd(), SATURN_IMPORT_MARK))
    except OSError:
        pass
    return 0


def scene_on_saturn(tree, command, why=None):
    """The scenes of [command] when it is a scene run saturn may take (978): `bash tests/run.sh`
    with scenes named (tests/x_test.tscn or --serial, at least one scene, none of HERE_SCENES),
    the tree allowed, neither LAND_LOCAL nor PSYKINETIC_LOCAL set. None: run it here; [why], a
    list, gets the reason when the command is a scene run (the gate's line says which path ran)."""
    if command[:len(RUN_SH)] != RUN_SH:
        return None
    scenes = command[len(RUN_SH):]
    if not all(each == "--serial" or SCENE_ARG.match(each) for each in scenes):
        return None
    if not any(each != "--serial" for each in scenes):
        return None
    said = _saturn_refusal(tree)
    if said is None:
        here = [each for each in scenes if each in HERE_SCENES]
        if here:
            said = "%s needs this PC" % ", ".join(here)
    if said is not None:
        if why is not None:
            why.append(said)
        return None
    return scenes


def saturn_jobs_answer(now=None):
    """Whether saturn answers for a job (978): the kept answer while fresh, else JOBS_PROBE's exit,
    kept. A hang past JOBS_PROBE_SECONDS, an error or no script is a "no"."""
    now = time.time() if now is None else now
    kept = _read(_path("saturn_jobs.json")) or {}
    age = now - kept.get("at", 0.0)
    if kept.get("answer") == "no" and 0 <= age < JOBS_NO_SECONDS:
        return False
    if kept.get("answer") == "yes" and 0 <= age < JOBS_YES_SECONDS:
        return True
    try:
        done = subprocess.run(JOBS_PROBE, stdin=subprocess.DEVNULL, capture_output=True, text=True,
            timeout=JOBS_PROBE_SECONDS)
        answer = done.returncode == 0
    except (subprocess.TimeoutExpired, OSError):
        answer = False
    keep_jobs_answer(answer, now)
    return answer


def keep_jobs_answer(answer, now=None):
    with StateLock():
        _write(_path("saturn_jobs.json"), {"answer": "yes" if answer else "no", "at": time.time() if now is None else now})


def wait_turn(tree, kind, pid, watched, expect_minutes=None, caller=None):
    """Queues, waits to be at the head with room, then moves to running.
    Returns the running entry's file name and the kind whose estimate it
    holds: [kind], or its lean variant (goes_lean). [expect_minutes]: how
    long it says it runs, counted on if it goes past another (backfill)."""
    row = dict(kinds()[kind], kind=kind)
    estimate = kind
    total = total_ram_gb()
    if total is not None and row["ram_gb"] + MARGIN_GB > total:
        print("heavy_job: %s %s wants %.1f + %.0f GB, more than this machine's %.0f GB of RAM: it could never start; "
            "not queued (lower its estimate in kinds.json if that is wrong)" % (tree, kind, row["ram_gb"], MARGIN_GB, total),
            file=sys.stderr)
        log("refused", tree, kind, "%.1f + %.0f GB over %.0f GB of RAM" % (row["ram_gb"], MARGIN_GB, total))
        raise SystemExit(4)
    kept = claim_place(tree, kind)
    queued = time.time()
    # A kept place's queue time is its ticket (394 amended (61)): it sorts where it stood. Its
    # "queued" is now, the old time kept as "ticket": every judge drops an entry queued before
    # the machine's boot (_entries), and a place kept across a reboot is not from before it.
    carried = {"ticket": kept} if kept is not None else {}
    ticket = "%019d-%s-%s.json" % (int(round(kept * 1e9)) if kept is not None else time.time_ns(), tree, pid or os.getpid())
    if kept is not None:
        log("place_kept", tree, kind, "queued again at its place from before the freeze (%s, %.0f min ago) (394 amended (61))" % (
            time.strftime("%H:%M:%S", time.localtime(kept)), (time.time() - kept) / 60.0))
        print("heavy_job: %s %s queued again at its place from before the freeze (queued %s)" % (
            tree, kind, time.strftime("%H:%M:%S", time.localtime(kept))), file=sys.stderr)
    with StateLock():
        # "waiter": this wrapper, which waits for the turn; a take's pid (its
        # holder) may be none, and a queue file whose waiter died is dropped.
        # "expect_s": its --expect, for those behind it to judge its length
        # by (backfill_length, 394 amended (28)). "asker": a take's caller
        # (394 amended (44)), whose death drops the row.
        asker = asker_of(pid, caller) if not watched else None
        asker_since = started_at(asker) if asker else None
        ticket_entry = dict({"tree": tree, "kind": kind, "pid": pid, "pid_since": started_at(pid),
            "waiter": os.getpid(), "waiter_since": started_at(os.getpid()), "queued": queued,
            "gate": GATE_REVISION, "checkout": CHECKOUT, "lock_rule": LOCK_RULE}, **carried,
            **({"expect_s": expect_minutes * 60.0} if expect_minutes is not None else {}),
            **({"asker": asker, "asker_since": asker_since} if asker else {}))
        # A kind that starts past the queue (394 amended (48)) writes its row only once it
        # must wait: till then it is judged as the last row, and nobody else meets it.
        written = kind not in PAST_QUEUE_KINDS
        if written:
            _write(_path("queue", ticket), ticket_entry)
    said = 0.0
    long_logged = False
    timing_logged = False
    # Since when only backfilled jobs have kept this one out (394 amended
    # (18)): its wait from then is the backfill's cost, logged as late. Only
    # while it is first in the queue: a job further back waits on those
    # ahead of it too, and every waiter's late counted the same minutes again.
    held_by_backfill = None
    # Since when it has been out of reach at the head, and whether that was logged (394 amended (57)).
    reach_since = None
    reach_logged = False
    # Since when it has been first in the queue: a long wait is mostly the
    # queue ahead of it, its time at the head what held it alone.
    head_since = None
    # The swap (394 amended (33)): a take of suite only, never under LAND_LOCAL.
    may_swap = kind == "suite" and not watched and not os.environ.get("LAND_LOCAL")
    probed_at, answered = None, False
    swapped = None
    while True:
        sample_memory()  # 394 amended (43): its own lock, before the state lock.
        with StateLock():
            queue = _entries("queue")
            if not written:
                queue = queue + [dict(ticket_entry, file=ticket)]
            running = as_owed(_entries("running"))
            free_gpu, _ = gpu_gb() if row["gpu"] else (None, None)
            if not any(each["file"] == ticket for each in queue):
                # Dropped as stale: its pid is no live Windows process (Git
                # Bash's $$ is not one), so it would wait forever; or the
                # script that asked for the take has died (394 amended (44)).
                why = ("the script that asked for it, pid %s, is gone" % asker if asker and not alive(asker, asker_since)
                    else "pid %s is no live process" % pid)
                print("heavy_job: %s %s: its place in the queue was dropped (%s); not waiting" % (
                    tree, kind, why), file=sys.stderr)
                raise SystemExit(3)
            place = next((i for i, each in enumerate(queue) if each["file"] == ticket), 0) + 1
            table = kinds()
            # Its own estimate as kinds.json has it now (394 amended (24)), its
            # lean variant's once it has gone lean: not the one read when it
            # queued. A scene queued the second one heavy scene raised the
            # kind's estimate to 13.6 GB judged itself by that while the
            # estimate fell to 4.4, and held nine scenes behind it (11-09).
            if kind in table:
                fresh = dict(table[kind], kind=kind) if estimate == kind else lean_row(table, kind)
                if fresh is not None:
                    row = fresh
            free_ram, free_commit = _memory()
            # 394 amended (61): while main is frozen, the kept places' last sight of it moves on (a
            # record lapses PLACE_KEEP_SECONDS after); nothing is held, and the queue is judged as ever.
            if places_kept() and main_frozen():
                touch_places()
            # First in the queue, or every job before it waits on its own
            # kind alone (may_pass): an import is not held behind a suite
            # waiting for a suite. Each judged as it would run at its turn
            # (due_row, 394 amended (27)).
            ahead = [judged_row(table, each, row, running, free_ram, free_commit) for each in queue[:place - 1]]
            # Lean is chosen when it would start, not at its first look (394
            # amended (27)): till then a suite out of reach is judged as its lean
            # row and stays full, so room at its turn starts it full. Chosen at
            # entry, the 10:36 suites (11-10) went lean at 23-25 GB free with a
            # suite running and stayed lean for the two hours to their turns.
            full = row
            if estimate == kind:
                row = due_row(table, {"kind": kind, "queued": queued}, row, running, free_ram, free_commit, row)
            now = time.time()
            if place == 1 and head_since is None:
                head_since = now
                entry = _read(_path("queue", ticket))
                if entry is not None:
                    entry["head_since"] = head_since
                    _write(_path("queue", ticket), entry)
            head, past, past_why, holder = passes_held(row, ahead, running, free_ram, free_commit, table, now,
                backfill_length(row, expect_minutes))
            jumped = False
            if not head and kind in PAST_QUEUE_KINDS:
                # 394 amended (48): past the queue when nothing ahead waits on memory.
                jumped, jump_holder, jump_why = jumps(row, ahead, running, free_ram, free_commit)
                if jumped:
                    head, past, past_why, holder = True, [], "", None
                elif jump_holder is not None:
                    holder, past_why = jump_holder, jump_why
            ok, why = decide(row, running, head, free_ram, free_gpu, free_commit)
            why = at_least(table, row, why)
            if ok and kind in LOCK_WAIT_KINDS and quiet_now(tree):
                ok, why = False, quiet_now(tree)  # 394 amended (73): a landing waits out saturn's quiet window.
            swapped = None
            probe_now = False
            if may_swap and "suite_remote" in table:
                # Judged as suite_remote too; saturn asked only when that
                # row could start, outside the state lock (below).
                remote_row = dict(table["suite_remote"], kind="suite_remote")
                r_head, r_past, _, _ = passes_held(remote_row, ahead, running, free_ram, free_commit, table, now,
                    backfill_length(remote_row, expect_minutes))
                r_ok, _ = decide(remote_row, running, r_head, free_ram, None, free_commit)
                fresh = probed_at is not None and now - probed_at < PROBE_EVERY_SECONDS
                if r_ok and fresh and answered:
                    swapped = remote_row
                    ok, head, past, why = True, r_head, r_past, ""
                elif r_ok and not fresh:
                    probe_now = True
                    ok, why = False, "asking saturn (tools/remote_tests.sh kind)"
            if ok and swapped is None and row is not full:
                estimate = row["estimate"]
                entry = _read(_path("queue", ticket))
                if entry is not None:
                    entry["estimate"] = estimate
                    _write(_path("queue", ticket), entry)
                log("lean", tree, kind, "out of reach %.0f s at %.1f GB free: runs as %s, %.1f GB; at its turn, full %.1f + %.0f GB%s" % (
                    time.time() - queued, free_ram, estimate, row["ram_gb"], full["ram_gb"], MARGIN_GB, measures(full)))
                print("heavy_job: %s %s out of reach (memory held outside the gate): runs lean, as %s (%.1f + %.0f GB)" % (
                    tree, kind, estimate, row["ram_gb"], MARGIN_GB), file=sys.stderr)
            stuck = blockers(row, running)
            if place == 1 and stuck and all(each.get("backfill") for each in stuck):
                held_by_backfill = held_by_backfill or now
            elif stuck or place != 1:
                held_by_backfill = None
            if not ok and head and out_of_reach(row, running, free_ram, free_commit):
                # It keeps its place (a bug in 394 amended (28), release's
                # report): jobs that fit go past it (_passes), and it no
                # longer steps to the back. At 20:37 11-10 a model loaded
                # outside the gate put every queued suite out of reach; each
                # in turn found all ahead out of reach, stepped to the back
                # in the order its waiter looked, and physics and items,
                # queued first, ended 13th and 14th. The step was for waiters
                # from a heavy_job.py older than 10-18's rule, none left.
                # 394 amended (57): said as what holds it, in place of the first rule decide() met
                # ("3 heavy jobs running" for three hours, companions' net, 11-16), and logged once
                # for the daily summary when it has been so REACH_LOG_SECONDS.
                why = reach_why(row, running, free_ram, free_commit)
                reach_since = reach_since or now
                if not reach_logged and now - reach_since >= REACH_LOG_SECONDS:
                    reach_logged = True
                    log("reach", tree, kind, "out of reach %.0f min at the head: %s" % ((now - reach_since) / 60.0, why))
            else:
                reach_since = None
            if not head and holder is not None:
                # The row that holds it (394 amended (28)), not always the
                # head: playtest's tour, 8th, held the scenes behind it while
                # each said it waited on the head, a suite.
                other = ahead[holder]
                _, other_why = decide(other, running, True, free_ram, gpu_gb()[0] if other["gpu"] else None, free_commit)
                other_why = at_least(table, other, other_why)
                why = "%s, waits on: %s" % (holder_name(queue, holder), other_why or "its next look")
                if past_why:
                    why += "; %s" % past_why
            if ok:
                count_passed(queue[:place - 1], ahead, running)
                passed_old_code(tree, kind, queue[:place - 1], ahead, running, free_ram, free_commit)
            if ok and swapped is not None:
                _retried(os.remove, _path("queue", ticket))
                name = "%s-%s-%s.json" % (tree, "suite_remote", pid or os.getpid())
                entry = {"tree": tree, "kind": "suite_remote", "asked": kind, "pid": pid, "pid_since": started_at(pid),
                    "queued": queued, "started": time.time(), "ram_gb": swapped["ram_gb"], "commit_gb": commit_of(swapped),
                    "gpu": False, "using_gb": 0.0, "using_commit_gb": 0.0, "watched": watched, "estimate": "suite_remote",
                    "gate": GATE_REVISION, "checkout": CHECKOUT, **carried}
                if not watched:
                    # 394 amended (37): a swapped take is guarded as any other.
                    guard(entry, *guard_holder(pid, caller))
                if past:
                    entry["backfill"] = {"past": ", ".join("%s %s" % (each["tree"], each["kind"]) for each in past),
                        "due": min(each["due"] for each in past)}
                _write(_path("running", name), entry)
                waited = time.time() - queued
                log("start", tree, "suite_remote", "asked suite, saturn answers (394 amended (33))" + (
                    "; waited %.0f s" % waited if waited >= POLL_SECONDS else "") + "; " + machine_note(free_ram, free_commit, running))
                print("heavy_job: %s suite: saturn answers, taken as suite_remote (the Godot parts on saturn)" % tree,
                    file=sys.stderr)
                return name, "suite_remote"
            if ok:
                if written:
                    _retried(os.remove, _path("queue", ticket))
                if jumped:
                    log("jumped", tree, kind, "past %d queued (394 amended (48)); %s" % (place - 1,
                        machine_note(free_ram, free_commit, running)))
                    JUMPED.add(name_of(tree, kind, pid))
                name = "%s-%s-%s.json" % (tree, kind, pid or os.getpid())
                entry = {"tree": tree, "kind": kind, "pid": pid, "pid_since": started_at(pid), "queued": queued,
                    "started": time.time(), "ram_gb": row["ram_gb"], "commit_gb": commit_of(row), "gpu": row["gpu"], "using_gb": 0.0,
                    "using_commit_gb": 0.0, "watched": watched, "estimate": estimate,
                    "gate": GATE_REVISION, "checkout": CHECKOUT, **carried}
                if not watched:
                    guard(entry, *guard_holder(pid, caller))
                if past:
                    # Gone past these by backfill (394 amended (18)): due
                    # to end before their blockers do.
                    entry["backfill"] = {"past": ", ".join("%s %s" % (each["tree"], each["kind"]) for each in past),
                        "due": min(each["due"] for each in past)}
                    log("backfill", tree, kind, "past %s, waiting on %s due in %.0f s; expects %.0f s" % (
                        entry["backfill"]["past"], "/".join(sorted(set(each.get("kind") for each in stuck_of(past, running)))),
                        entry["backfill"]["due"] - now, backfill_length(row, expect_minutes)))
                if held_by_backfill is not None and now - held_by_backfill >= POLL_SECONDS:
                    log("backfill_late", tree, kind, "waited %.0f s after its blockers ended, on jobs that went past it" % (
                        now - held_by_backfill))
                _write(_path("running", name), entry)
                waited = time.time() - queued
                lean = ", lean" if estimate != kind else ""
                at_head = " (%.0f s of it first in the queue)" % (now - head_since) if head_since is not None else ""
                log("start", tree, kind, ("waited %.0f s%s; " % (waited, at_head) if waited >= POLL_SECONDS else "")
                    + machine_note(free_ram, free_commit, running) + lean)
                if waited >= POLL_SECONDS:
                    print("heavy_job: %s %s starts after waiting %.0f s%s" % (tree, kind, waited, lean), file=sys.stderr)
                return name, estimate
            if not written:
                # It must wait (memory, a bench, a row ahead on memory): queued as any
                # other from here, its place the one it asked for.
                _write(_path("queue", ticket), ticket_entry)
                written = True
        if probe_now:
            answered = saturn_answers()
            probed_at = time.time()
            continue
        waited = time.time() - queued
        if time.time() - said >= 60.0:
            said = time.time()
            print("heavy_job: %s %s waiting %.0f min, %s of %d in the queue: %s (the machine, not this script; heavy_job status shows the rest)" % (
                tree, kind, waited / 60, _ordinal(place), len(queue), why), file=sys.stderr)
        if waited >= LONG_WAIT_SECONDS and not long_logged:
            long_logged = True
            log("waiting", tree, kind, "%.0f s, %s of %d: %s" % (waited, _ordinal(place), len(queue), why))
        if kind in TIMING_KINDS and waited >= TIMING_WAIT_SECONDS and not timing_logged:
            timing_logged = True
            log("timing_wait", tree, kind, "queued %.1f h, %s of %d: %s" % (waited / 3600.0, _ordinal(place), len(queue), TIMING_WAIT_ADVICE))
            print("heavy_job: %s %s queued %.1f h; %s" % (tree, kind, waited / 3600.0, TIMING_WAIT_ADVICE), file=sys.stderr)
        time.sleep(POLL_SECONDS)


def stuck_of(past, running):
    """The running jobs that kept the rows in [past] out."""
    found = []
    for each in past:
        found += [job for job in blockers(each, running) if job not in found]
    return found


def _ordinal(n):
    return "%d%s" % (n, "th" if 10 <= n % 100 <= 20 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th"))


def _take_to_adopt(tree, kind):
    """Whether _adopt_take would find a take for [tree]'s run of [kind] (it
    marks nothing): a scene run inside a tree's own take stays here (978)."""
    with StateLock():
        entries = [entry for entry in _entries("running")
            if kind in (entry["kind"], entry.get("asked")) and not entry.get("watched")]
    if any(entry["tree"] == tree for entry in entries):
        return True
    if not entries:
        return False
    mine = set(ancestors(os.getpid()))
    return any(entry.get("pid") and int(entry["pid"]) in mine for entry in entries)


def _adopt_take(tree, kind):
    """The file name of [tree]'s take of [kind] in running/, or of a take
    of [kind] held by this process's own ancestor whatever its tree (394
    amended (11)), marked adopted by this wrapper (it does not age out
    while this lives), and the kind whose estimate it holds; or (None,
    None)."""
    mine = None
    with StateLock():
        for entry in _entries("running"):
            if kind not in (entry["kind"], entry.get("asked")) or entry.get("watched"):
                continue
            if entry["tree"] != tree:
                if mine is None:
                    mine = set(ancestors(os.getpid()))
                if not entry.get("pid") or int(entry["pid"]) not in mine:
                    continue
            name = entry.pop("file")
            if entry["kind"] != kind:
                # A local suite run inside a take swapped for saturn (394
                # amended (33)): tests/land.ps1, which has no saturn path. It
                # runs here as the suite it asked for, held as a lean suite;
                # the memory watch stops it if that is short.
                lean = lean_row(kinds(), kind) or dict(kinds()[kind], kind=kind)
                entry.update(kind=kind, estimate=lean.get("estimate", kind), ram_gb=lean["ram_gb"], commit_gb=commit_of(lean))
                entry.pop("asked", None)
                log("unswapped", entry["tree"], kind, "a local %s run inside a take saturn was to run" % kind)
            entry["adopted_by"] = os.getpid()
            entry["adopted_since"] = started_at(os.getpid())
            entry.pop("guard", None)
            entry.pop("lock_wait", None)  # 394 amended (36): its landing runs now.
            _write(_path("running", name), entry)
            return name, entry.get("estimate", kind)
    return None, None


def _outer_run():
    """The running entry of the gated run this process was started under
    (HELD_ENV, which `run` gives its command), while that entry stands, or
    None."""
    held = os.environ.get(HELD_ENV, "")
    if not held:
        return None
    with StateLock():
        for entry in _entries("running"):
            if entry["file"] == held:
                return entry
    return None


# 664 amended (2): a windowed Godot opened on Jeff's screen (terrain's shots,
# 2026-10-31 00:02: --position came after the first "--", where the engine
# leaves it to the game). The options the engine reads are those before it.
OFF_SCREEN = "--position 4000,4000 --audio-driver Dummy"


def unseen_problem(command):
    """Why a Godot started straight from [command] (its own words, or under
    timeout) would show on the screen or play aloud: None when it is
    headless, or its engine options (before the first "--" after it) carry
    --position and --audio-driver. A script it runs is not looked into."""
    for i, word in enumerate(command):
        if not re.match(r"godot", os.path.basename(word.replace("\\", "/")), re.I):
            continue
        rest = command[i + 1:]
        engine = rest[:rest.index("--")] if "--" in rest else rest
        names = [option.split("=", 1)[0] for option in engine]
        if "--headless" in names:
            return None
        lacks = [option for option in ("--position", "--audio-driver") if option not in names]
        if not lacks:
            return None
        after = [option for option in lacks if option in [o.split("=", 1)[0] for o in rest]]
        return "a windowed Godot without %s before the first \"--\"%s: add %s right after the Godot exe " \
            "(or pass heavy_job run --visible when Jeff asks to see it)" % (" or ".join(lacks),
            " (%s after it, where the engine ignores it)" % " and ".join(after) if after else "", OFF_SCREEN)
    return None


## The exit code of a run that would have queued while its tree holds the
## land lock (--no-queue-under-lock, 394 amended (31)).
NO_QUEUE_CODE = 6


def lock_owned(tree, owner):
    """Whether the land lock's [owner] is the checkout [tree] by voice's
    holds_lock rules (748 amended (8)), as beat_rank reads them: the same
    name, psykinetic-<owner>, or a side worktree <owner>-<anything> that is
    no tree's own folder."""
    if not tree or not owner:
        return False
    return (owner == tree or tree == "psykinetic-" + owner
        or (tree.startswith(owner + "-") and tree not in tree_folders()))


def _windows_path(folder):
    """A Git Bash path (/c/dev/land.lock) as Windows reads it."""
    drive = re.match(r"^/([a-zA-Z])/(.*)$", folder)
    if drive and os.name == "nt":
        folder = "%s:/%s" % (drive.group(1).upper(), drive.group(2))
    return folder


def _lock_file(folder, name):
    try:
        with open(os.path.join(_windows_path(folder), name), encoding="utf-8") as handle:
            return handle.read().strip()
    except OSError:
        return ""


def lock_owner(folder):
    """The land lock [folder]'s owner, or "" (not held); a Git Bash path
    (/c/dev/land.lock) read as Windows'."""
    return _lock_file(folder, "owner")


def same_checkout(one, other):
    """Whether two checkout paths name one folder (Git Bash's or Windows' form, either case)."""
    if not one or not other:
        return False
    return os.path.normcase(os.path.normpath(_windows_path(one))) == os.path.normcase(os.path.normpath(_windows_path(other)))


## The land lock status reads (883 amended): the real one unless a test points elsewhere.
LAND_LOCK = os.environ.get("PSYKINETIC_LAND_LOCK", "/c/dev/land.lock")


def lock_checkout(folder):
    """The checkout the land lock [folder] was taken from while it is held
    (its owner written), or "": a run from there is that landing's own, by
    whatever name it runs (883 amended)."""
    if not lock_owner(folder):
        return ""
    return _lock_file(folder, "checkout")


def self_waiting(entry, folder=None):
    """Whether queued [entry] was queued from the checkout that holds the land
    lock (883 amended): that landing waits on itself, the lock held by its own
    beat (animation's, 11-15 04:13-04:55: gate and lock as animation-gather,
    land.sh as animation; 41 minutes for every queued tree)."""
    if not str(entry.get("kind", "")).startswith("suite"):
        return False  # A landing's own kinds: a scene queued from there is no landing.
    return same_checkout(entry.get("checkout", ""), lock_checkout(folder or LAND_LOCK))


def run(tree, kind, command, expect_minutes=None, no_queue=False):
    # A gated run inside another (frame_budget.ps1 under a bench script run
    # through the gate) would queue behind its own parent forever: the outer
    # run already holds the room and measures every process under it.
    LAST_CHILD_CODE[0] = None
    outer = _outer_run()
    if outer is not None:
        print("heavy_job: %s %s inside %s's %s run, which holds and measures it; not queued again" % (
            tree, kind, outer["tree"], outer["kind"]), file=sys.stderr)
        log("nested", tree, kind, "inside %s %s" % (outer["tree"], outer["kind"]))
        LAST_CHILD_CODE[0] = subprocess.call(command)
        return shell_code(LAST_CHILD_CODE[0])
    many = many_godot_test(command)
    if many is not None and kind != "net":
        print("heavy_job: %s starts several Godots: run it as net, not %s (394 amended (24))" % (many, kind), file=sys.stderr)
        log("refused", tree, kind, "%s is a net run" % many)
        return 2
    not_sent = []
    # (the kind run there, its command, its arguments, its limit there) when saturn may take it:
    # a scene (978), a load check or an import (978 amended (3)).
    sent = None
    if not no_queue and kind == "scene":
        scenes = scene_on_saturn(tree, command, not_sent)
        if scenes is not None:
            sent = ("scene_remote", REMOTE_JOBS, scenes, int((expect_minutes or kinds()["scene"]["max_expect"]) * 60))
    elif not no_queue and kind == "load_check":
        scripts = load_check_on_saturn(tree, command, not_sent)
        if scripts is not None:
            sent = ("load_check_remote", REMOTE_LOAD_CHECK, scripts, REMOTE_TOOL_LIMIT_S)
    elif not no_queue and kind == "godot_import":
        if import_on_saturn(tree, command, not_sent):
            sent = ("import_remote", REMOTE_IMPORT, [], REMOTE_TOOL_LIMIT_S)
    if sent is not None and _take_to_adopt(tree, kind):
        # 978 (the coordinator's correction 3): a tree holding its own take of the kind runs in it, here.
        log("here", tree, kind, "it runs in this tree's own take of %s" % kind)
        not_sent.append("it runs in this tree's own take of %s" % kind)
        sent = None
    if sent is not None and quiet_now(tree):
        # 394 amended (73): saturn's quiet window. A load check (seconds) runs here; a scene or an import
        # waits to its end, holding nothing, then goes to saturn.
        if sent[0] == "load_check_remote":
            log("here", tree, kind, quiet_now(tree))
            not_sent.append(quiet_now(tree))
            sent = None
        else:
            print("heavy_job: %s %s waits: %s, then on to saturn" % (tree, kind, quiet_now(tree)), file=sys.stderr)
            log("quiet", tree, kind, "waits to the window's end")
            while quiet_now(tree):
                time.sleep(QUIET_LOOK_SECONDS)
            print("heavy_job: %s %s: saturn's quiet window over" % (tree, kind), file=sys.stderr)
    if sent is not None and not saturn_jobs_answer():
        # The switch-on (TASK 17, the coordinator's (6)): saturn not answering, the job runs here
        # through the gate as before, and its line says so.
        log("here", tree, kind, "saturn does not answer")
        not_sent.append("saturn does not answer")
        sent = None
    if not_sent:
        print("heavy_job: %s %s here (%s)" % (tree, kind, "; ".join(not_sent)), file=sys.stderr)
    if sent is not None:
        # 978: on saturn, as its remote kind; its own lines say what ran where.
        remote_kind, remote_command, remote_args, limit = sent
        print("heavy_job: %s %s on saturn (%s, 978)%s" % (tree, kind, remote_kind,
            ": this checkout's .godot is not refreshed by it (a Godot run here through the gate imports here first)"
            if remote_kind == "import_remote" else ""), file=sys.stderr)
        code = run(tree, remote_kind, remote_command + ["--tree", tree, "--limit", str(limit), "--"] + remote_args)
        if code not in (JOBS_HERE_CODE, JOBS_NO_ANSWER_CODE):
            return code
        if code == JOBS_NO_ANSWER_CODE:
            keep_jobs_answer(False)
        log("here", tree, kind, "saturn's run gave exit %d: run here" % code)
        print("heavy_job: %s %s here (saturn's run gave exit %d)" % (tree, kind, code), file=sys.stderr)
    stale = import_here_first(tree, kind, no_queue)
    if stale:
        return stale
    restarts = 0
    while True:
        adopted, estimate = _adopt_take(tree, kind)
        if adopted is not None:
            name = adopted
            print("heavy_job: %s %s inside this tree's take, measured as a run" % (tree, kind), file=sys.stderr)
        elif no_queue:
            # 394 amended (31): land.sh holding the land lock with no take to adopt
            # queued at the gate with main locked (perf 09:45-10:12, animation
            # 11:04-11:22, 11-11: their takes dropped while they waited on the lock).
            print("heavy_job: %s %s: %s and has no take of %s to run in: not queued "
                "(never queue at the gate holding the lock: release the lock, take the gate, then the lock again%s)"
                % (tree, kind, no_queue if isinstance(no_queue, str) else "this tree holds the land lock", kind,
                    "; the gate take, the lock and PSYKINETIC_TREE are one name, 883 amended" if isinstance(no_queue, str) else ""),
                file=sys.stderr)
            log("refused", tree, kind, "holding the land lock with no take to adopt%s" % (
                " (%s)" % no_queue if isinstance(no_queue, str) else ""))
            return NO_QUEUE_CODE
        else:
            name, estimate = wait_turn(tree, kind, os.getpid(), True, expect_minutes)
        started = time.time()
        row = kinds()[kind] if estimate == kind else (lean_row(kinds(), kind) or kinds()[kind])
        # A soak below normal priority, and what it starts with it (Windows
        # gives a below-normal process's children its class). Every other kind
        # at Normal, named, whatever class its caller has: a session started
        # below normal (12-14, the logon task's default) gave a landing's suite
        # its own class.
        flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS" if row.get("below_normal") else "NORMAL_PRIORITY_CLASS", 0)
        said_env = {}
        if row.get("remote"):
            # TASK 109 3c: tools/remote_jobs.sh tees saturn's lines here; status reads its queue line.
            said_env[REMOTE_SAID_ENV] = remote_said_path(os.getpid())
            try:
                os.makedirs(os.path.dirname(said_env[REMOTE_SAID_ENV]), exist_ok=True)
                os.remove(said_env[REMOTE_SAID_ENV])
            except OSError:
                pass
        child = subprocess.Popen(command, env=dict(os.environ, **{HELD_ENV: name, KIND_ENV: estimate}, **said_env), creationflags=flags)
        job = Job(child)
        peak, low, stopped, long_logged = 0.0, 0, False, False
        short_of = ""
        gpu_peak, commit_peak, at_once = 0.0, 0.0, 0.0
        # What held the memory at its peak (394 amended (10)): the listing
        # taken when the commit last rose past the one before.
        listed, listed_gb, listed_at = [], 0.0, 0.0
        limit = limit_seconds(row, expect_minutes)
        samples, ended = [(started, job.cpu_seconds())], None
        while child.poll() is None:
            time.sleep(WATCH_SECONDS)
            sample_memory()  # 394 amended (43)
            using, committed, peaks, top = job.memory()
            peak = max(peak, using, peaks)
            at_once = max(at_once, using, top)
            if os.name == "nt" and committed >= listed_gb + PEAK_LIST_STEP_GB and time.time() - listed_at >= PEAK_LIST_SECONDS:
                listed, listed_gb, listed_at = job.listing(), committed, time.time()
            commit_peak = max(commit_peak, committed, job.peak_gb())
            if row["gpu"]:
                _, used = gpu_gb()
                gpu_peak = max(gpu_peak, used or 0.0)
            now = time.time()
            samples.append((now, job.cpu_seconds()))
            while len(samples) > 2 and samples[1][0] <= now - HUNG_SECONDS:
                samples.pop(0)  # Keeps one sample at or past the window's start.
            idle, share = hung(samples, now, started)
            with StateLock():
                entry = _read(_path("running", name))
                if entry is not None:
                    entry["using_gb"] = using
                    entry["using_commit_gb"] = committed
                    entry["limit_s"] = limit
                    entry["cpu_share"] = share
                    _write(_path("running", name), entry)
                running = _entries("running")
            if limit is not None and now - started >= limit:
                ended = ("overrun", "over its limit of %.0f min (%s)" % (limit / 60,
                    "--expect" if expect_minutes is not None else "its kind's max_minutes" if row.get("fixed_limit")
                    else "%g x its kind's median run, or its max_minutes" % OVERRUN_FACTOR))
            elif idle and not row["gpu"] and not row.get("remote"):
                ended = ("hung", "hung: %.1f%% of a core the last %.0f min" % (share * 100, HUNG_SECONDS / 60))
            if ended is not None:
                job.stop()
                child.wait()
                break
            if not long_logged and time.time() - started >= LONG_HOLD_SECONDS:
                long_logged = True
                log("long", tree, kind, "still running after %.0f min" % (LONG_HOLD_SECONDS / 60))
                print("heavy_job: %s %s has held the gate %.0f min" % (tree, kind, LONG_HOLD_SECONDS / 60), file=sys.stderr)
            free, free_commit = _memory()
            short = short_of_memory(free, free_commit)
            low = low + 1 if short else 0
            if (adopted is None and low >= LOW_WATCHES and entry is not None and should_stop(entry, running, free, free_commit)
                    and child.poll() is None):
                short_of = short
                job.stop()
                child.wait()
                stopped = True
                break
        commit_peak = max(commit_peak, job.peak_gb())
        # What the command left running (a test's server or client whose
        # script was killed) would go on using the machine outside the gate.
        left = job.processes()
        if left:
            job.stop()
            log("left", tree, kind, "%d processes still running when it ended: stopped" % left)
        job.close()
        if said_env:
            try:
                os.remove(said_env[REMOTE_SAID_ENV])
            except OSError:
                pass
        code = child.returncode
        duration = time.time() - started
        with StateLock():
            if adopted is None:
                try:
                    os.remove(_path("running", name))
                except OSError:
                    pass
            else:
                # The take is its holder's to release; with nothing in it
                # measured, it owes its whole estimate again.
                entry = _read(_path("running", name))
                if entry is not None:
                    entry["using_gb"] = 0.0
                    entry["using_commit_gb"] = 0.0
                    entry.pop("adopted_by", None)
                    entry.pop("adopted_since", None)
                    # Its guard back (394 amended (37)): no gap in which older
                    # code's check finds it unshielded.
                    guard(entry, entry.get("guard_by") if alive(entry.get("guard_by"), entry.get("guard_since")) else None,
                        entry.get("guard_since"))
                    _write(_path("running", name), entry)
            if not stopped and ended is None and (peak > 0.0 or commit_peak > 0.0 or code == 0):
                table = _read(_path("kinds.json")) or {}
                saved = dict(kinds()[estimate])
                if peak > 0.0:
                    record_ram(saved, at_once, peak)
                    if saved["gpu"] and gpu_peak > 0.0:
                        saved["gpu_gb"] = updated_estimate(saved["gpu_gb"], gpu_peak)
                if commit_peak > 0.0:
                    saved["commit_gb"] = updated_estimate(commit_of(saved), commit_peak)
                    saved["last_commit_gb"] = round(commit_peak, 2)
                if code == 0 and expect_minutes is None:
                    # Clean runs only, and no declared soak, set the limit.
                    saved["runs_s"] = (saved.get("runs_s", []) + [round(duration, 1)])[-RUN_HISTORY:]
                table[estimate] = saved
                _write_kinds(table)
        if ended is not None:
            log(ended[0], tree, kind, "stopped after %.0f min, %s; peak %.1f GB" % (duration / 60, ended[1], peak))
            print("heavy_job: %s %s stopped after %.0f min, %s; if it is meant to run longer, pass --expect MIN "
                "(heavy_job run %s %s --expect MIN -- ...)" % (tree, kind, duration / 60, ended[1], tree, kind), file=sys.stderr)
            return STOPPED_CODE
        if not stopped:
            crashed = code in CRASHED_AT_END
            log("done", tree, kind, "exit %s%s, %.0f s, peak %.1f GB, commit %.1f GB, working set at once %.1f GB%s" % (
                code, " (crashed at its end)" if crashed else "", duration, peak, commit_peak, at_once,
                ", lean" if estimate != kind else ""))
            if crashed:
                print("heavy_job: %s %s: the command crashed at its end (exit %s, %d to a shell); not stopped by the gate, "
                    "whose stop always says \"stopped after\"%s" % (tree, kind, code, shell_code(code),
                    "; an import's second run decides" if kind == "godot_import" else ""), file=sys.stderr)
            LAST_CHILD_CODE[0] = code
            if name in JUMPED and duration >= JUMP_LONG_SECONDS:
                log("jump_long", tree, kind, "ran %.0f s after starting past the queue, over %d s (394 amended (49))" % (
                    duration, JUMP_LONG_SECONDS))
            keep_listing(tree, kind, listed, listed_gb, commit_peak)
            return shell_code(code)
        restarts += 1
        under = "free commit under %.0f GB" % COMMIT_STOP_GB if short_of == "commit" else "free RAM under %.0f GB" % MARGIN_GB
        log("stopped", tree, kind, "%s after %.0f s (peak %.1f GB); restart %d of %d" % (
            under, duration, peak, restarts, MAX_RESTARTS))
        print("heavy_job: %s %s stopped: %s, the newest job; queued again" % (tree, kind, under), file=sys.stderr)
        if restarts > MAX_RESTARTS:
            return 75


def keep_listing(tree, kind, listed, listed_gb, commit_peak):
    """Prints a run's processes at its commit peak (394 amended (10)) and
    keeps them in peaks/<tree>-<kind>.txt, the last run's."""
    if not listed:
        return
    lines = ["heavy_job: %s %s at its commit peak (listed at %.1f GB of %.1f GB), private / working set GB:" % (
        tree, kind, listed_gb, commit_peak)]
    lines += ["  %5.2f %5.2f  %s" % each for each in listed if each[0] >= 0.05]
    print("\n".join(lines), file=sys.stderr)
    os.makedirs(_path("peaks"), exist_ok=True)
    with open(_path("peaks", "%s-%s.txt" % (tree, kind)), "w") as handle:
        handle.write("%s\n%s\n" % (datetime.datetime.now().isoformat(timespec="seconds"), "\n".join(lines)))


def take(tree, kind, pid, caller=None):
    outer = _outer_run()
    if outer is not None:
        print("heavy_job: %s %s inside %s's %s run, which holds it; nothing taken" % (
            tree, kind, outer["tree"], outer["kind"]))
        return 0
    if stray_refused(tree, kind):
        return 2
    name, estimate = wait_turn(tree, kind, pid, False, caller=caller)
    if estimate in LOCK_WAIT_KINDS:
        _mark_lock_wait(name)
    print("heavy_job: %s %s taken%s" % (tree, kind, " (on saturn, as suite_remote)" if estimate == "suite_remote" and kind != estimate
        else " (lean, as %s)" % estimate if estimate != kind else ""))
    return 0


def _mark_lock_wait(name):
    """The take just granted, running/[name], waits on the land lock (394 amended (36))
    until land.sh adopts it. Found by its file, not by an "adopted_by" test (394 amended
    (53)): 37's guard names an adopter on every take as it is granted, so that test
    skipped them all, no take was marked from 37 on, and every take waiting on the lock
    counted (ui's at 09:19 on 11-14; five at 10:13)."""
    with StateLock():
        entry = _read(_path("running", name)) if name else None
        if entry is not None and not entry.get("watched"):
            entry["lock_wait"] = True
            _write(_path("running", name), entry)


def lock_turn(tree, lock, free):
    """A land lock try by [tree] (394 amended (36); tools/bench_lock.sh, the land lock's
    take): recorded beside [lock] (<lock>.waiters/<tree>.json: since, the start
    of its landing take or of its first try; last, now) and its take beaten
    (beat). With [free] (the lock free or stale), 0 when it may take the lock
    by lock_order, else 1 with why on stdout."""
    try:
        beat(tree)
    except Exception as error:  # noqa: BLE001
        # A fault in the beat never costs the landing its turn (394 amended (37), with (36)):
        # told in the gate's log, as beat_gate tells one, and the try goes on.
        log("beat_failed", tree, "-", "lock_turn's beat: %s: %s" % (type(error).__name__, error))
    folder = lock + ".waiters"
    os.makedirs(folder, exist_ok=True)
    now = time.time()
    with StateLock():
        running = _entries("running")
    takes = [each for each in running if not each.get("watched") and landing_kind(each["kind"])]
    own, mine = tree_folders(), set(ancestors(os.getpid())) if takes else set()
    ranked = sorted((rank, place) for place, rank in enumerate(beat_rank(each, tree, own, mine) for each in takes)
        if rank is not None)
    entry = takes[ranked[0][1]] if ranked else None
    waiters = {}
    for name in os.listdir(folder):
        if not name.endswith(".json"):
            continue
        record = _read(os.path.join(folder, name))
        if record is None:
            continue
        if now - record.get("last", 0.0) > 4 * LOCK_LIVE_SECONDS:
            try:
                os.remove(os.path.join(folder, name))
            except OSError:
                pass
            continue
        waiters[name[:-len(".json")]] = record
    mine_record = dict(waiters.get(tree, {}))
    mine_record["since"] = entry["started"] if entry is not None else mine_record.get("since", now)
    mine_record["last"] = now
    mine_record["gate"] = GATE_REVISION  # 394 amended (64): the code judging this waiter's room.
    fits, short = True, 0.0
    if entry is not None and entry.get("lock_wait"):
        free_ram, free_commit = _memory()
        # 394 amended (63): as_owed over every take first, then this one left out. Leaving it out
        # first made the next-oldest waiter the head, owing its whole reservation: each waiter was
        # charged another's on top of its own, and with two or more on a free lock every one of
        # them needed the margin and two reservations (11-16 from 21:08:28, the lock free, the head
        # perf-ports 1.0 to 1.5 GB "short" at 10.3 GB free, twenty landings behind; and 17:06).
        others = [each for each in as_owed(running) if each["file"] != entry["file"]]
        room = free_ram - reserved_gb(others)
        short = entry["ram_gb"] + MARGIN_GB - room
        fits = short <= 0 and (free_commit is None
            or free_commit - reserved_commit_gb(others) >= commit_of(entry) + COMMIT_MARGIN_GB)
    if fits:
        mine_record.pop("unfed_since", None)
        mine_record.pop("short_logged", None)
    elif free:
        mine_record.setdefault("unfed_since", now)
        # 394 amended (63): a free lock nobody takes is explained in the lock's own log, at the
        # first refusal for room and then at most every LOCK_SHORT_LOG_SECONDS.
        if now - mine_record.get("short_logged", 0.0) >= LOCK_SHORT_LOG_SECONDS:
            mine_record["short_logged"] = now
            try:
                with open(lock + ".log", "a") as handle:
                    handle.write("%s kept for %s: free, and %.1f GB short of its %s's %.1f GB reservation (free RAM %.1f GB, "
                        "margin %.0f GB, %.1f GB owed to others) (394 amended (63))\n" % (time.strftime("%Y-%m-%d %H:%M:%S",
                        time.localtime(now)), tree, max(short, 0.0), entry["kind"], entry["ram_gb"], free_ram, MARGIN_GB,
                        reserved_gb(others)))
            except OSError:
                pass
    waiters[tree] = mine_record
    _write(os.path.join(folder, tree + ".json"), mine_record)
    if not free:
        return 0
    go, why, passed = lock_order(waiters, tree, now, fits)
    if not go:
        if not fits:
            why = "no room yet: %.1f GB short of %s's %.1f GB reservation; the lock kept for you (394 amended (36))" % (
                max(short, 0.0), entry["kind"], entry["ram_gb"])
        print("land lock: " + why)
        return 1
    for each in passed:
        log("passed", tree, entry["kind"] if entry is not None else "-",
            "took the free land lock past %s, which had no room for %.0f s (394 amended (36))" % (
                each, now - waiters[each]["unfed_since"]))
    return 0


def attach(tree, kind, pid):
    """Process [pid], started under [tree]'s take of [kind], measured as
    the take's from now on (394 amended (20))."""
    if _outer_run() is not None:
        print("heavy_job: %s %s inside a run, which measures its whole tree; nothing attached" % (tree, kind))
        return 0
    if not alive(pid):
        print("heavy_job: no process %s to attach" % pid, file=sys.stderr)
        return 1
    with StateLock():
        for entry in _entries("running"):
            if entry["tree"] == tree and kind in (entry["kind"], entry.get("asked")) and not entry.get("watched"):
                name = entry.pop("file")
                attached = [each for each in entry.get("attached", []) if each.get("pid") != int(pid)]
                entry["attached"] = attached + [{"pid": int(pid), "since": started_at(pid)}]
                measure_attached(entry)
                _write(_path("running", name), entry)
                log("attach", tree, kind, "pid %s, %.1f GB commit now" % (pid, entry.get("using_commit_gb", 0.0)))
                print("heavy_job: %s %s: pid %s measured as the take's" % (tree, kind, pid))
                return 0
    print("heavy_job: %s holds no %s take to attach to" % (tree, kind), file=sys.stderr)
    return 1


def record_attached(kind, entry):
    """[kind]'s row in kinds.json after a take whose attached processes
    peaked as [entry] says (394 amended (20)): RAM and commit as a run's
    peaks set them. Nothing when none was measured."""
    peak, peak_commit = entry.get("attached_peak_gb", 0.0), entry.get("attached_peak_commit_gb", 0.0)
    if peak <= 0.0 and peak_commit <= 0.0:
        return
    table = _read(_path("kinds.json")) or {}
    saved = dict(kinds()[kind])
    if peak > 0.0:
        record_ram(saved, entry.get("attached_once_gb", peak), peak)
    if peak_commit > 0.0:
        saved["commit_gb"] = updated_estimate(commit_of(saved), peak_commit)
        saved["last_commit_gb"] = round(peak_commit, 2)
    table[kind] = saved
    _write_kinds(table)


def release(tree, kind):
    outer = _outer_run()
    if outer is not None:
        # What a take inside a run "took" was the run's own entry.
        print("heavy_job: %s %s inside %s's %s run; nothing to release" % (tree, kind, outer["tree"], outer["kind"]))
        return 0
    with StateLock():
        for entry in _entries("running"):
            if entry["tree"] == tree and kind in (entry["kind"], entry.get("asked")) and not entry.get("watched"):
                # A swapped take (394 amended (33)) released by the kind it asked for.
                owner = main_frozen() if any(each in FROZEN_PASSED_KINDS for each in (entry["kind"], entry.get("asked"))) else ""
                kept = bool(owner) and owner != tree and not lock_taken_since(tree, float(entry.get("started", 0.0)))
                if kept:
                    # 394 amended (61): given back to a freeze before it reached the lock; its place kept.
                    keep_place(tree, entry, owner)
                    log("place", tree, entry["kind"], "given back to %s's freeze; its place (queued %s) kept for its next take" % (
                        owner, time.strftime("%H:%M:%S", time.localtime(float(entry["queued"])))))
                os.remove(_path("running", entry["file"]))
                record_attached(entry["kind"], entry)
                attached = (", attached peak %.1f GB, commit %.1f GB" % (entry.get("attached_peak_gb", 0.0),
                    entry.get("attached_peak_commit_gb", 0.0))) if entry.get("attached") else ""
                log("done", tree, entry["kind"], "released after %.0f s%s" % (time.time() - entry["started"], attached))
                print("heavy_job: %s %s released%s" % (tree, entry["kind"], "; main frozen by %s: its place in the queue "
                    "kept for its next take (394 amended (61))" % owner if kept else ""))
                return 0
    print("heavy_job: %s holds no %s" % (tree, kind), file=sys.stderr)
    return 1


def tree_folders():
    """The trees' own folder names, tests/port_offsets.txt's (each has a line)."""
    try:
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tests", "port_offsets.txt"),
                encoding="utf-8") as handle:
            return {line.split()[0] for line in handle if line.strip() and not line.startswith("#")}
    except OSError:
        return set()


def beat_rank(entry, owner, own, mine):
    """How near a take [entry] is to the land lock's [owner] (394 amended
    (31), voice's holds_lock rules of 748 amended (8)): 0 its tree is the
    owner; 1 its holder is an ancestor of this process ([mine], ids); 2
    psykinetic-<owner> (release's checkout takes the lock as "release"); 3
    a side worktree <owner>-<anything> that is no tree's own folder ([own]:
    ui-design is no side of ui); None, not the owner's."""
    tree = entry["tree"]
    if tree == owner:
        return 0
    if entry.get("pid") and int(entry["pid"]) in mine:
        return 1
    if tree == "psykinetic-" + owner:
        return 2
    if tree.startswith(owner + "-") and tree not in own:
        return 3
    return None


# 394 amended (35): a landing's take first clears its checkout of untracked files
# that origin/main tracks. An import writes a script's .gd.uid or an image's
# .import before the tree that made it commits it; the landing's rebase onto main
# then stops ("untracked working tree files would be overwritten") at its turn,
# after hours queued (buildings' and ui's fronted takes, 11-12 02:18, ended in
# seconds on tests/tour/tours/fish_click.gd.uid). Off in the gate's own test,
# which sets it on for its own checks in a scratch repository.
STRAY_CHECK = True
STRAY_GENERATED = (".uid", ".import")


def stray_tracked(cwd=None):
    """Untracked files in the checkout at [cwd] that origin/main tracks, as
    (removed, refused): generated kinds (STRAY_GENERATED) deleted here, the rest
    left alone. ([], []) when it isn't a checkout or has no origin/main."""
    def git(*args):
        done = subprocess.run(["git"] + list(args), cwd=cwd, capture_output=True, timeout=60)
        return done.stdout.decode("utf-8", "replace").split("\0") if done.returncode == 0 else None
    try:
        tracked = git("ls-tree", "-r", "-z", "--name-only", "origin/main")
        untracked = git("ls-files", "-z", "--others", "--exclude-standard")
        top = git("rev-parse", "--show-toplevel")
    except (OSError, subprocess.SubprocessError):
        return [], []
    if tracked is None or untracked is None or top is None:
        return [], []
    top = top[0].strip()
    both = sorted(set(path for path in untracked if path) & set(path for path in tracked if path))
    removed, refused = [], []
    for path in both:
        if path.endswith(STRAY_GENERATED):
            try:
                os.remove(os.path.join(top, path))
                removed.append(path)
            except OSError:
                refused.append(path)
        else:
            refused.append(path)
    return removed, refused


def stray_refused(tree, kind):
    """For a landing kind: clear the checkout's stray generated files, naming
    each; True (and the names said) when any other untracked file main tracks
    stands in the way, so the take is refused before it queues."""
    if not STRAY_CHECK or not landing_kind(kind):
        return False
    removed, refused = stray_tracked()
    for path in removed:
        print("heavy_job: removed the untracked %s, which origin/main tracks (a generated file; 394 amended (35))" % path,
            file=sys.stderr)
        log("stray", tree, kind, "removed %s" % path)
    if not refused:
        return False
    print("heavy_job: %s %s not queued: untracked files here that origin/main tracks would stop the rebase onto main; "
        "move or delete them, then queue again (394 amended (35)):\n  %s" % (tree, kind, "\n  ".join(refused)), file=sys.stderr)
    log("refused", tree, kind, "untracked files main tracks: %s" % ", ".join(refused))
    return True


def landing_kind(kind):
    """Whether [kind] is a landing's (suite, or a suite_* kind of its own such
    as a remote landing's): the takes land_lock.sh beats."""
    return kind == "suite" or kind.startswith("suite_")


def beat(owner, kind=None):
    """The take of [kind] (None: any landing_kind) held by the land lock's
    [owner] (beat_rank: the nearest) marked alive now (394 amended (31)):
    its TAKE_STALE_SECONDS count from here. 0 if one was found, else 1. A
    run is watched and never goes stale so; nothing to beat."""
    if os.environ.get("HEAVY_JOB_BEAT_BREAK"):
        raise RuntimeError("HEAVY_JOB_BEAT_BREAK set (heavy_job_test's failed beat)")
    with StateLock():
        takes = [each for each in _entries("running") if not each.get("watched")
            and (each["kind"] == kind if kind else landing_kind(each["kind"]))]
        own, mine = tree_folders(), set(ancestors(os.getpid())) if takes else set()
        ranked = sorted((rank, place) for place, rank in enumerate(beat_rank(each, owner, own, mine) for each in takes)
            if rank is not None)
        if not ranked:
            return 1
        entry = takes[ranked[0][1]]
        name = entry.pop("file")
        entry["beat"] = time.time()
        _write(_path("running", name), entry)
        return 0


def holds(tree, kind):
    """Whether [tree] holds a [kind] now (a take, or a run going): a script
    called inside it (land.sh, under its session's take) does not queue
    again. As a run adopts a take (394 amended (11)), one of [kind] held by
    this process's own ancestor counts whatever tree it is named for: land.sh
    asks this to choose between suite and suite_remote, and a landing script
    that took suite under another name must not be sent to queue again for
    suite_remote while it holds the land lock."""
    with StateLock():
        # A swapped take (394 amended (33)) holds the kind it asked for too.
        entries = [entry for entry in _entries("running") if kind in (entry["kind"], entry.get("asked"))]
    if any(entry["tree"] == tree for entry in entries):
        return True
    if not entries:
        return False
    mine = set(ancestors(os.getpid()))
    return any(entry.get("pid") and int(entry["pid"]) in mine for entry in entries)


def queue_reasons(queue, running, free_ram, free_commit, free_gpu, now=None):
    """Each queued entry's reason, as its waiter's next look would judge it
    (wait_turn's passes and decide, read only): "may start at its next look",
    or "waits: " and what holds it; one behind a head names that head and
    what the head waits on (394 amended (26)). Since 394 amended (28) it
    names the row that holds it, the head or one further on ("behind <tree>
    <kind> (<n>th in the queue)"), and judges each by its waiter's --expect."""
    table = kinds()
    now = time.time() if now is None else now
    out = []
    for place, entry in enumerate(queue):
        # A kind the table lacks (a kinds.json older than the entry): judged as a suite, the heaviest.
        default = dict(table.get(entry["kind"]) or KINDS.get(entry["kind"]) or table["suite"])
        row = judged_row(table, entry, default, running, free_ram, free_commit, now=now)
        ahead = [judged_row(table, each, default, running, free_ram, free_commit, now=now) for each in queue[:place]]
        head, past, past_why, holder = passes_held(row, ahead, running, free_ram, free_commit, table, now, backfill_length(row))
        ok, why = decide(row, running, head, free_ram, free_gpu if row["gpu"] else None, free_commit)
        if ok:
            out.append("may start at its next look" + (" (past %s by backfill)" % ", ".join(
                "%s %s" % (each["tree"], each["kind"]) for each in past) if past else ""))
        elif not head and holder is not None:
            other = ahead[holder]
            _, other_why = decide(other, running, True, free_ram, free_gpu if other["gpu"] else None, free_commit)
            other_why = at_least(table, other, other_why)
            out.append("waits: behind %s, which waits on: %s%s" % (holder_name(queue, holder),
                other_why or "its next look", "; " + past_why if past_why else ""))
        elif head and out_of_reach(row, running, free_ram, free_commit):
            # 394 amended (57): what holds it, not the first rule decide() met.
            out.append("waits: %s" % reach_why(row, running, free_ram, free_commit))
        else:
            out.append("waits: %s" % at_least(table, row, why))
        if not ok and row.get("kind") == "bench":
            out[-1] += bench_wait(row, ahead, running, table, now, free_ram, free_commit)
        if not ok and old_code_passable(row, running, free_ram, free_commit):
            # 394 amended (55): its own waiter judges it by its old rules; newer rows pass it.
            out[-1] += "; old code%s (%s): rebase %s; newer rows pass it" % (
                " at the head" if place == 0 else "", old_code_why(entry), _where(entry))
        if not ok and row.get("kind") in TIMING_KINDS and now - float(entry.get("queued", now)) >= TIMING_WAIT_SECONDS:
            out[-1] += "; queued %.1f h, %s" % ((now - float(entry["queued"])) / 3600.0, TIMING_WAIT_ADVICE)
    return out


def bench_wait(row, ahead, running, table, now, free_ram, free_commit):
    """A queued bench's wait on the landings ahead of it, for its status line
    (394 amended (40)): "; after N landings ahead, about M min", so its tree
    sees a bench behind a convoy and may pull it; "" with none ahead."""
    dues = ahead_dues(ahead, running, table, now, free_ram, free_commit)
    at, _, counted = head_due(row, ahead, dues, running, table, now, free_ram, free_commit)
    landings = sum(count for kind, count in counted.items() if landing_kind(kind))
    if not landings or at is None:
        return ""
    return "; after %d landing%s ahead, about %.0f min" % (landings, "" if landings == 1 else "s", (at - now) / 60.0)


def status():
    """Running and queued jobs and free memory. Since 394 amended (26) each
    line ends with what explains a wait: what each running job is still
    owed of its estimate, and each queued row's reason, the gate's own
    decide/passes answer for it at this moment (what its waiter sees). The
    state is read under the lock as before and judged after letting it go:
    status never writes it, so it can't stall a waiter. Earlier text of each
    line is unchanged (scripts read it); the reason comes after "; "."""
    with StateLock():
        running = as_owed(_entries("running"))
        queue = _entries("queue")
    free_gpu, used_gpu = gpu_gb()
    free_ram, free_commit = _memory()
    print("free RAM %.1f GB (margin %.0f GB), commit %s, GPU %s; owed to running jobs: RAM %.1f GB, commit %.1f GB" % (
        free_ram, MARGIN_GB,
        "%.1f GB free (margin %.0f GB)" % (free_commit, COMMIT_MARGIN_GB) if free_commit is not None else "unknown",
        "%.1f GB free" % free_gpu if free_gpu is not None else "unknown",
        reserved_gb(running), reserved_commit_gb(running)))
    for entry in running:
        held = time.time() - entry["started"]
        limit, share = entry.get("limit_s"), entry.get("cpu_share")
        flag = ""
        if limit is not None and held >= limit:
            flag = "  OVERRUN"
        elif kinds().get(entry["kind"], {}).get("remote"):
            flag = "  " + remote_said(entry)
        elif share is not None and share < HUNG_CPU:
            flag = "  HUNG? (cpu %.0f%% the last %.0f min)" % (share * 100, HUNG_SECONDS / 60)
        elif held >= LONG_HOLD_SECONDS:
            flag = "  LONG: held %.0f min, is it stuck?" % (held / 60)
        backfill = entry.get("backfill")
        print("running %s %s, %s, using %.1f of %.1f GB%s%s" % (entry["tree"], entry["kind"],
            "held %.0f of %.0f min" % (held / 60, limit / 60) if limit is not None else "%.0f s" % held,
            entry.get("using_gb", 0.0), entry["ram_gb"], ("" if entry.get("watched") else " (taken)")
            + (" (lean)" if entry.get("estimate", entry["kind"]) != entry["kind"] else "")
            + (" (went past %s, due by %s)" % (backfill["past"], time.strftime("%H:%M", time.localtime(backfill["due"])))
                if backfill else ""), flag) + "; owed %.1f GB" % reserved_gb([entry])
            + ("; waiting on the land lock (394 amended (36))" if entry.get("lock_wait") else ""))
    waiting = sorted((each for each in running if each.get("lock_wait")), key=lambda each: each["started"])
    if waiting:
        print("waiting on the land lock: %d of %d %s takes, in order: %s" % (len(waiting), LOCK_WAIT_MOST,
            "/".join(LOCK_WAIT_KINDS), ", ".join("%s (%s)" % (each["tree"], time.strftime("%H:%M:%S", time.localtime(each["started"])))
            for each in waiting)))
    mark = freeze_mark()
    if mark is not None and mark[2]:
        print("main frozen by %s (beaten %.0f s ago): a landing given back to it keeps its queue place for its next "
            "take; nothing is held (394 amended (61))" % (mark[0], mark[1]))
    elif mark is not None:
        print("a freeze mark by %s, unbeaten %s s (over %d s): no freeze any more, no place kept for it; release clears "
            "the mark (394 amended (61))" % (mark[0], "%.0f" % mark[1] if mark[1] != float("inf") else "?", LAND_LOCK_STALE_SECONDS))
    for record in places():
        print("kept place: %s %s, queued %s, given back to %s's freeze %.0f min ago%s (394 amended (61))" % (
            record["tree"], record.get("kind", "?"), time.strftime("%H:%M:%S", time.localtime(float(record["queued"]))),
            record.get("owner", "?"), (time.time() - float(record.get("kept_at", 0.0))) / 60.0,
            "" if place_live(record) else "; lapsed, dropped at its next take"))
    reasons = queue_reasons(queue, running, free_ram, free_commit, free_gpu)
    bench_row = kinds().get("bench", KINDS["bench"])
    for place, entry in enumerate(queue, 1):
        print("queued %s %s, %.0f s (%s)%s%s" % (entry["tree"], entry["kind"], time.time() - entry["queued"], _ordinal(place),
            ", first for %.0f s" % (time.time() - entry["head_since"]) if entry.get("head_since") else "",
            ", lean" if entry.get("estimate", entry["kind"]) != entry["kind"] else "")
            + (", fronted by %s: %s" % (entry["fronted"]["by"], entry["fronted"]["why"]) if entry.get("fronted") else "")
            + (", bench waiting, passed by %d" % entry.get("passed_by", 0)
                if entry["kind"] == "bench" and bench_passable(dict(bench_row, kind="bench"), running) else "")
            + "; " + reasons[place - 1])
    # After the rows (394 amended (37)): their lines and order unchanged for scripts.
    for folder, entries in (("running", running), ("queued", queue)):
        for entry in entries:
            if older_code(entry):
                print("on older gate code: %s %s (%s), pid %s, gate revision %s of main's %s, %s: it keeps its place; rebase before the next take" % (
                    entry["tree"], entry["kind"], folder, entry.get("waiter") if folder == "queued" else entry.get("pid"),
                    entry["gate"], main_revision(), _where(entry)))
    # 394 amended (38): no revision says nothing of the code's age, so a count, no names.
    unknown = sum(1 for entry in running + queue if unrevised(entry))
    if unknown:
        print("written before 394 amended (37), gate revision unknown: %d (a count only: most are 31 to 36 code,"
            " which drops nothing; stop none on it)" % unknown)
    for entry in running:
        if unbeaten(entry):
            print("unbeaten: %s %s held %.0f min, since %s, no beat from its land lock tries (pid %s, %s)" % (
                entry["tree"], entry["kind"], (time.time() - entry["started"]) / 60,
                time.strftime("%H:%M", time.localtime(entry["started"])), entry.get("pid"), _where(entry)))
    # 883 amended: a landing queued behind its own lock.
    for entry in queue:
        if self_waiting(entry):
            print("self-waiting: %s %s queued %.0f min from the checkout holding the land lock (%s, %s): this landing waits on"
                " itself; release the lock (883 amended)" % (entry["tree"], entry["kind"], (time.time() - entry["queued"]) / 60,
                    lock_owner(LAND_LOCK), _where(entry)))
    old_room = old_room_takes(running, queue)
    if old_room is not None:
        print("older room check: %d of %d landing takes (394 amended (64))%s" % (len(old_room[0]), old_room[1],
            ": %s judge the free lock's room by gate code before revision %d, charging the next waiter's reservation"
            " too; the free-lock rule stays until none" % (", ".join(old_room[0]), ROOM_CHECK_REVISION) if old_room[0] else ""))
    if not running and not queue:
        print("no heavy jobs")
    # 394 amended (43): last, so the lines above keep their places for scripts.
    machine = machine_memory()
    if machine is not None:
        print("machine (394 amended (43)): %.1f of %.1f GB committed; private: Claude Code %d processes %.1f GB, Godot %d %.1f GB,"
            " the rest %.1f GB" % (machine["committed_gb"], machine["limit_gb"], machine["claude_n"], machine["claude_gb"],
            machine["godot_n"], machine["godot_gb"], machine["rest_gb"]))
    return 0


def show_kinds():
    for name, row in sorted(kinds().items()):
        print("%-14s %5.1f GB RAM, %.1f GB commit%s%s%s%s%s" % (name, row["ram_gb"], commit_of(row),
            ", GPU %.1f GB" % row["gpu_gb"] if row["gpu"] else "",
            ", at most %d at once" % row["max_running"] if row.get("max_running") is not None else "",
            ", last peak %.1f GB" % row["last_peak_gb"] if "last_peak_gb" in row else "",
            " (commit %.1f)" % row["last_commit_gb"] if "last_commit_gb" in row else "",
            measures(row)))
    return 0


def measures(row):
    """[row]'s two RAM estimates, for a while (394 amended (27)), the deciding
    one first: "; RAM by at once 17.7, summed peaks 20.5" ("" if none yet)."""
    if "ram_once_gb" not in row and "ram_peaks_gb" not in row:
        return ""
    other = SUMMED_PEAKS if RAM_MEASURE == AT_ONCE else AT_ONCE
    return "; RAM by %s %.1f, %s %.1f" % (RAM_MEASURE, row.get(MEASURE_FIELDS[RAM_MEASURE], row["ram_gb"]),
        other, row.get(MEASURE_FIELDS[other], row["ram_gb"]))


def summary(day):
    lines = []
    jumped = {}
    try:
        with open(_path("heavy_jobs.log")) as handle:
            for line in handle:
                parts = line.rstrip("\n").split("\t")
                if len(parts) == 5 and parts[0].startswith(day) and parts[1] == "jumped":
                    jumped[parts[3]] = jumped.get(parts[3], 0) + 1  # Started past the queue: no wait.
                    continue
                if len(parts) == 5 and parts[0].startswith(day) and (parts[1] in SUMMARY_EVENTS or "waited" in parts[4]):
                    if parts[1] == "old_gate" and "gate revision" not in parts[4]:
                        continue  # 37's own notes of an unrevised entry: its age unknown (394 amended (38)).
                    lines.append(parts)
    except OSError:
        pass
    if not lines:
        print("%s: no heavy job waited or was stopped" % day)
    if jumped:
        print("%s: started past the queue (394 amended (48)): %s" % (day, ", ".join(
            "%d %s" % (count, kind) for kind, count in sorted(jumped.items()))))
    for when, event, tree, kind, detail in lines:
        if event == "launch":
            detail = detail.split("; backtrace:")[0]  # The whole one stays in the log.
        print("%s %s %s %s: %s" % (when[11:16], tree, kind, event if event in SUMMARY_EVENTS else "waited", detail))
    counts = ["%d %s" % (sum(1 for each in lines if each[1] == event), event) for event in ("overrun", "hung", "launch", "timeout")]
    late = [float(re.match(r"waited (\d+)", each[4]).group(1)) for each in lines
        if each[1] == "backfill_late" and re.match(r"waited (\d+)", each[4])]
    counts.append("%d backfill, %d late (%.0f s in all)" % (sum(1 for each in lines if each[1] == "backfill"), len(late), sum(late)))
    print("%s: %s" % (day, ", ".join(counts)))
    # By tree (394 amended (37)): a tree with old gate code, or whose land lock
    # tries don't beat its take, shows up the same day.
    for event in ("old_gate", "unbeaten", "beat_failed", "self_waiting"):
        by_tree = {}
        for each in lines:
            if each[1] == event:
                by_tree[each[2]] = by_tree.get(each[2], 0) + 1
        if by_tree:
            print("%s: %s by tree: %s" % (day, event, ", ".join("%s %d" % pair for pair in sorted(by_tree.items()))))
    # Launch crashes by their top frame (530 amended): the same frame again
    # and again is an engine or asset bug to chase, not the machine.
    crashes = {}
    for each in lines:
        found = re.search(r"; crashed \([^)]*\) at ([^\s;]+)", each[4]) if each[1] == "launch" else None
        if found:
            crashes[found.group(1)] = crashes.get(found.group(1), 0) + 1
    if crashes:
        print("%s: launch crashes by top frame: %s" % (day, ", ".join("%s %d" % (frame, count)
            for frame, count in sorted(crashes.items(), key=lambda item: -item[1]))))
    memory = read_memory_log(day)
    if memory:
        ram = min(memory, key=lambda row: row.get("free_ram_gb", 1e9))
        commit = min(memory, key=lambda row: row.get("free_commit_gb", 1e9))
        claude = max(memory, key=lambda row: row.get("claude_gb", 0.0))
        print("%s: memory (394 amended (43), %d minutes): least RAM free %.1f GB at %s, least commit free %.1f GB at %s;"
            " Claude Code at most %.1f GB private in %d processes, at %s" % (day, len(memory),
            ram.get("free_ram_gb", 0.0), ram["time"].strftime("%H:%M"), commit.get("free_commit_gb", 0.0),
            commit["time"].strftime("%H:%M"), claude.get("claude_gb", 0.0), claude.get("claude_n", 0), claude["time"].strftime("%H:%M")))
    return 0


## The log's events the daily summary lists.
SUMMARY_EVENTS = ("stopped", "waiting", "long", "overrun", "hung", "launch", "timeout", "backfill", "backfill_late", "front", "jump_long",
    "old_gate", "unbeaten", "beat_failed", "timing_wait", "self_waiting", "reach")
## Who may move a queued entry to the front (394 amended (25)): release, for a
## change every queued landing is paying for (a failing check on main, a broken
## tool) or on Jeff's word. Names are an honour system, as the land lock's are.
FRONT_BY = "release"


def front(tree, kind, by, why):
    """[tree]'s queued [kind] made first among the waiters, by release, for
    [why] (394 amended (25)). Only its place in the queue changes: the ticket
    keeps its name (a renamed one reads to its own waiter as dropped, and it
    would exit 3), and running jobs are never touched, so it still waits for
    room, a kind's cap and what it excludes. Refused: not release; no reason;
    not queued; its waiter dead; another fronted entry still waiting."""
    if by != FRONT_BY:
        print("heavy_job: front is release's alone (394 amended (25)); %s: tell the coordinator why instead" % (by or "no --by"),
            file=sys.stderr)
        log("refused", tree, kind, "front by %s" % (by or "nobody"))
        return 2
    if not why.strip():
        print("heavy_job: front needs --why \"<reason>\" (394 amended (25))", file=sys.stderr)
        return 2
    with StateLock():
        queue = _entries("queue")
        mine = [each for each in queue if each["tree"] == tree and each["kind"] == kind]
        if not mine:
            print("heavy_job: %s %s is not queued; nothing moved" % (tree, kind), file=sys.stderr)
            return 3
        target = mine[0]
        waiter = target.get("waiter")
        if not waiter or not alive(waiter, target.get("waiter_since")):
            print("heavy_job: %s %s: its waiter (pid %s) is gone; nothing moved" % (tree, kind, waiter), file=sys.stderr)
            return 3
        earlier = [each for each in queue if each.get("fronted") and each["file"] != target["file"]]
        if earlier:
            print("heavy_job: %s %s, fronted before, still waits: one front at a time; nothing moved" % (
                earlier[0]["tree"], earlier[0]["kind"]), file=sys.stderr)
            return 3
        place = queue.index(target)
        if place == 0:
            print("heavy_job: %s %s is first already" % (tree, kind))
            return 0
        jumped = ", ".join("%s %s" % (each["tree"], each["kind"]) for each in queue[:place])
        entry = _read(_path("queue", target["file"]))
        if entry is None:
            print("heavy_job: %s %s left the queue as it was moved; nothing moved" % (tree, kind), file=sys.stderr)
            return 3
        entry["order"] = _order(queue[0]) - 1
        entry["fronted"] = {"by": by, "why": why, "at": time.time()}
        _write(_path("queue", target["file"]), entry)
        log("front", tree, kind, "by %s, why: %s; jumped: %s" % (by, why, jumped))
    print("heavy_job: %s %s moved to the front of the queue, past %s; it still waits for room and what runs" % (tree, kind, jumped))
    return 0
## What a script outside the gate may log with `note` (decision 530: a test
## scene that died at launch, before any of its own code ran).
NOTE_EVENTS = ("launch", "timeout", "beat_failed", "push_guard")  # timeout: a test scene killed for time (90 amended (1)); push_guard: the pre-push hook passed a push on an error of its own (decision 883).


def note(tree, event, detail):
    """Logs [param event] for [param tree] with the machine's free RAM and
    commit added, and prints that line's detail (for the caller's own log).
    Off Windows with no HEAVY_JOBS_DIR it only prints [param detail] (394
    amended (51)): the gate is this PC's, and on saturn tests/run.sh's
    timeout note made its Windows path (REAL_STATE_DIR) one folder in the
    checkout, named with its backslashes, which art_kit_test's walk of
    res:// then failed on (11-14 01:54)."""
    if os.name != "nt" and not os.environ.get("HEAVY_JOBS_DIR"):
        print(detail)
        return 0
    ram, commit = _memory()
    detail = "%s; free RAM %.1f GB, commit %s" % (detail, ram, "%.1f GB" % commit if commit is not None else "unknown")
    log(event, tree, "suite", detail)
    print(detail)
    return 0


def main(args):
    if not args or args[0] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    command = args[0]
    if command == "quiet":
        # 394 amended (73): "quiet [tree]": the line and exit 0 inside saturn's quiet window (not passed
        # for tree); exit 1 outside. "quiet --window": the window, "HHMM HHMM", for saturn's own scripts.
        if args[1:] == ["--window"]:
            start, end = quiet_window()
            print("%02d%02d %02d%02d" % (start // 60, start % 60, end // 60, end % 60))
            return 0
        tree = args[1] if len(args) > 1 else None
        line = quiet_now(tree)
        if line:
            print(line)
            return 0
        if tree and quiet_passed(tree) and quiet_now(None):
            # Passed: the caller logs this line in its own log (the land lock's), beside the gate's.
            print("saturn's quiet window passed: %s=cut on %s's word" % (QUIET_PASS_ENV, quiet_passed(tree)))
        return 1
    # Not status or kinds: they never write the state (394 amended (26)).
    if command in ("run", "take", "attach", "release"):
        seed_measures()
    if command == "lock_turn":
        if len(args) < 3:
            print("heavy_job: lock_turn <tree> <land lock folder> [--free]", file=sys.stderr)
            return 2
        return lock_turn(args[1], args[2], "--free" in args[3:])
    if command == "beat" and len(args) == 2:
        return beat(args[1])  # Any landing kind's take (394 amended (31)).
    if command in ("run", "take", "attach", "release", "holds", "beat", "front") and (len(args) < 3 or args[2] not in kinds()
            or kinds()[args[2]].get("variant_of")):
        print("heavy_job: %s <tree> <kind>, a kind of: %s" % (command, ", ".join(sorted(kinds()))), file=sys.stderr)
        return 2
    if command in ("run", "take", "attach") and kinds()[args[2]].get("remote_of"):
        print("heavy_job: %s is asked as %s, never by name (978)" % (args[2], kinds()[args[2]]["remote_of"]), file=sys.stderr)
        return 2
    if command == "run":
        if "--" not in args or args.index("--") == len(args) - 1:
            print("heavy_job: run <tree> <kind> [--expect MIN] -- <command...>", file=sys.stderr)
            return 2
        options = args[3:args.index("--")]
        expect = None
        visible = "--visible" in options
        if visible:
            options.remove("--visible")
        no_queue = False
        if "--no-queue-under-lock" in options:
            at = options.index("--no-queue-under-lock")
            if at + 1 >= len(options):
                print("heavy_job: --no-queue-under-lock <land lock folder>", file=sys.stderr)
                return 2
            # 883 amended: by the lock's name, or by its checkout whatever the names
            # (a take, a lock and a PSYKINETIC_TREE that disagree).
            no_queue = lock_owned(args[1], lock_owner(options[at + 1])) or same_checkout(lock_checkout(options[at + 1]), CHECKOUT)
            if no_queue and not lock_owned(args[1], lock_owner(options[at + 1])):
                no_queue = "the land lock was taken from this checkout (%s) as %s" % (CHECKOUT, lock_owner(options[at + 1]))
            del options[at:at + 2]
        if options:
            if options[0] != "--expect" or len(options) != 2:
                print("heavy_job: run <tree> <kind> [--expect MIN] [--visible] [--no-queue-under-lock DIR] -- <command...>",
                    file=sys.stderr)
                return 2
            expect = float(options[1])
        command = args[args.index("--") + 1:]
        most = kinds()[args[2]].get("max_expect")
        if expect is not None and most is not None and expect > most:
            print("heavy_job: a %s runs at most %g minutes (--expect %g): a longer run is a soak, "
                "heavy_job run %s soak --expect %g -- ... (394 amended (32))" % (args[2], most, expect, args[1], expect),
                file=sys.stderr)
            log("refused", args[1], args[2], "--expect %g over its kind's %g" % (expect, most))
            return 2
        problem = None if visible else unseen_problem(command)
        if problem is not None:
            print("heavy_job: not run: %s (664 amended (2))" % problem, file=sys.stderr)
            return 2
        return run(args[1], args[2], command, expect, no_queue)
    if command == "take":
        pid = int(args[args.index("--pid") + 1]) if "--pid" in args else None
        # heavy_job.sh's --caller: the shell that ran it (394 amended (37)).
        at = args.index("--caller") if "--caller" in args else -1
        caller = int(args[at + 1]) if 0 <= at < len(args) - 1 and args[at + 1].isdigit() else None
        stale = import_here_first(args[1], args[2])
        if stale:
            return stale
        return take(args[1], args[2], pid, caller)
    if command == "attach":
        if "--pid" not in args or args.index("--pid") == len(args) - 1 or not args[args.index("--pid") + 1].isdigit():
            print("heavy_job: attach <tree> <kind> --pid N", file=sys.stderr)
            return 2
        return attach(args[1], args[2], int(args[args.index("--pid") + 1]))
    if command == "release":
        return release(args[1], args[2])
    if command == "beat":
        return beat(args[1], args[2])
    if command == "holds":
        return 0 if holds(args[1], args[2]) else 1
    if command == "front":
        def option(name):
            return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else ""
        return front(args[1], args[2], option("--by"), option("--why"))
    if command == "status":
        return status()
    if command == "kinds":
        return show_kinds()
    if command == "summary":
        return summary(args[1] if len(args) > 1 else datetime.date.today().isoformat())
    if command == "note":
        if len(args) < 4 or args[2] not in NOTE_EVENTS:
            print("heavy_job: note <tree> <event> <detail...>, an event of: %s" % ", ".join(NOTE_EVENTS), file=sys.stderr)
            return 2
        return note(args[1], args[2], " ".join(args[3:]))
    print("heavy_job: no command %s (run, take, attach, release, front, status, kinds, summary, note)" % command, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
