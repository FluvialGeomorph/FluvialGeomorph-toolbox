"""Four supported Reports; pytest owns selection, failures and summary reporting."""
from pathlib import Path
import sys
import pytest

sys.path.insert(0, str(Path(__file__).parent))
from protocol import read, sha
from fg_process import run_logged
from report_protocol import REPORT_TOOLS, include_report_logs


@pytest.mark.arcgis_pro
@pytest.mark.parametrize("tool", REPORT_TOOLS, ids=REPORT_TOOLS)
def test_report(tool, fg_paths):
    output = fg_paths["output"] / "cases" / "Reports" / tool
    args = [sys.executable, str(Path(__file__).with_name("report_worker.py")),
        "--toolbox", str(fg_paths["toolbox"]), "--expected", str(fg_paths["expected"]),
        "--fixtures", str(fg_paths["fixtures"]), "--output", str(output), "--tool", tool]
    log = output / "execution.log"
    try:
        result = run_logged(args, log, timeout=1200, cwd=fg_paths["toolbox"],
            label=f"Report {tool}", message=lambda text: print(text, flush=True))
    finally:
        include_report_logs(output, tool)
    assert result.returncode == 0, log.read_text(encoding="utf-8")
    fixtures = fg_paths["fixtures"]
    for entry in read(fixtures / "fixtures.json")["payloads"]:
        assert sha(fixtures / entry["path"]) == entry["sha256"], "Test fixture input changed"
    print(f"PASS {tool}; report output, diagnostics and unchanged fixtures verified", flush=True)
