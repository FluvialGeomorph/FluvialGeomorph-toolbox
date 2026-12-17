from pathlib import Path
import subprocess
import sys
import pytest
from protocol import redact

@pytest.mark.arcgis_pro
@pytest.mark.parametrize("scenario,tool", (("live","InstallFGRpackages"),("feet","LevelOneReportb")))
def test_stable_bundle_install(scenario,tool,request):
    output=Path(request.config.getoption("--fg-output"))/"cases"/scenario/tool
    p=subprocess.run([sys.executable,str(Path(__file__).with_name("worker.py")),
        "--bundle",request.config.getoption("--fg-bundle"),"--fixtures",request.config.getoption("--fg-fixtures"),
        "--output",str(output),"--scenario",scenario,"--tool",tool],capture_output=True,text=True,timeout=1200,
        cwd=str(Path(request.config.getoption("--fg-bundle"))/"toolbox"))
    code=p.returncode;message=redact(p.stdout+p.stderr)
    del p
    assert code==0,message
