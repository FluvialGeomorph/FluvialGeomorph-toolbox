"""One real GP call per process, so Bridge/runtime state cannot leak across cases."""
import argparse
import os
from pathlib import Path
import traceback
import sys
sys.dont_write_bytecode=True
os.environ["PYTHONDONTWRITEBYTECODE"]="1"
from protocol import read, case_parameters, verify_runtime, verify_docx, verify_plot

def main():
    p = argparse.ArgumentParser()
    for name in ("toolbox", "expected", "fixtures", "output", "scenario", "tool"): p.add_argument("--" + name, required=True)
    a = p.parse_args()
    root, output = Path(a.toolbox).resolve(), Path(a.output).resolve()
    # The parent creates this case directory to start execution.log before us.
    output.mkdir(parents=True, exist_ok=True)
    case_id = f"{a.scenario}/{a.tool}"
    (output / ".fg-case").write_text(case_id, encoding="utf-8")
    receipt = output / "runtime.json"
    os.environ["FG_ROLLOUT_RECEIPT"] = str(receipt)
    os.environ["R_USER_CACHE_DIR"] = str(output / "cache")
    import arcpy
    arcpy.env.overwriteOutput = False
    arcpy.env.workspace = str(output)
    toolbox = arcpy.ImportToolbox(str(root / "FluvialGeomorph.atbx"), "fg_rollout")
    args, unit, datum, fixture = case_parameters(a.fixtures, a.scenario, a.tool, output)
    print(f"{case_id}: calling registered tool; units={unit}, datum={datum!r}", flush=True)
    try:
        result = getattr(toolbox, a.tool)(**args)
        print(result.getMessages(), flush=True)
    except Exception:
        print(arcpy.GetMessages(), flush=True)
        raise
    print(f"{case_id}: tool returned; checking runtime and saved outputs", flush=True)
    runtime = read(receipt)
    verify_runtime(runtime, read(a.expected), case_id)
    if a.tool == "LevelOneReportb":
        assert runtime["vert_units"] == unit and runtime["vertical_datum"] == datum, (
            f"Actual report settings differ: expected {(unit, datum)!r}, "
            f"received {(runtime.get('vert_units'), runtime.get('vertical_datum'))!r}")
        verify_docx(output / "Cole_Creek_R1_level_1_report_b.docx")
    else:
        verify_plot(runtime, fixture, a.tool, unit, datum, output)
    arcpy.management.ClearWorkspaceCache()
    print(f"{case_id}: verification complete", flush=True)

if __name__ == "__main__":
    try: main()
    except Exception:
        # The parent redacts this subprocess output before recording it.
        traceback.print_exc()
        raise SystemExit(1)
