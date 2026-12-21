"""Reports presets, actual-tool orchestration and diagnostic acceptance without Pro."""
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
from types import SimpleNamespace
import zipfile

import pytest

ROOT = Path(__file__).parents[2]
sys.path.insert(0, str(ROOT / "tests/arcgis_pro"))
from protocol import write
from report_protocol import REPORT_TOOLS, REPORT_OUTPUTS, report_parameters, verify_report


def module(file, name):
    spec = importlib.util.spec_from_file_location(name, ROOT / file)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def fixtures(directory):
    directory.mkdir()
    write(directory / "fixtures.json", dict(units=dict(ft=dict(
        gdbs={y: f"feet/survey-{y}.gdb" for y in ("2016", "2010", "2006")}, dem="feet/native-dem.tif")), payloads=[]))
    return directory


@pytest.mark.parametrize("tool", REPORT_TOOLS)
def test_report_presets_match_registered_interface_and_use_specialized_legacy_inputs(tmp_path, tool):
    args = report_parameters(fixtures(tmp_path / "fixtures"), tool, tmp_path / "output")
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        params = json.loads(archive.read(tool + ".tool/tool.content"))["params"]
    assert set(args) <= set(params)
    required = {name for name, param in params.items() if param.get("type") != "optional"}
    assert required <= set(args)
    assert args["output_format"] == "word_document" and args["output_dir"] == str(tmp_path / "output")
    assert args["show_xs_map"] is args["aerial"] is args["elevation"] is False
    assert [args[f"survey_name_{i}"] for i in (1, 2, 3)] == ["2016", "2010", "2006"]
    assert "vert_units" not in args and "vertical_datum" not in args  # Native defaults only.
    if tool == "EstimateBankfull":
        assert args["xs_dims_fc"].endswith("riffle_channel_dims_L2")
        assert args["xs_points_ch_3"].endswith("riffle_channel_points")
        assert args["xs_points_fp_3"].endswith("riffle_floodplain_points")
        assert (args["from_elevation"], args["to_elevation"], args["by_elevation"], args["bf_estimate"]) == (104, 106, .2, 105)
    elif tool != "LevelOneReportb":
        assert args["xs_dims_fc"].endswith("xs_50_dims_L2" if tool == "Level2Reportb" else "xs_50_dims_L3")
        assert args["bf_estimate"] == (103.5 if tool == "Level2Reportb" else 108)


@pytest.mark.parametrize("selection,count,mode", [
    ("All Reports", 4, "pass"), ("Report - L2", 1, "pass"), ("Estimate Bankfull", 1, "pass"),
    ("All Reports", 4, "preparation"), ("All Reports", 4, "pytest"),
    ("All Reports", 4, "skip"), ("All Reports", 4, "missing"), ("Report - L1", 1, "wrong-count"), ("All Reports", 4, "timeout"), ("All Reports", 4, "invalid-xml")])
def test_reports_tool_discovers_pro_runtime_and_requires_every_selected_case(tmp_path, monkeypatch, selection, count, mode):
    entry = module("install/Test_Elevation_Reports.py", "reports_entry")
    session = dict(r_home=str(tmp_path / "approved R"), r_version="organization-selected", library_paths=[str(tmp_path / "R library")])
    messages, outputs, calls = [], [], []
    monkeypatch.setitem(sys.modules, "arcpy", SimpleNamespace(
        GetParameterAsText=lambda i: str(tmp_path) if i == 0 else selection, AddMessage=messages.append,
        SetParameterAsText=lambda *x: outputs.append(x),
        ImportToolbox=lambda *x: SimpleNamespace(RInstallInfo=lambda: SimpleNamespace(getOutput=lambda _: json.dumps(session)))))
    (tmp_path / "python.exe").touch()
    monkeypatch.setattr(sys, "exec_prefix", str(tmp_path))
    def execute(args, log, **kwargs):
        calls.append(args)
        log.write_text("original cause", encoding="utf-8")
        assert kwargs["env"]["R_LIBS"] == session["library_paths"][0]
        if "--vanilla" in args:
            assert args[-1] == "reports" and args[0] == str(Path(session["r_home"]) / "bin/Rscript.exe")
            write(Path(args[-2]) / "session.json", dict(session, pandoc_directory="selected pandoc"))
            return SimpleNamespace(returncode=1 if mode == "preparation" else 0)
        assert args[1:4] == ["-u", "-m", "pytest"]
        target = next(a for a in args if "test_reports.py" in a)
        if count == 1:
            expected = {"Report - L2": "Level2Reportb", "Report - L1": "LevelOneReportb", "Estimate Bankfull": "EstimateBankfull"}[selection]
            assert target.endswith(f"::test_report[{expected}]")
        else:
            assert target.endswith("test_reports.py")
        assert kwargs["env"]["RSTUDIO_PANDOC"] == "selected pandoc"
        if mode == "timeout":
            raise subprocess.TimeoutExpired(args, 5160)
        if mode != "missing":
            result = Path(args[args.index("--junitxml") + 1])
            result.write_text(f'<testsuites><testsuite tests="{count if mode != "wrong-count" else 0}" failures="0" errors="0" skipped="{1 if mode == "skip" else 0}"/></testsuites>')
            if mode == "invalid-xml": result.write_text("unfinished XML")
        return SimpleNamespace(returncode=1 if mode == "pytest" else 0)
    import fg_process
    monkeypatch.setattr(fg_process, "run_logged", execute)
    if mode == "pass":
        entry.main("reports")
        assert outputs[0][0] == 2 and len(calls) == 2
    else:
        with pytest.raises(RuntimeError, match="preparation.log" if mode == "preparation" else "pytest.log"):
            entry.main("reports")
    assert any("BOTH pytest.log and preparation.log" in m for m in messages)
    assert any("no separate Report logs are needed" in m for m in messages)
    assert any(str(calls[0][-2]) in m and "Review and attach BOTH" in m for m in messages)
    assert any("test-results.xml is an automated summary" in m for m in messages)


