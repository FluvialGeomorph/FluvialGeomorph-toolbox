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

def test_receipts_require_actual_matching_bridge():
    manifest=dict(bundle_id="bundle",lock_sha256="lock",r_version="4.6.0",platform="test",pandoc_version="3.8.3",
                  config=dict(packages=dict(fluvgeo=dict(sha="a"*40)),arcgis_binding=dict(version="1.0")))
    receipt=dict(case_id="feet/LevelOneReportb",bundle_id="bundle",backend_sha="a"*40,
                 lock_sha256="lock",r_version="4.6.0",platform="test",pandoc_version="3.8.3",library_verified=True,
                 arcgis_binding_loaded=True,arcgis_binding_version="1.0")
    verify_runtime(receipt,manifest,receipt["case_id"])
    for field,bad in (("arcgis_binding_loaded",False),("library_verified",False),("backend_sha","b"*40),
                      ("case_id","wrong"),("r_version","0.0"),("arcgis_binding_version","0.0"),("pandoc_version","0.0")):
        with pytest.raises(AssertionError):verify_runtime(dict(receipt,**{field:bad}),manifest,receipt["case_id"])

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
    assert blank["vert_units"]=="m" and blank["vertical_datum"]==""

def test_unavailable_arcpy_is_not_a_passing_license_test(tmp_path,monkeypatch):
    import builtins
    spec=importlib.util.spec_from_file_location("fg_licensed_runner",DIRECTORY/"run.py")
    runner=importlib.util.module_from_spec(spec);spec.loader.exec_module(runner)
    original=builtins.__import__
    def unavailable(name,*args,**kwargs):
        if name=="arcpy":raise ModuleNotFoundError("ArcGIS not installed for this test")
        return original(name,*args,**kwargs)
    monkeypatch.setattr(builtins,"__import__",unavailable)
    bundle=tmp_path/"bundle";bundle.mkdir()
    (bundle/"bundle.json").write_text("{}")
    out=tmp_path/"out";out.mkdir()
    monkeypatch.setattr(sys,"argv",["run.py","--bundle",str(bundle),"--output",str(out)])
    assert runner.main()==2
    evidence=json.loads((out/"licensed.json").read_text())
    assert evidence["status"]=="UNAVAILABLE" and len(evidence["cases"])==12
    assert not any(c["runtime_verified"] for c in evidence["cases"])


def test_evidence_redacts_pat_and_url_credentials(monkeypatch):
    spec=importlib.util.spec_from_file_location("fg_licensed_redact",DIRECTORY/"run.py")
    runner=importlib.util.module_from_spec(spec);spec.loader.exec_module(runner)
    monkeypatch.setenv("FG_TEST_PAT","fake-pat-for-tests-123")
    redacted=runner.redact("fake-pat-for-tests-123 https://example:fakepassword@example.org/path")
    assert "fake-pat" not in redacted and "fakepassword" not in redacted
