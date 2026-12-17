"""Licensed preflight plus standard pytest. Missing capabilities return exit 2."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
sys.dont_write_bytecode=True
os.environ["PYTHONDONTWRITEBYTECODE"]="1"
from protocol import read, write, CASE_IDS, sha, redact

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--bundle",required=True);p.add_argument("--output",required=True);p.add_argument("--live",action="store_true")
    a=p.parse_args();bundle=Path(a.bundle).resolve();out=Path(a.output).resolve()
    manifest=read(bundle/"bundle.json")
    ids=("live/InstallFGRpackages","feet/LevelOneReportb") if a.live else CASE_IDS
    result=dict(status="UNAVAILABLE",cases=[dict(id=i,status="UNAVAILABLE",runtime_verified=False) for i in ids],
                software=dict(python=sys.version.split()[0]))
    try:
        import arcpy
        if arcpy.ProductInfo() in ("NotInitialized","Unavailable"): raise RuntimeError("ArcGIS license is not initialized")
        if not manifest["config"].get("arcgis_binding"): raise RuntimeError("Pin and include the supported R-ArcGIS Bridge in the candidate")
        import pytest
        info=arcpy.GetInstallInfo()
        result["software"].update({k:info.get(k) for k in ("Version","BuildNumber","ProductName")})
        result["software"].update(pytest=pytest.__version__,arcgis_product=arcpy.ProductInfo())
    except Exception as error:
        result["reason"]=redact(str(error));write(out/"licensed.json",result)
        print("Licensed preflight unavailable:",result["reason"]);return 2
    fixtures=out/"fixture project"
    shutil.copytree(bundle/"fixtures",fixtures)
    f=read(fixtures/"fixtures.json")
    test="test_live_install.py" if a.live else "test_level_1_tools.py"
    args=[sys.executable,"-m","pytest","-p","no:cacheprovider",str(Path(__file__).with_name(test)),
          "--fg-bundle",str(bundle),"--fg-output",str(out),"--fg-fixtures",str(fixtures),
          "--junitxml",str(out/"junit.xml"),"-q"]
    try:
        environment=dict(os.environ,PYTEST_DISABLE_PLUGIN_AUTOLOAD="1",PYTEST_ADDOPTS="")
        run=subprocess.run(args,capture_output=True,text=True,timeout=15000,env=environment)
        log=redact(run.stdout+run.stderr)
    except subprocess.TimeoutExpired:
        log="Licensed profile exceeded its timeout";run=None
    (out/"pytest.log").write_text(log,encoding="utf-8")
    cases=[]
    for case_id in ids:
        case=out/"cases"/case_id/"case.json"
        cases.append(read(case) if case.exists() else dict(id=case_id,status="FAIL",runtime_verified=False))
    unchanged=all((fixtures/e["path"]).is_file() and sha(fixtures/e["path"])==e["sha256"] for e in f["payloads"])
    result.update(cases=cases,status="PASS" if run and run.returncode==0 and unchanged and all(c["status"]=="PASS" for c in cases) else "FAIL",
                  fixture_payloads_unchanged=unchanged)
    write(out/"licensed.json",result)
    print("Licensed profile:",result["status"])
    return 0 if result["status"]=="PASS" else 1

if __name__=="__main__": raise SystemExit(main())
