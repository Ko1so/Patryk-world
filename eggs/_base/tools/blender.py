"""Headless Blender, two at a time on this PC (HATCH_BLENDER_SLOTS changes that).

  python blender.py script.py [args...]     run a script (args after "--" in sys.argv)
  python blender.py --status                who has Blender, who waits

From other tools:  blender.run("bl_look.py", job, "CloudEgg", "look egg")  -> the lines the script printed with "@@ "
The script gets the path of a JSON file as its only argument.

Locks: eggs/_base/tools/.blender_lock and .blender_lock.2, each with an owner.json. Waiting tools stand in line in
.blender_queue. The oldest is next, but an egg that already has a job running or in the line stands behind the others.
A lock or a place in the line whose process no longer runs is removed. Never touches a Blender that somebody has open.
"""
import contextlib
import ctypes
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from common import POLITE, TOOLS, die

BLENDER = Path(os.environ.get("HATCH_BLENDER", r"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"))
SLOTS = max(1, int(os.environ.get("HATCH_BLENDER_SLOTS", "2")))
LOCKS = [TOOLS / (".blender_lock" + (f".{i + 1}" if i else "")) for i in range(SLOTS)]
QUEUE = TOOLS / ".blender_queue"
TIMEOUT = 600
SAY = "@@ "


def started_at(pid):
    """Start time of a running process, 0 when it is gone. (os.kill(pid, 0) would kill it on Windows.)"""
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.OpenProcess.restype = ctypes.c_void_p
    handle = kernel.OpenProcess(0x1000, False, int(pid))
    if not handle:
        # 5 = access denied: it exists but belongs to somebody else
        return 1 if ctypes.get_last_error() == 5 else 0
    try:
        code, times = ctypes.c_ulong(), [ctypes.c_ulonglong() for _ in range(4)]
        kernel.GetExitCodeProcess(ctypes.c_void_p(handle), ctypes.byref(code))
        if code.value != 259:
            return 0
        kernel.GetProcessTimes(ctypes.c_void_p(handle), *map(ctypes.byref, times))
        return times[0].value
    finally:
        kernel.CloseHandle(ctypes.c_void_p(handle))


def me():
    return {"pid": os.getpid(), "start": started_at(os.getpid())}


def is_alive(who):
    now = started_at(who.get("pid", 0))
    return now != 0 and who.get("start") in (None, 0, 1, now)


