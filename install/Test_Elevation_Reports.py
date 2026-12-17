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
    from protocol import write, read, redact
    destination = arcpy.GetParameterAsText(0) or arcpy.env.scratchFolder
    output = Path(destination) / ("FG elevation tests " + datetime.now().strftime("%Y%m%d-%H%M%S-%f"))
    output.mkdir(parents=True, exist_ok=False)
    arcpy.AddMessage("Results: " + str(output))
    toolbox = arcpy.ImportToolbox(str(root / "FluvialGeomorph.atbx"), "fg_test_setup")
    session = json.loads(toolbox.RInstallInfo().getOutput(0))
    write(output / "pro-session.json", session)
    rscript = Path(session["r_home"]) / "bin" / "Rscript.exe"
    environment = dict(os.environ, R_LIBS=os.pathsep.join(session["library_paths"]),
                       R_LIBS_USER=os.pathsep.join(session["library_paths"]), PYTHONDONTWRITEBYTECODE="1")
    arcpy.AddMessage("Preparing disposable feet/metre fixtures with R " + session["r_version"] + "...")
    try:
        run = subprocess.run([str(rscript), "--vanilla", str(root / "tests" / "prepare-pro-tests.R"),
                              str(root), str(output / "pro-session.json"), str(output)],
                             cwd=str(root), capture_output=True, text=True, env=environment, timeout=1800)
    except subprocess.TimeoutExpired as error:
        raise RuntimeError("Test data preparation exceeded 30 minutes. Results: " + str(output)) from error
    log = redact(run.stdout + run.stderr)
    (output / "preparation.log").write_text(log, encoding="utf-8")
    if run.returncode:
        arcpy.AddError(log)
        raise RuntimeError("Test preparation failed. See " + str(output / "preparation.log"))
    prepared = read(output / "session.json")
    python = Path(sys.exec_prefix) / "python.exe"
    if not python.is_file():
        raise RuntimeError("Cannot locate the active ArcGIS Python executable: " + str(python))
    environment.update(RSTUDIO_PANDOC=prepared["pandoc_directory"],
                       PYTEST_DISABLE_PLUGIN_AUTOLOAD="1", PYTEST_ADDOPTS="")
    result = output / "test-results.xml"
    arcpy.AddMessage("Running 12 cases with pytest. Reports and maps may take several minutes.")
    run = subprocess.run([str(python), "-m", "pytest", "-p", "no:cacheprovider",
        str(root / "tests/arcgis_pro/test_level_1_tools.py"), "--fg-toolbox", str(root),
        "--fg-output", str(output / "licensed"), "--fg-fixtures", str(output / "fixtures"),
        "--fg-expected", str(output / "session.json"), "--junitxml", str(result), "-v"],
        cwd=str(root), capture_output=True, text=True, env=environment, timeout=15000)
    log = redact(run.stdout + run.stderr)
    (output / "pytest.log").write_text(log, encoding="utf-8")
    arcpy.AddMessage(log)
    arcpy.SetParameterAsText(1, str(result))
    if run.returncode or not result.exists():
        raise RuntimeError("Elevation tests did not pass. See " + str(result))
    xml = ET.parse(result).getroot()
    suites = [xml] if xml.tag == "testsuite" else xml.findall(".//testsuite")
    counts = {k: sum(int(s.get(k, "0")) for s in suites) for k in ("tests", "failures", "errors", "skipped")}
    if counts != dict(tests=12, failures=0, errors=0, skipped=0):
        raise RuntimeError("All twelve cases must pass without skipped tests. See " + str(result))
    arcpy.AddMessage("PASS: all 12 tool/scenario cases. Review the generated Word reports and PNGs in " + str(output))


if __name__ == "__main__":
    main()
