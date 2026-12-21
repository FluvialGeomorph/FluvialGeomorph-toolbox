"""Pure acceptance checks shared by licensed workers and offline regression tests."""
import hashlib
import json
import math
import os
import re
from pathlib import Path
import xml.etree.ElementTree as ET
import zipfile

TOOLS = ("LevelOneReportb", "LongitudinalProfileCompare", "XSComparePlotL1", "XSMetricsPlotL1")
SCENARIOS = ("feet", "meters", "blank")
CASE_IDS = tuple(f"{s}/{t}" for s in SCENARIOS for t in TOOLS)

def redact(text):
    for name,value in os.environ.items():
        if value and len(value)>=4 and re.search(r"TOKEN|SECRET|PASSWORD|CREDENTIAL|PRIVATE_KEY|API_KEY|ACCESS_KEY|AUTHORIZATION|(^|_)PAT($|_)",name,re.I):
            text=text.replace(value,"<redacted>")
    text=re.sub(r"(https?://)[^ /:@]+:[^ /@]+@",lambda m:m.group(1)+"<redacted>@",text)
    text = text.replace(str(Path.home()), "<home>").replace(Path.home().as_posix(), "<home>")
    text = re.sub(r"(?i)([a-z]:[/\\]+Users[/\\]+)[^/\\\r\n]+", r"\1[user]", text)
    text = re.sub(r"(/(?:home|Users)/)[^/\r\n]+", r"\1[user]", text)
    text = re.sub(r"(?<![a-zA-Z0-9:])([/\\]{2,})[^/\\\r\n]+([/\\]+)", r"\1[host]\2", text)
    text = re.sub(r"(?i)(https?://[^\s<>\"'?#]+)[?#][^\s<>\"']*", r"\1?[redacted]", text)
    text = re.sub(r"(?i)((?:password|token|secret|authorization)\s*[=:]\s*)[^\r\n,;]+", r"\1[secret]", text)
    return text

def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""): h.update(block)
    return h.hexdigest()

def read(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))

def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2), encoding="utf-8")

def verify_runtime(receipt, expected, case_id):
    assert receipt["case_id"] == case_id, "Receipt belongs to a different case"
    assert receipt["arcgis_binding_loaded"] is True, "No actual R-ArcGIS Bridge execution"
    # Compare the packages actually selected by Pro, without imposing an R
    # version policy or requiring a special package-library layout.
    for package in ("fluvgeo", "RegionalCurve", "fluvgeodata", "arcgisbinding"):
        actual, wanted = receipt["packages"][package], expected["packages"][package]
        assert actual["version"] == wanted["version"], f"Different installed {package} version"
        assert actual.get("sha") == wanted.get("sha"), f"Different installed {package} source"
        assert os.path.normcase(os.path.normpath(actual["path"])) == os.path.normcase(os.path.normpath(wanted["path"])), f"Different {package} library"

def close_range(actual, expected):
    assert len(actual) == len(expected) == 2, "Missing elevation range"
    # Only serialization/roundoff tolerance; this is not a science-method tolerance.
    assert all(math.isfinite(a) and math.isclose(a, b, rel_tol=1e-12, abs_tol=1e-12)
               for a, b in zip(actual, expected)), "Native elevation values changed"

def close_series(actual, expected):
    assert len(actual) == len(expected), "Elevation point count differs"
    assert actual.count(None) == expected.count(None), "Elevation NoData count differs"
    actual, expected = sorted(x for x in actual if x is not None), sorted(x for x in expected if x is not None)
    assert all(math.isfinite(a) and math.isclose(a,b,rel_tol=1e-12,abs_tol=1e-12)
               for a,b in zip(actual,expected)), "Elevation series changed"