def test_test_reports_external_entry_chooses_reports_profile(monkeypatch):
    entry = module("install/Test_Reports.py", "new_reports_entry")
    received = []
    monkeypatch.setitem(sys.modules, "Test_Elevation_Reports", SimpleNamespace(main=received.append))
    entry.main()
    assert received == ["reports"]


@pytest.mark.parametrize("mode", ["pass", "failure", "timeout", "changed-input"])
def test_reports_suite_uses_fresh_worker_and_includes_partial_r_log(tmp_path, monkeypatch, capsys, mode):
    suite = module("tests/arcgis_pro/test_reports.py", "reports_suite")
    paths = dict(toolbox=ROOT, expected=tmp_path / "session.json", output=tmp_path / "outputs", fixtures=fixtures(tmp_path / "fixtures"))
    source = paths["fixtures"] / "payload"; source.write_text("original")
    from protocol import sha
    manifest = json.loads((paths["fixtures"] / "fixtures.json").read_text())
    manifest["payloads"] = [dict(path="payload", sha256=sha(source))]
    write(paths["fixtures"] / "fixtures.json", manifest)
    def execute(args, log, **kwargs):
        assert args[0] == sys.executable and args[1].endswith("report_worker.py")
        assert args[-2:] == ["--tool", "Level2Reportb"]
        log.parent.mkdir(parents=True)
        log.write_text("original failure cause")
        cache = log.parent / "cache"; cache.mkdir()
        (cache / "report-test.log").write_text("partial native Report diagnostic")
        if mode == "timeout":
            raise subprocess.TimeoutExpired(args, 1200)
        if mode == "changed-input":
            source.write_text("changed")
        return SimpleNamespace(returncode=1 if mode == "failure" else 0)
    monkeypatch.setattr(suite, "run_logged", execute)
    if mode == "pass":
        suite.test_report("Level2Reportb", paths)
    elif mode == "timeout":
        with pytest.raises(subprocess.TimeoutExpired): suite.test_report("Level2Reportb", paths)
    else:
        with pytest.raises(AssertionError, match="original failure cause" if mode == "failure" else "fixture input changed"):
            suite.test_report("Level2Reportb", paths)
    assert "partial native Report diagnostic" in capsys.readouterr().out


def evidence(directory, tool):
    cache = directory / "cache"; cache.mkdir()
    packages = {p: dict(loaded=True, loaded_version="1.0", disk_version="1.0", disk_source_sha="a"*40, loaded_path=f"C:/Users/[user]/R/{p}", disk_path=f"C:/Users/[user]/R/{p}") for p in ("fluvgeo", "RegionalCurve", "arcgisbinding")}
    x = dict(schema="fg.report.diagnostics/1", run_id="report-test", tool=tool,
        parent_case=f"Reports/{tool}", wrapper_returned=True, outcome="completed",
        inputs=dict(parameters=[dict(name="stream")]), data_context=dict(flowline=dict(status="available")),
        identity=dict(actual=[dict(file="report/diagnostics.R", matches_manifest=True), dict(file="FluvialGeomorph.atbx", matches_manifest=True)],
                      pilot_archive_audit=dict(tool=tool, all_pilot_entries_match=True)), runtime_loaded=dict(packages=packages, r_version="4.5.3", r_home="C:/approved R"))
    document = directory / REPORT_OUTPUTS[tool]
    with zipfile.ZipFile(document, "w") as z:
        z.writestr("word/document.xml", '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' + '<w:drawing/>'*6 + '</w:body></w:document>')
        for i in range(6): z.writestr(f"word/media/image{i}.png", b"image")
    expected = dict(r_version="4.5.3", r_home="C:/approved R", packages={p: dict(version="1.0", sha="a"*40, path=f"C:/Users/Fixture Analyst/R/{p}") for p in packages})
    return x, expected, cache / "report-test.log"


