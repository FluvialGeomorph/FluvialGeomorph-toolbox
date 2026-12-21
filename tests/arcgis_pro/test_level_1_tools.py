"""Licensed integration cases; pytest owns test selection and result reporting."""
from pathlib import Path
import sys
import pytest

sys.path.insert(0, str(Path(__file__).parent))
from protocol import CASE_IDS, read, sha
from fg_process import run_logged
from report_protocol import include_report_logs


@pytest.mark.arcgis_pro
@pytest.mark.parametrize("case_id", CASE_IDS, ids=CASE_IDS)
def test_registered_tool(case_id, fg_paths):
    scenario, tool = case_id.split("/")
    output = fg_paths["output"] / "cases" / scenario / tool
    args = [sys.executable, str(Path(__file__).with_name("worker.py")),
            "--toolbox", str(fg_paths["toolbox"]), "--expected", str(fg_paths["expected"]),
            "--fixtures", str(fg_paths["fixtures"]), "--output", str(output),
            "--scenario", scenario, "--tool", tool]
    index = CASE_IDS.index(case_id) + 1
    log = output / "execution.log"
    try:
        result = run_logged(args, log, timeout=1200, cwd=fg_paths["toolbox"],
                            label=f"Case {index}/12 {case_id}",
                            message=lambda text: print(text, flush=True))
    finally:
        include_report_logs(output, tool)
    assert result.returncode == 0, log.read_text(encoding="utf-8")
    fixtures = fg_paths["fixtures"]
    for entry in read(fixtures / "fixtures.json")["payloads"]:
        assert sha(fixtures / entry["path"]) == entry["sha256"], "Test fixture input changed"
    print(f"PASS case {index}/12 {case_id}; fixture inputs unchanged", flush=True)
