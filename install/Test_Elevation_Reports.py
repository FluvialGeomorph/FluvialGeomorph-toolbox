"""ArcGIS Pro entry point: discover R, prepare disposable data, run real tools."""
from datetime import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


def issue_logs(output, tests_started=True):
    names = ("pytest.log", "preparation.log") if tests_started else ("preparation.log",)
    return ("For a new issue or an existing-issue retest: Review and attach " +
            ("BOTH log files:" if tests_started else "this log file:") + "\n" +
            "\n".join(str(output / name) for name in names))


def main(profile="elevation"):
    import arcpy
    root = Path(__file__).resolve().parents[1]
    sys.path.insert(0, str(root / "tests" / "arcgis_pro"))
    from protocol import write, read
    from fg_process import run_logged
    if profile not in ("elevation", "reports"):
        raise ValueError("Unknown test profile")
    reports = profile == "reports"
    if reports:
        from report_protocol import REPORT_SELECTIONS
        selection = arcpy.GetParameterAsText(1) or "All Reports"
        if selection not in REPORT_SELECTIONS:
            raise ValueError("Choose All Reports or a supported Report")
        selected = REPORT_SELECTIONS[selection]
    else:
        selected = ()
    count = len(selected) if reports else 12
    destination = arcpy.GetParameterAsText(0) or arcpy.env.scratchFolder
    output = Path(destination) / (("FG reports tests " if reports else "FG elevation tests ") + datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    output.mkdir(parents=True, exist_ok=False)
    arcpy.AddMessage("Results: " + str(output))
    arcpy.AddMessage("If tests start, submit BOTH pytest.log and preparation.log. Report diagnostic logs are included in pytest.log when available; no separate Report logs are needed.")
    arcpy.AddMessage(issue_logs(output))
    arcpy.AddMessage("If preparation fails before tests start, submit only preparation.log. If no log exists, export this tool's Messages.")
    arcpy.AddMessage("test-results.xml is an automated summary, not the primary diagnostic log. Other files and result folders are not needed unless requested.")
    toolbox = arcpy.ImportToolbox(str(root / "FluvialGeomorph.atbx"), "fg_test_setup")
    session = json.loads(toolbox.RInstallInfo().getOutput(0))
    write(output / "pro-session.json", session)
    rscript = Path(session["r_home"]) / "bin" / "Rscript.exe"
    environment = dict(os.environ, R_LIBS=os.pathsep.join(session["library_paths"]),
                       R_LIBS_USER=os.pathsep.join(session["library_paths"]), PYTHONDONTWRITEBYTECODE="1")
    arcpy.AddMessage(("Preparing disposable Reports fixtures" if reports else "Preparing disposable feet/metre fixtures") + " with R " + session["r_version"] + "...")
    preparation = [str(rscript), "--vanilla", str(root / "tests" / "prepare-pro-tests.R"),
                   str(root), str(output / "pro-session.json"), str(output)]
    if reports:
        preparation.append("reports")
    try:
        run = run_logged(preparation,
                             output / "preparation.log", cwd=root, env=environment, timeout=1800,
                             message=arcpy.AddMessage, label="Fixture preparation")
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("Test data preparation exceeded 30 minutes.\n" + issue_logs(output, tests_started=False)) from error
    if run.returncode:
        raise RuntimeError("Test preparation failed.\n" + issue_logs(output, tests_started=False))
    prepared = read(output / "session.json")
    python = Path(sys.exec_prefix) / "python.exe"
    if not python.is_file():
        raise RuntimeError("Cannot locate the active ArcGIS Python executable: " + str(python))
    environment.update(RSTUDIO_PANDOC=prepared["pandoc_directory"],
                       PYTEST_DISABLE_PLUGIN_AUTOLOAD="1", PYTEST_ADDOPTS="")
    result = output / "test-results.xml"
    arcpy.AddMessage(f"Running {count} cases sequentially; each has a 20-minute limit. Live output follows.")
    target = str(root / "tests/arcgis_pro" / ("test_reports.py" if reports else "test_level_1_tools.py"))
    if reports:
        arcpy.AddMessage("Baseline Word reports: optional aerial, elevation and cross-section maps are off. Review the report content after the tests.")
        if count == 1:
            target += f"::test_report[{selected[0]}]"
    try:
        run = run_logged([str(python), "-u", "-m", "pytest", "-p", "no:cacheprovider",
            target, "--fg-toolbox", str(root),
            "--fg-output", str(output / "licensed"), "--fg-fixtures", str(output / "fixtures"),
            "--fg-expected", str(output / "session.json"), "--junitxml", str(result),
            "-v", "-s", "--tb=short"], output / "pytest.log",
            cwd=root, env=environment, timeout=(count * 1260 + 120 if reports else 15000), message=arcpy.AddMessage,
            label="Reports suite" if reports else "Elevation suite")
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("Test suite exceeded its time limit.\n" + issue_logs(output)) from error
    arcpy.SetParameterAsText(2 if reports else 1, str(result))
    if run.returncode or not result.exists():
        raise RuntimeError(("Reports" if reports else "Elevation") + " tests did not pass.\n" + issue_logs(output))
    try:
        xml = ET.parse(result).getroot()
    except ET.ParseError as error:
        raise RuntimeError("Test summary is incomplete or invalid.\n" + issue_logs(output)) from error
    suites = [xml] if xml.tag == "testsuite" else xml.findall(".//testsuite")
    counts = {k: sum(int(s.get(k, "0")) for s in suites) for k in ("tests", "failures", "errors", "skipped")}
    if counts != dict(tests=count, failures=0, errors=0, skipped=0):
        raise RuntimeError(f"All {count} selected cases must pass without skipped tests.\n" + issue_logs(output))
    arcpy.AddMessage(f"PASS: all {count} selected cases. Review the generated reports" + ("" if reports else " and PNGs") + " in " + str(output))
    arcpy.AddMessage(issue_logs(output))


if __name__ == "__main__":
    main()