def read_json(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None


def write_json(path, data):
    """In one step; a tool that reads the old file at that moment makes Windows refuse for an instant"""
    part = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    part.write_text(json.dumps(data), encoding="utf-8")
    for attempt in range(40):
        try:
            os.replace(part, path)
            return
        except PermissionError:
            time.sleep(0.025)
    os.replace(part, path)


def write_owner(place, folder, label, child=None):
    write_json(place / "owner.json", {**me(), "folder": folder, "label": label, "since": time.time(), "child": child})


def lock_state(place):
    """-> ("free" | "held" | "dead", owner)"""
    if not place.exists():
        return "free", None
    owner = read_json(place / "owner.json")
    if owner is None:
        try:
            fresh = time.time() - place.stat().st_mtime < 10
        except OSError:
            return "free", None
        return ("held" if fresh else "dead"), None
    # A Blender that outlived its tool still counts
    if is_alive(owner) or (owner.get("child") and is_alive(owner["child"])):
        return "held", owner
    return "dead", owner


def remove_dead(place, owner):
    grave = TOOLS / f".blender_lock.{os.getpid()}.{time.time_ns()}"
    try:
        os.rename(place, grave)
    except OSError:
        return
    found = read_json(grave / "owner.json")
    if found and is_alive(found):  # somebody else was faster: give it back
        with contextlib.suppress(OSError):
            os.rename(grave, place)
        return
    shutil.rmtree(grave, ignore_errors=True)
    print("took over the Blender lock of a tool that is gone:", (owner or {}).get("label", "unknown"))


def take():
    """-> the slot this process has now, or None"""
    for place in LOCKS:
        state, owner = lock_state(place)
        if state == "dead":
            remove_dead(place, owner)
        elif state == "held":
            continue
        with contextlib.suppress(OSError):
            place.mkdir()
            return place
    return None


def line():
    """Living tickets, the next one first."""
    out = []
    for path in sorted(QUEUE.glob("*.json")) if QUEUE.exists() else []:
        who = read_json(path)
        try:
            if who and is_alive(who):
                out.append((path, who))
            elif who or time.time() - path.stat().st_mtime > 10:
                path.unlink(missing_ok=True)
        except OSError:
            pass
    turn, place = {}, {}
    for state, owner in map(lock_state, LOCKS):
        if state == "held" and owner:
            turn[owner.get("folder")] = turn.get(owner.get("folder"), 0) + 1
    for path, who in out:
        place[path] = turn.get(who.get("folder"), 0)
        turn[who.get("folder")] = place[path] + 1
    return sorted(out, key=lambda item: (place[item[0]], item[0].name))


def say_waiting(ticket, waiting, begin):
    before = [who["label"] for path, who in waiting[:next((i for i, (p, _) in enumerate(waiting) if p == ticket), 0)]]
    now = " and ".join(f"{owner['label']} for {time.time() - owner['since']:.0f} s" for state, owner in map(lock_state, LOCKS)
                       if state == "held" and owner)
    print(f"waiting for Blender, {time.time() - begin:.0f} s so far: {'busy with ' + now if now else 'free in a moment'}; "
          + (f"{len(before)} before me: " + ", ".join(before[:4]) + ("..." if len(before) > 4 else "") if before else "I am next"))


@contextlib.contextmanager
def lock(folder, label):
    QUEUE.mkdir(exist_ok=True)
    ticket = QUEUE / f"{time.time_ns():020d}_{os.getpid()}.json"
    mine = {**me(), "folder": folder, "label": label}
    write_json(ticket, mine)
    begin, told, have = time.time(), 0, None
    try:
        while True:
            waiting = line()
            if not ticket.exists():
                write_json(ticket, mine)
            if waiting and waiting[0][0] == ticket:
                have = take()
                if have:
                    write_owner(have, folder, label)
                    break
            # A short wait is not worth a line
            if time.time() - max(told, begin) > (20 if told else 2):
                say_waiting(ticket, waiting, begin)
                told = time.time()
            time.sleep(0.25)
        ticket.unlink(missing_ok=True)
        run.waited += time.time() - begin
        yield have
    finally:
        ticket.unlink(missing_ok=True)
        if have:
            for _ in range(20):
                shutil.rmtree(have, ignore_errors=True)
                if not have.exists():
                    break
                time.sleep(0.1)


def start(script, args, folder, label, timeout):
    """Runs Blender under the lock -> (exit code, output, seconds without waiting)"""
    if not BLENDER.exists():
        die(f"Blender not found at {BLENDER}; set HATCH_BLENDER")
    command = [str(BLENDER), "-b", "--factory-startup", "-noaudio", "--python-exit-code", "3", "--python", str(script),
               "--", *map(str, args)]
    label = f"{folder} {label}".strip()
    with lock(folder, label) as place:
        begin = time.time()
        child = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                                 errors="replace", cwd=tempfile.gettempdir(), creationflags=POLITE,
                                 env={**os.environ, "PYTHONDONTWRITEBYTECODE": "1"})
        try:
            write_owner(place, folder, label, {"pid": child.pid, "start": started_at(child.pid)})
            output, _ = child.communicate(timeout=timeout)
        except BaseException as err:
            child.kill()
            child.wait()
            if isinstance(err, subprocess.TimeoutExpired):
                die(f"Blender did not finish {label} within {timeout} s")
            raise
        return child.returncode, output, time.time() - begin


def run(script, job, folder, label, timeout=TIMEOUT):
    """Runs tools/<script> with a job dict. Returns the lines it said; prints the error and stops when it failed.
    folder, label: whose job it is and what it does, for the others in the line."""
    room = Path(tempfile.mkdtemp(prefix="hatch_"))
    try:
        path = room / "job.json"
        path.write_text(json.dumps(job, default=str), encoding="utf-8")
        code, output, seconds = start(TOOLS / script, [path], folder, label, timeout)
        said = [text[len(SAY):] for text in output.splitlines() if text.startswith(SAY)]
        if code != 0:
            at = output.find("Traceback")
            print("\n".join(said))
            print(output[at:].strip() if at >= 0 else output[-3000:])
            die(f"Blender failed in {script} (exit code {code})")
        run.seconds += seconds
        return said
    finally:
        shutil.rmtree(room, ignore_errors=True)


# Of this process so far
run.seconds = run.waited = 0


def waited():
    """For the last line of a tool: how much of the time was only waiting"""
    return f" ({run.waited:.0f} s of it waiting for Blender)" if run.waited > 1 else ""


def main():
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__)
        return
    if sys.argv[1] == "--status":
        for number, (state, owner) in enumerate(map(lock_state, LOCKS), 1):
            if state == "held" and owner:
                print(f"{number}: in use for {time.time() - owner['since']:.0f} s by {owner['label']} (pid {owner['pid']})")
            else:
                print(f"{number}:", {"free": "free", "held": "being taken", "dead": "left behind by a dead process, will be taken over"}[state])
        for _, who in line():
            print("  waiting:", who["label"], f"(pid {who['pid']})")
        return
    script = Path(sys.argv[1]).resolve()
    if not script.exists():
        die(f"{script} does not exist")
    code, output, seconds = start(script, sys.argv[2:], "", script.name, TIMEOUT)
    print(output)
    print(f"exit code {code}, {seconds:.1f} s")
    sys.exit(code)


if __name__ == "__main__":
    main()
