"""Licensed integration cases; pytest owns test selection and result reporting."""
from pathlib import Path
import subprocess
import sys
import pytest

sys.path.insert(0, str(Path(__file__).parent))
from protocol import CASE_IDS, read, sha, redact


@pytest.mark.arcgis_pro
@pytest.mark.parametrize("case_id", CASE_IDS, ids=CASE_IDS)
def test_registered_tool(case_id, fg_paths):
    scenario, tool = case_id.split("/")
    output = fg_paths["output"] / "cases" / scenario / tool
    args = [sys.executable, str(Path(__file__).with_name("worker.py")),
            "--toolbox", str(fg_paths["toolbox"]), "--expected", str(fg_paths["expected"]),
            "--fixtures", str(fg_paths["fixtures"]), "--output", str(output),
            "--scenario", scenario, "--tool", tool]
    result = subprocess.run(args, capture_output=True, text=True, timeout=1200,
                            cwd=str(fg_paths["toolbox"]))
    message = redact(result.stdout + result.stderr)
    output.mkdir(parents=True, exist_ok=True)
    (output / "execution.log").write_text(message, encoding="utf-8")
    assert result.returncode == 0, message
    fixtures = fg_paths["fixtures"]
    for entry in read(fixtures / "fixtures.json")["payloads"]:
        assert sha(fixtures / entry["path"]) == entry["sha256"], "Test fixture input changed"
