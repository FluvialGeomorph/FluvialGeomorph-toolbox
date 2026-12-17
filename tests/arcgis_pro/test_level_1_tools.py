from pathlib import Path
import subprocess
import sys
import pytest
from protocol import CASE_IDS, redact

@pytest.mark.arcgis_pro
@pytest.mark.parametrize("case_id", CASE_IDS)
def test_registered_tool(case_id, request):
    scenario, tool = case_id.split("/")
    output = Path(request.config.getoption("--fg-output")) / "cases" / scenario / tool
    args = [sys.executable, str(Path(__file__).with_name("worker.py")),
            "--bundle", request.config.getoption("--fg-bundle"),
            "--fixtures", request.config.getoption("--fg-fixtures"),
            "--output", str(output), "--scenario", scenario, "--tool", tool]
    result = subprocess.run(args, capture_output=True, text=True, timeout=1200,
                            cwd=str(Path(request.config.getoption("--fg-bundle")) / "toolbox"))
    code=result.returncode;message=redact(result.stdout+result.stderr)
    del result
    assert code == 0, message
