"""Stream a bounded subprocess into a redacted log and the caller's messages."""
import os
from pathlib import Path
from queue import Queue, Empty
import subprocess
from threading import Thread
from time import monotonic

from protocol import redact


def run_logged(args, log_path, *, cwd, timeout, env=None, message=print,
               label="Process", heartbeat=30):
    environment = dict(os.environ if env is None else env,
                       PYTHONUNBUFFERED="1", PYTHONIOENCODING="utf-8")
    log_path = Path(log_path)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    started = monotonic()
    lines = Queue()
    with log_path.open("w", encoding="utf-8") as log:
        def emit(line):
            safe = redact(line.rstrip("\r\n"))
            log.write(safe + "\n")
            log.flush()
            message(safe)

        emit(f"START {label}; timeout {timeout}s")
        process = subprocess.Popen(args, cwd=str(cwd), env=environment,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, encoding="utf-8", errors="replace", bufsize=1,
            stdin=subprocess.DEVNULL)

        def read_lines():
            try:
                for line in process.stdout:
                    lines.put(line)
            finally:
                lines.put(None)

        reader = Thread(target=read_lines, daemon=True)
        reader.start()
        next_heartbeat = started + heartbeat
        try:
            while True:
                now = monotonic()
                remaining = timeout - (now - started)
                if remaining <= 0:
                    raise subprocess.TimeoutExpired(args, timeout)
                try:
                    line = lines.get(timeout=min(remaining, max(0.01, next_heartbeat - now)))
                except Empty:
                    line = ""
                if line is None:
                    code = process.wait(timeout=max(0.01, timeout - (monotonic() - started)))
                    emit(f"END {label}; exit {code}; elapsed {monotonic() - started:.1f}s")
                    return subprocess.CompletedProcess(args, code)
                if line:
                    emit(line)
                if monotonic() >= next_heartbeat:
                    emit(f"RUNNING {label}; elapsed {monotonic() - started:.0f}s (limit {timeout}s)")
                    next_heartbeat = monotonic() + heartbeat
        except subprocess.TimeoutExpired:
            emit(f"TIMEOUT {label}; exceeded {timeout}s; partial output retained in this log")
            raise
        finally:
            if process.poll() is None:
                process.kill()
            process.wait()
            reader.join(timeout=1)
            # Do not wait indefinitely on an inherited pipe held by another
            # process. The reader is a daemon; this worker is never restarted.
            if not reader.is_alive():
                process.stdout.close()
