"""Offline tests never import ArcPy. Licensed execution is a separate profile."""
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import zipfile
import pytest

DIRECTORY=Path(__file__).parents[1]/"arcgis_pro"
sys.path.insert(0,str(DIRECTORY))
from protocol import CASE_IDS, TOOLS, case_parameters, close_series, verify_docx, verify_runtime

def test_all_twelve_cases_are_unique():
    assert len(CASE_IDS)==len(set(CASE_IDS))==12

def test_series_comparison_checks_interior_values_and_nodata():
    close_series([3,1,None,2],[1,2,3,None])
    with pytest.raises(AssertionError):close_series([1,2.5,3],[1,2,3])
    with pytest.raises(AssertionError):close_series([1,2,None],[1,2,3])

def test_receipts_check_actual_packages_without_an_r_version_policy():
    packages = {p: dict(version="1.0", sha="a"*40, path="C:/R/library/"+p)
                for p in ("fluvgeo", "RegionalCurve", "fluvgeodata", "arcgisbinding")}
    expected = dict(packages=packages, r_version="4.5.0")
    receipt = dict(case_id="feet/LevelOneReportb", packages=packages,
                   r_version="4.3.3", arcgis_binding_loaded=True)
    verify_runtime(receipt, expected, receipt["case_id"])
    for field, bad in (("arcgis_binding_loaded", False), ("case_id", "wrong")):
        with pytest.raises(AssertionError):
            verify_runtime(dict(receipt, **{field: bad}), expected, receipt["case_id"])
    for field, bad in (("version", "0.0"), ("sha", "b"*40), ("path", "C:/wrong/library")):
        changed = dict(packages, fluvgeo=dict(packages["fluvgeo"], **{field: bad}))
        with pytest.raises(AssertionError):
            verify_runtime(dict(receipt, packages=changed), expected, receipt["case_id"])


def test_archive_without_embedded_figures_is_not_a_report(tmp_path):
    path=tmp_path/"report.docx"
    with zipfile.ZipFile(path,"w") as z:z.writestr("word/document.xml","<document/>")
    with pytest.raises(AssertionError):verify_docx(path)


def test_template_media_cannot_hide_missing_report_body_figures(tmp_path):
    path=tmp_path/"incomplete.docx"
    with zipfile.ZipFile(path,"w") as z:
        z.writestr("word/document.xml",'<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'+"<w:drawing/>"*3+'</w:document>')
        for i in range(6):z.writestr(f"word/media/image{i}.png",b"unit-only-media")
    with pytest.raises(AssertionError,match="body figures"):verify_docx(path)

@pytest.mark.parametrize("tool",TOOLS)
def test_default_parameters_are_omitted_and_blank_is_explicit(tmp_path,tool):
    fixture=dict(units={u:dict(gdbs={y:f"{y}.gdb" for y in ("2016","2010","2006")},dem="dem.tif") for u in ("ft","m")})
    (tmp_path/"fixtures.json").write_text(json.dumps(fixture))
    feet,*_=case_parameters(tmp_path,"feet",tool,tmp_path/"out")
    assert "vert_units" not in feet and "vertical_datum" not in feet
    blank,*_=case_parameters(tmp_path,"blank",tool,tmp_path/"out")
    assert blank["vert_units"]=="m" and blank["vertical_datum"]=="NONE"

def test_unavailable_arcpy_fails_the_licensed_worker(tmp_path, monkeypatch):
    import builtins
    spec = importlib.util.spec_from_file_location("fg_licensed_worker", DIRECTORY / "worker.py")
    worker = importlib.util.module_from_spec(spec);spec.loader.exec_module(worker)
    original = builtins.__import__
    def unavailable(name, *args, **kwargs):
        if name == "arcpy":
            raise ModuleNotFoundError("ArcGIS not installed for this test")
        return original(name, *args, **kwargs)
    monkeypatch.setattr(builtins, "__import__", unavailable)
    monkeypatch.setenv("FG_ROLLOUT_RECEIPT", "")
    monkeypatch.setenv("R_USER_CACHE_DIR", "")
    monkeypatch.setattr(sys, "argv", ["worker.py", "--toolbox", str(tmp_path),
        "--fixtures", str(tmp_path / "fixtures"), "--expected", str(tmp_path / "session.json"),
        "--output", str(tmp_path / "case"), "--scenario", "feet", "--tool", "LevelOneReportb"])
    with pytest.raises(ModuleNotFoundError, match="ArcGIS not installed"):
        worker.main()


def test_evidence_redacts_pat_and_url_credentials(monkeypatch):
    from protocol import redact
    monkeypatch.setenv("FG_TEST_PAT","fake-pat-for-tests-123")
    redacted=redact("fake-pat-for-tests-123 https://example:fakepassword@example.org/path")
    assert "fake-pat" not in redacted and "fakepassword" not in redacted


def test_test_logs_mask_windows_accounts_and_unc_hosts_but_retain_useful_paths():
    from protocol import redact
    source = (r"C:\Users\Fixture Account\R\library C:/Users/Fixture Account/R/library "
              r"\\private-server\project\dem.tif https://github.com/org/repo?token=fictional-token")
    source += " " + repr([r"C:\Users\Fixture Account\R\library"])
    actual = redact(source)
    assert "Fixture Account" not in actual and "private-server" not in actual
    assert "fictional-token" not in actual
    assert "library" in actual and "project" in actual and "dem.tif" in actual
