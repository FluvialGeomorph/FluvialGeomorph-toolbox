"""ArcGIS Pro entry point: discover R, prepare disposable data, run real tools."""
from datetime import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET


def main():
    import arcpy
    root = Path(__file__).resolve().parents[1]
    sys.path.insert(0, str(root / "tests" / "arcgis_pro"))
    from protocol import write, read
    from fg_process import run_logged
    destination = arcpy.GetParameterAsText(0) or arcpy.env.scratchFolder
    output = Path(destination) / ("FG elevation tests " + datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    output.mkdir(parents=True, exist_ok=False)
    arcpy.AddMessage("Results: " + str(output))
    arcpy.AddMessage("For troubleshooting, review and attach pytest.log if tests started, or preparation.log if preparation failed. If neither exists, export this tool's Messages.")
    arcpy.AddMessage("test-results.xml is an automated summary, not the primary diagnostic log. Other files and result folders are not needed unless requested.")
    toolbox = arcpy.ImportToolbox(str(root / "FluvialGeomorph.atbx"), "fg_test_setup")
    session = json.loads(toolbox.RInstallInfo().getOutput(0))
    write(output / "pro-session.json", session)
    rscript = Path(session["r_home"]) / "bin" / "Rscript.exe"
    environment = dict(os.environ, R_LIBS=os.pathsep.join(session["library_paths"]),
                       R_LIBS_USER=os.pathsep.join(session["library_paths"]), PYTHONDONTWRITEBYTECODE="1")
    arcpy.AddMessage("Preparing disposable feet/metre fixtures with R " + session["r_version"] + "...")
    try:
        run = run_logged([str(rscript), "--vanilla", str(root / "tests" / "prepare-pro-tests.R"),
                              str(root), str(output / "pro-session.json"), str(output)],
                             output / "preparation.log", cwd=root, env=environment, timeout=1800,
                             message=arcpy.AddMessage, label="Fixture preparation")
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("Test data preparation exceeded 30 minutes. Review and attach " + str(output / "preparation.log")) from error
    if run.returncode:
        raise RuntimeError("Test preparation failed. Review and attach " + str(output / "preparation.log"))
    prepared = read(output / "session.json")
    python = Path(sys.exec_prefix) / "python.exe"
    if not python.is_file():
        raise RuntimeError("Cannot locate the active ArcGIS Python executable: " + str(python))
    environment.update(RSTUDIO_PANDOC=prepared["pandoc_directory"],
                       PYTEST_DISABLE_PLUGIN_AUTOLOAD="1", PYTEST_ADDOPTS="")
    result = output / "test-results.xml"
    arcpy.AddMessage("Running 12 cases sequentially; each has a 20-minute limit. Live output follows.")
    run = run_logged([str(python), "-u", "-m", "pytest", "-p", "no:cacheprovider",
        str(root / "tests/arcgis_pro/test_level_1_tools.py"), "--fg-toolbox", str(root),
        "--fg-output", str(output / "licensed"), "--fg-fixtures", str(output / "fixtures"),
        "--fg-expected", str(output / "session.json"), "--junitxml", str(result),
        "-v", "-s", "--tb=short"], output / "pytest.log",
        cwd=root, env=environment, timeout=15000, message=arcpy.AddMessage,
        label="Elevation suite")
    arcpy.SetParameterAsText(1, str(result))
    if run.returncode or not result.exists():
        raise RuntimeError("Elevation tests did not pass. Review and attach " + str(output / "pytest.log"))
    xml = ET.parse(result).getroot()
    suites = [xml] if xml.tag == "testsuite" else xml.findall(".//testsuite")
    counts = {k: sum(int(s.get(k, "0")) for s in suites) for k in ("tests", "failures", "errors", "skipped")}
    if counts != dict(tests=12, failures=0, errors=0, skipped=0):
        raise RuntimeError("All twelve cases must pass without skipped tests. Review and attach " + str(output / "pytest.log"))
    arcpy.AddMessage("PASS: all 12 tool/scenario cases. Review the generated Word reports and PNGs in " + str(output))
    arcpy.AddMessage("To report a problem with this run, review and attach " + str(output / "pytest.log"))


if __name__ == "__main__":
    main()
