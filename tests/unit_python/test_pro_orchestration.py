"""Offline tests of the Pro entry point and its standard pytest invocation."""
import importlib.util
import json
from pathlib import Path
import sys
from types import SimpleNamespace
import zipfile
import pytest

ROOT = Path(__file__).parents[2]
sys.path.insert(0, str(ROOT / "tests/arcgis_pro"))
from protocol import CASE_IDS, write


def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


@pytest.mark.parametrize("case_id", CASE_IDS)
def test_pytest_case_invokes_the_actual_registered_tool_in_a_fresh_worker(tmp_path, monkeypatch, case_id):
    suite = module(ROOT / "tests/arcgis_pro/test_level_1_tools.py", "fg_registered_cases")
    paths = {name: tmp_path / name for name in ("toolbox", "output", "fixtures", "expected")}
    paths["fixtures"].mkdir()
    write(paths["fixtures"] / "fixtures.json", dict(payloads=[]))
    calls = []
    def execute(args, **kwargs):
        calls.append(args)
        assert args[0] == sys.executable
        assert args[args.index("--scenario") + 1] + "/" + args[args.index("--tool") + 1] == case_id
        return SimpleNamespace(returncode=0, stdout="", stderr="")
    monkeypatch.setattr(suite.subprocess, "run", execute)
    suite.test_registered_tool(case_id, paths)
    assert len(calls) == 1
    monkeypatch.setattr(suite.subprocess, "run", lambda *a, **k: SimpleNamespace(returncode=1, stdout="failed", stderr=""))
    with pytest.raises(AssertionError, match="failed"):
        suite.test_registered_tool(case_id, paths)


@pytest.mark.parametrize("mode", ["pass", "preparation", "pytest", "skip", "missing-report"])
def test_pro_entry_point_uses_native_pytest_results(tmp_path, monkeypatch, mode):
    entry = module(ROOT / "install/Test_Elevation_Reports.py", "fg_pro_entry")
    rhome = tmp_path / "approved R"
    session = dict(r_home=str(rhome), r_version="4.3.3", library_paths=[str(tmp_path / "user library")])
    messages, outputs, calls = [], [], []
    fake = SimpleNamespace(GetParameterAsText=lambda _: str(tmp_path), AddMessage=messages.append,
        AddError=messages.append, SetParameterAsText=lambda *x: outputs.append(x),
        ImportToolbox=lambda *x: SimpleNamespace(RInstallInfo=lambda: SimpleNamespace(getOutput=lambda _: json.dumps(session))))
    monkeypatch.setitem(sys.modules, "arcpy", fake)
    (tmp_path / "python.exe").touch()
    monkeypatch.setattr(sys, "exec_prefix", str(tmp_path))
    monkeypatch.setenv("RSTUDIO_PANDOC", "original")
    def execute(args, **kwargs):
        calls.append(args)
        assert kwargs["env"]["R_LIBS"] == session["library_paths"][0]
        if "--vanilla" in args:
            assert args[0] == str(rhome / "bin" / "Rscript.exe")
            write(Path(args[-1]) / "session.json", dict(session, pandoc_directory="auto-discovered"))
            return SimpleNamespace(returncode=1 if mode == "preparation" else 0, stdout="preparation", stderr="")
        assert args[1:3] == ["-m", "pytest"]
        assert kwargs["env"]["RSTUDIO_PANDOC"] == "auto-discovered"
        result = Path(args[args.index("--junitxml") + 1])
        if mode != "missing-report":
            result.write_text('<testsuites><testsuite tests="12" failures="0" errors="0" skipped="' + ("1" if mode == "skip" else "0") + '"/></testsuites>')
        return SimpleNamespace(returncode=1 if mode == "pytest" else 0, stdout="pytest result", stderr="")
    monkeypatch.setattr(entry.subprocess, "run", execute)
    if mode == "pass":
        entry.main()
        assert len(calls) == 2 and len(outputs) == 1
    else:
        with pytest.raises(RuntimeError):
            entry.main()
        assert len(calls) == (1 if mode == "preparation" else 2)
    assert entry.os.environ["RSTUDIO_PANDOC"] == "original"


def test_archive_updater_is_idempotent_and_bounded():
    updater = module(ROOT / "dev/scripts/update-install-tools.py", "fg_archive_update")
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        before = {e.filename: archive.read(e) for e in archive.infolist()}
    assert updater.update_payloads(before) == before
    # Simulate old help. Only the Install tools and toolset list can change.
    modified = dict(before)
    name = "InstallFGRpackages.tool/tool.content.rc"
    help_text = json.loads(modified[name])
    help_text["map"]["title"] = "Needs repair"
    modified[name] = json.dumps(help_text).encode()
    after = updater.update_payloads(modified)
    assert [n for n in after if after[n] != modified.get(n)] == [name]
    installer = json.loads(after["InstallFGRpackages.tool/tool.content"])
    assert list(installer["params"]) == ["reinstall", "developer_tests", "cran_repository"]
    repository = installer["params"]["cran_repository"]
    assert repository["value"] == "https://cran.rstudio.com"
    assert repository["type"] == "optional"
    assert repository["direction"] == "in"
    assert repository["datatype"]["type"] == "GPString"
    assert installer["params"]["developer_tests"]["value"] == "false"
    assert installer["params"]["developer_tests"]["type"] == "optional"
    assert installer["params"]["reinstall"]["value"] == "false"
    for tool in ("InstallFGRpackages", "RInstallInfo", "TestElevationReports"):
        assert not any(n.startswith(tool + ".tool/tool.script.execute.") and n.endswith((".R", ".py")) for n in after)
