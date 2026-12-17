"""One real GP call per process, so Bridge/runtime state cannot leak across cases."""
import argparse
import os
from pathlib import Path
import traceback
import sys
sys.dont_write_bytecode=True
os.environ["PYTHONDONTWRITEBYTECODE"]="1"
from protocol import read, write, case_parameters, verify_runtime, verify_docx, verify_plot

def main():
    p = argparse.ArgumentParser()
    for name in ("bundle", "fixtures", "output", "scenario", "tool"): p.add_argument("--" + name, required=True)
    a = p.parse_args()
    bundle, output = Path(a.bundle).resolve(), Path(a.output).resolve()
    output.mkdir(parents=True, exist_ok=False)
    case_id = f"{a.scenario}/{a.tool}"
    (output / ".fg-case").write_text(case_id, encoding="utf-8")
    receipt = output / "runtime.json"
    os.environ.update(FG_ROLLOUT_BUNDLE=str(bundle), FG_ROLLOUT_RECEIPT=str(receipt),
                      R_LIBS_USER=str(bundle / "library"), R_LIBS=str(bundle / "library"))
    import arcpy
    arcpy.env.overwriteOutput = False
    arcpy.env.workspace = str(output)
    toolbox = arcpy.ImportToolbox(str(bundle / "toolbox" / "FluvialGeomorph.atbx"), "fg_rollout")
    if a.tool == "InstallFGRpackages":
        getattr(toolbox, a.tool)(False)
    else:
        args, unit, datum, fixture = case_parameters(a.fixtures, a.scenario, a.tool, output)
        getattr(toolbox, a.tool)(**args)
    manifest = read(bundle / "bundle.json")
    runtime = read(receipt)
    verify_runtime(runtime, manifest, case_id)
    if a.tool == "LevelOneReportb":
        assert runtime["vert_units"] == unit and runtime["vertical_datum"] == datum, "Actual report settings differ"
        verify_docx(output / "Cole_Creek_R1_level_1_report_b.docx")
    elif a.tool != "InstallFGRpackages":
        verify_plot(runtime, fixture, a.tool, unit, datum, output)
    write(output / "case.json", dict(id=case_id, status="PASS", runtime_verified=True))
    arcpy.management.ClearWorkspaceCache()

if __name__ == "__main__":
    try: main()
    except Exception:
        # The parent redacts this subprocess output before recording it.
        traceback.print_exc()
        raise SystemExit(1)