def verify_plot(receipt, fixture, tool, unit, datum, directory):
    assert receipt["vert_units"] == unit and receipt["vertical_datum"] == datum, "Bridge settings differ"
    if tool == "XSMetricsPlotL1":
        reference = " ".join(x for x in (datum, unit) if x)
        labels = (f"Elevation ({reference})", f"Smoothed Elevation ({reference})")
        assert all(x in receipt["facets"] for x in labels), "Wrong metric elevation labels"
        close_range(receipt["ranges"][labels[0]], fixture["expected"]["raw_metrics"])
        close_range(receipt["ranges"][labels[1]], fixture["expected"]["smoothed"])
        close_series(receipt["series"][labels[0]], fixture["expected"]["metric_series"])
        close_series(receipt["series"][labels[1]], fixture["expected"]["smoothed_series"])
    else:
        reference = " ".join(x for x in (datum, "feet" if unit == "ft" else "meters") if x)
        assert receipt["ylabel"] == f"Elevation ({reference})", "Wrong graph elevation label"
        field, expected = ("Z", "flowline") if tool == "LongitudinalProfileCompare" else ("DEM_Z", "sections")
        close_range(receipt["ranges"][field], fixture["expected"][expected])
        close_series(receipt["series"][field], fixture["expected"][expected + "_series"])
    image = Path(directory) / "plot.png"
    assert image.stat().st_size > 1000 and sha(image) == receipt["image_sha256"], "Graph image missing/changed"

def verify_docx(path):
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None, "Corrupt Word archive"
        body=ET.fromstring(archive.read("word/document.xml"))
        assert len([n for n in archive.namelist() if n.startswith("word/media/")]) >= 6, "Missing report figures"
        assert len(body.findall(".//{http://schemas.openxmlformats.org/wordprocessingml/2006/main}drawing")) >= 6, "Missing report body figures"

def case_parameters(fixtures, scenario, tool, output):
    fixtures, output = Path(fixtures), Path(output)
    unit = "ft" if scenario == "feet" else "m"
    datum = {"feet": "NAVD88", "meters": "Test project reference", "blank": ""}[scenario]
    f = read(fixtures / "fixtures.json")["units"][unit]
    def fc(y, layer):
        return str(fixtures / f["gdbs"][y] / "feature_dataset" / layer)
    if tool == "XSMetricsPlotL1":
        args = dict(xs_dimensions_fc=fc("2016", "xs_50_dims_L1"), features_fc=fc("2016", "features"),
                    label_xs=True, xs_label_freq=1, profile_units="feet")
    elif tool == "XSComparePlotL1":
        args = dict(stream="Cole Creek R1", xs_number=64, extent="all")
    elif tool == "LongitudinalProfileCompare":
        args = dict(stream="Cole Creek R1", features_fc=fc("2016", "features"), profile_units="feet")
    else:
        args = dict(stream="Cole Creek R1", flowline_fc=fc("2016", "flowline"),
                    xs_dimensions_fc=fc("2016", "xs_50_dims_L1"), features_fc=fc("2016", "features"),
                    channel_fc=fc("2016", "channel_103"), floodplain_fc=fc("2016", "floodplain_112"),
                    dem=str(fixtures / f["dem"]), show_xs_map=True, profile_units="feet", aerial=False,
                    elevation=False, xs_label_freq=1, exaggeration=10, extent_factor=1.2,
                    output_dir=str(output), output_format="word_document")
    if tool != "XSMetricsPlotL1":
        for i, y in enumerate(("2016", "2010", "2006"), 1):
            args[f"survey_name_{i}"] = y
            if tool != "XSComparePlotL1": args[f"flowline_points_{i}"] = fc(y, "flowline_points")
            if tool != "LongitudinalProfileCompare": args[f"xs_points_{i}"] = fc(y, "xs_50_points")
    # An empty optional GP argument requests its default, rather than clearing
    # NAVD88. NONE is an explicit String understood by the R wrapper.
    if scenario != "feet": args.update(vert_units=unit, vertical_datum=datum or "NONE")
    return args, unit, datum, f
