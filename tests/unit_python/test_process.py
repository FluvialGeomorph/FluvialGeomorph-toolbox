"""Real children exercise streaming, quiet heartbeats and durable failure logs."""
from pathlib import Path
import subprocess
import sys

import pytest

sys.path.insert(0, str(Path(__file__).parents[1] / "arcgis_pro"))
from fg_process import run_logged


def test_output_is_visible_and_flushed_before_child_exits(tmp_path, monkeypatch):
    monkeypatch.setenv("FG_TEST_PAT", "fake-process-secret-123")
    release = tmp_path / "release"
    log = tmp_path / "stream.log"
    code = ("import os,time,pathlib; print(os.environ['FG_TEST_PAT'],flush=True); "
            f"p=pathlib.Path({str(release)!r}); "
            "\nwhile not p.exists(): time.sleep(.02)\nprint('finished',flush=True)")
    seen = []
    def message(line):
        seen.append(line)
        if "<redacted>" in line:
            assert "<redacted>" in log.read_text(encoding="utf-8")
            assert "finished" not in log.read_text(encoding="utf-8")
            release.touch()
    result = run_logged([sys.executable, "-u", "-c", code], log,
                        cwd=tmp_path, timeout=10, message=message)
    assert result.returncode == 0
    assert "finished" in seen
    assert "fake-process-secret" not in log.read_text(encoding="utf-8")


def test_quiet_timeout_keeps_partial_output_and_heartbeat(tmp_path):
    log = tmp_path / "timeout.log"
    with pytest.raises(subprocess.TimeoutExpired):
        run_logged([sys.executable, "-u", "-c",
                    "import time; print('before stall',flush=True); time.sleep(30)"],
                   log, cwd=tmp_path, timeout=1, heartbeat=.15, message=lambda _: None)
    text = log.read_text(encoding="utf-8")
    assert "before stall" in text and "RUNNING" in text and "TIMEOUT" in text


def test_stderr_and_nonzero_exit_are_retained(tmp_path):
    log = tmp_path / "failure.log"
    result = run_logged([sys.executable, "-c", "import sys; print('cause',file=sys.stderr); sys.exit(7)"],
                        log, cwd=tmp_path, timeout=10, message=lambda _: None)
    assert result.returncode == 7
    assert "cause" in log.read_text(encoding="utf-8")