@pytest.mark.parametrize("mode", ["pass", "zip-container", "wrong-tool", "wrong-case", "script-drift", "archive-drift", "not-loaded", "different-library", "different-version", "different-r", "different-r-home", "disk-source-drift", "partial", "missing-output"])
def test_report_acceptance_rejects_wrong_runtime_source_incomplete_logs_and_missing_products(tmp_path, mode):
    x, expected, log = evidence(tmp_path, "Level2Reportb")
    if mode == "wrong-tool": x["tool"] = "Level3Report"
    if mode == "wrong-case": x["parent_case"] = "another case"
    if mode == "script-drift": x["identity"]["actual"][0]["matches_manifest"] = False
    if mode == "zip-container": x["identity"]["actual"][1]["matches_manifest"] = False
    if mode == "archive-drift": x["identity"]["pilot_archive_audit"]["all_pilot_entries_match"] = False
    if mode == "not-loaded": x["runtime_loaded"]["packages"]["fluvgeo"]["loaded"] = False
    if mode == "different-library": x["runtime_loaded"]["packages"]["fluvgeo"]["loaded_path"] = "D:/another/R/fluvgeo"
    if mode == "different-version": x["runtime_loaded"]["packages"]["fluvgeo"]["loaded_version"] = "different"
    if mode == "disk-source-drift": x["runtime_loaded"]["packages"]["fluvgeo"]["disk_source_sha"] = "b"*40
    if mode == "different-r": x["runtime_loaded"]["r_version"] = "another R"
    if mode == "different-r-home": x["runtime_loaded"]["r_home"] = "D:/another R"
    if mode == "missing-output": (tmp_path / REPORT_OUTPUTS["Level2Reportb"]).unlink()
    log.write_text("INFO BEGIN FG METADATA JSON\n" + json.dumps(x) + "\nINFO END FG METADATA JSON\n" + ("" if mode == "partial" else "INFO END report-test completed last stage: done\n"))
    if mode in ("pass", "zip-container"):
        assert verify_report(tmp_path, "Level2Reportb", expected)["tool"] == "Level2Reportb"
    else:
        with pytest.raises((AssertionError, FileNotFoundError)):
            verify_report(tmp_path, "Level2Reportb", expected)


@pytest.mark.parametrize("mode", ["pass", "backend-failure", "stale"])
def test_report_worker_calls_the_selected_registered_tool_and_preserves_failures(tmp_path, monkeypatch, mode):
    worker = module("tests/arcgis_pro/report_worker.py", "reports_worker")
    source = fixtures(tmp_path / "fixtures")
    expected = tmp_path / "session.json"; write(expected, dict(packages={}))
    output = tmp_path / "case"; output.mkdir()
    (output / "execution.log").touch()
    if mode == "stale": (output / "old.docx").touch()
    monkeypatch.setattr(sys, "argv", ["report_worker.py", "--toolbox", str(ROOT), "--expected", str(expected),
        "--fixtures", str(source), "--output", str(output), "--tool", "EstimateBankfull"])
    calls, cleared = [], []
    def call(**params):
        calls.append(params)
        assert worker.os.environ["R_USER_CACHE_DIR"] == str(output / "cache")
        if mode == "backend-failure": raise RuntimeError("original Report failure")
        return SimpleNamespace(getMessages=lambda: "native messages")
    monkeypatch.setitem(sys.modules, "arcpy", SimpleNamespace(env=SimpleNamespace(), GetMessages=lambda: "native failure cause",
        ImportToolbox=lambda *x: SimpleNamespace(EstimateBankfull=call),
        management=SimpleNamespace(ClearWorkspaceCache=lambda: cleared.append(True))))
    checked = []
    monkeypatch.setattr(worker, "verify_report", lambda *x: checked.append(x))
    monkeypatch.setenv("R_USER_CACHE_DIR", "original-cache")
    monkeypatch.setenv("FG_ROLLOUT_RECEIPT", "original-receipt")
    if mode == "stale":
        with pytest.raises(AssertionError, match="not fresh"): worker.main()
        assert not calls
    elif mode == "backend-failure":
        with pytest.raises(RuntimeError, match="original Report failure"): worker.main()
        assert not checked
    else:
        worker.main()
        assert calls[0]["xs_dims_fc"].endswith("riffle_channel_dims_L2")
        assert checked[0][:2] == (output, "EstimateBankfull") and cleared == [True]


def test_new_tool_archive_is_external_and_only_lists_supported_reports():
    from report_protocol import REPORT_SELECTIONS
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        tool = json.loads(archive.read("TestReports.tool/tool.content"))
        resources = json.loads(archive.read("TestReports.tool/tool.content.rc"))["map"]
        assert resources["title"] == "Test Reports"
        assert list(tool["params"]) == ["output_folder", "report", "test_results"]
        selector = tool["params"]["report"]
        assert selector["value"] == "All Reports"
        assert [x["value"] for x in selector["domain"]["items"]] == list(REPORT_SELECTIONS)
        assert tool["params"]["test_results"]["direction"] == "out"
        assert archive.read("TestReports.tool/tool.script.execute.link") == b"../../install/Test_Reports.py"
        assert "TestReports.tool/tool.script.execute.py" not in archive.namelist()
        toolbox = json.loads(archive.read("toolbox.content"))
        install = next(s["tools"] for s in toolbox["toolsets"].values() if "InstallFGRpackages" in s["tools"])
        assert "TestReports" in install and "TestElevationReports" in install
