"""Execute one actual registered Report in a fresh licensed Python/Bridge process."""
import argparse
import os
from pathlib import Path
import sys
import traceback

from protocol import read
from report_protocol import REPORT_TOOLS, report_parameters, verify_report


def main():
    parser = argparse.ArgumentParser()
    for name in ("toolbox", "expected", "fixtures", "output"):
        parser.add_argument("--" + name, required=True)
    parser.add_argument("--tool", choices=REPORT_TOOLS, required=True)
    args = parser.parse_args()
    root, output = Path(args.toolbox).resolve(), Path(args.output).resolve()
    output.mkdir(parents=True, exist_ok=True)
    # The parent creates execution.log only. Refuse stale products/diagnostics.
    assert not any(p.name != "execution.log" for p in output.iterdir()), "Case directory is not fresh"
    case_id = f"Reports/{args.tool}"
    (output / ".fg-case").write_text(case_id, encoding="utf-8")
    os.environ["FG_ROLLOUT_RECEIPT"] = str(output / "runtime.json")
    os.environ["R_USER_CACHE_DIR"] = str(output / "cache")
    import arcpy
    arcpy.env.overwriteOutput = False
    arcpy.env.workspace = str(output)
    toolbox = arcpy.ImportToolbox(str(root / "FluvialGeomorph.atbx"), "fg_reports")
    parameters = report_parameters(args.fixtures, args.tool, output)
    print(f"{case_id}: calling registered tool with preset inputs", flush=True)
    try:
        result = getattr(toolbox, args.tool)(**parameters)
        print(result.getMessages(), flush=True)
    except Exception:
        print(arcpy.GetMessages(), flush=True)
        raise
    print(f"{case_id}: checking Word output and per-run diagnostics", flush=True)
    verify_report(output, args.tool, read(args.expected))
    arcpy.management.ClearWorkspaceCache()
    print(f"{case_id}: output and diagnostics verified", flush=True)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        traceback.print_exc()
        raise SystemExit(1)
