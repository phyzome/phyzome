"""How a check starts Studio: as `subprocess.run(..., capture_output=True, text=True)`, but one that does not end in time says where it stood.

Before it is ended the Mac looks at it for three seconds (`sample`). What its threads did, and all that it said until then, goes to the
check's own words, so that it lies in the log also when the hang never comes again."""
import os, subprocess, sys, tempfile, threading


def stood(p):
    """Where a program stands that does not end."""
    with tempfile.TemporaryDirectory() as d:
        at = os.path.join(d, "sample.txt")
        try:
            subprocess.run(["sample", str(p.pid), "3", "-file", at], capture_output=True, timeout=60)
            return open(at, errors="replace").read().split("Binary Images:")[0][:30000]
        except (OSError, subprocess.TimeoutExpired) as why:
            return f"no sample: {why}"


def late(p, timeout):
    """For a check that reads what Studio says while it runs: after so many seconds it says where Studio stands, and ends it. `cancel()` it before."""
    def ends():
        load = os.getloadavg()
        print(f"NOT ENDED after {timeout} s: {' '.join(p.args)}\nThe Mac's load: {load[0]:.1f} {load[1]:.1f}\n--- where it stood:\n{stood(p)}", file=sys.stderr, flush=True)
        p.kill()
    t = threading.Timer(timeout, ends); t.daemon = True; t.start()
    return t


def run(command, timeout, **more):
    p = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, **more)
    try:
        out, err = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired as e:
        where = stood(p)
        load = os.getloadavg()
        p.kill()
        out, err = p.communicate()
        print(f"NOT ENDED after {timeout} s: {' '.join(command)}\nThe Mac's load: {load[0]:.1f} {load[1]:.1f}\n--- it said:\n{out[-4000:]}\n--- and beside that:\n{err[-4000:]}\n--- where it stood:\n{where}", file=sys.stderr, flush=True)
        raise subprocess.TimeoutExpired(command, timeout, out, err) from e
    except BaseException:
        p.kill()
        p.wait()
        raise
    return subprocess.CompletedProcess(command, p.returncode, out, err)
