"""Presets and evidence checks for the supported Reports; no ArcPy import here."""
import json
from pathlib import Path
import re

from protocol import case_parameters, read, verify_docx

REPORT_TOOLS = ("LevelOneReportb", "Level2Reportb", "Level3Report", "EstimateBankfull")
REPORT_SELECTIONS = {"All Reports": REPORT_TOOLS,
    **{label: (tool,) for label, tool in zip(
        ("Report - L1", "Report - L2", "Report - L3", "Estimate Bankfull"), REPORT_TOOLS)}}
REPORT_OUTPUTS = dict(zip(REPORT_TOOLS, (
    "Cole_Creek_R1_level_1_report_b.docx", "Cole_Creek_R1_103_5_level_2_report_b.docx",
    "Cole_Creek_R1_108_level_3_report.docx", "Cole_Creek_R1_105_bankfull_estimate.docx")))


def report_parameters(fixtures, tool, output):
    if tool not in REPORT_TOOLS:
        raise ValueError("Unsupported Report")
    fixtures, output = Path(fixtures), Path(output)
    if tool == "LevelOneReportb":
        args = case_parameters(fixtures, "feet", tool, output)[0]
        args["show_xs_map"] = False
        return args
    f = read(fixtures / "fixtures.json")["units"]["ft"]
    def fc(year, layer):
        return str(fixtures / f["gdbs"][year] / "feature_dataset" / layer)
    args = dict(stream="Cole Creek R1", flowline_fc=fc("2016", "flowline"),
        features_fc=fc("2016", "features"), dem=str(fixtures / f["dem"]),
        regions=["USA", "Eastern United States"], label_xs=True, show_xs_map=False,
        profile_units="feet", aerial=False, elevation=False, xs_label_freq=1,
        exaggeration=10, extent_factor=1.2, output_dir=str(output), output_format="word_document")
    for i, year in enumerate(("2016", "2010", "2006"), 1):
        args[f"survey_name_{i}"] = year
        if tool == "EstimateBankfull":
            args[f"xs_points_ch_{i}"] = fc(year, "riffle_channel_points")
            args[f"xs_points_fp_{i}"] = fc(year, "riffle_floodplain_points")
        else:
            args[f"xs_points_{i}"] = fc(year, "xs_50_points")
    if tool == "EstimateBankfull":
        args.update(xs_dims_fc=fc("2016", "riffle_channel_dims_L2"), bf_estimate=105,
                    from_elevation=104, to_elevation=106, by_elevation=0.2, stat="MAE")
    else:
        args["xs_fc"] = fc("2016", "xs_50")
        args["xs_dims_fc"] = fc("2016", "xs_50_dims_L2" if tool == "Level2Reportb" else "xs_50_dims_L3")
        if tool == "Level2Reportb":
            args.update(bf_estimate=103.5, channel_fc=fc("2016", "channel_103"),
                        floodplain_fc=fc("2016", "floodplain_112"))
        else:
            args.update(bf_estimate=108, banklines_fc=fc("2016", "banklines"))
    return args


def report_logs(output):
    return sorted((Path(output) / "cache").rglob("report-*.log"))


def include_report_logs(output, tool):
    # Standard pytest -s output is already streamed/redacted into pytest.log.
    # Keep partial R evidence as well when the worker fails or times out.
    for path in report_logs(output):
        print(f"BEGIN Report diagnostic {tool}: {path.name}", flush=True)
        print(path.read_text(encoding="utf-8-sig", errors="replace"), flush=True)
        print(f"END Report diagnostic {tool}", flush=True)


def read_metadata(path):
    lines = Path(path).read_text(encoding="utf-8-sig").splitlines()
    starts = [i for i, line in enumerate(lines) if line.endswith("BEGIN FG METADATA JSON")]
    assert starts, "Report log has no metadata snapshot"
    start = starts[-1]
    ends = [i for i in range(start + 1, len(lines)) if lines[i].endswith("END FG METADATA JSON")]
    assert ends, "Report log has an incomplete metadata snapshot"
    metadata = json.loads("\n".join(lines[start + 1:ends[0]]))
    assert any(re.search(r"\bEND " + re.escape(metadata["run_id"]) + r" (completed|completed_with_warnings) ", line)
               for line in lines[ends[0] + 1:]), "Report log has no completed footer"
    return metadata


def support_path(value):
    # Compare public log paths to Pro-selected paths without requiring account
    # or UNC host names to be exported in the Report log.
    value = str(value).replace("\\", "/").lower()
    value = re.sub(r"([a-z]:/users/)[^/]+", r"\1[user]", value)
    value = re.sub(r"(/(?:home|users)/)[^/]+", r"\1[user]", value)
    return re.sub(r"^//[^/]+/", "//[host]/", value)


def verify_report(output, tool, expected):
    output = Path(output)
    logs = report_logs(output)
    assert len(logs) == 1, "Expected exactly one per-run Report log in this case"
    x = read_metadata(logs[0])
    assert x["schema"] == "fg.report.diagnostics/1" and x["tool"] == tool, "Wrong Report identity"
    assert x["parent_case"] == f"Reports/{tool}", "Report log belongs to a different case"
    assert x["wrapper_returned"] is True and x["outcome"] in ("completed", "completed_with_warnings"), "Report did not complete"
    assert x["inputs"]["parameters"] and x["data_context"], "Missing Report input/header context"
    identity = x["identity"]
    assert identity["actual"] and all(f["matches_manifest"] is True for f in identity["actual"] if not f["file"].endswith(".atbx")), "Shipped source differs from manifest"
    audit = identity["pilot_archive_audit"]
    assert audit["tool"] == tool and audit["all_pilot_entries_match"] is True, "Report archive definition differs"
    if any(f["file"].endswith(".atbx") and f["matches_manifest"] is not True for f in identity["actual"]):
        print("Whole-archive fingerprint differs; active Report entries match. Difference outside this comparison remains recorded.", flush=True)
    runtime = x["runtime_loaded"]
    assert runtime["r_version"] == expected["r_version"], "Different Pro-selected R version"
    assert support_path(runtime["r_home"]) == support_path(expected["r_home"]), "Different Pro-selected R installation"
    packages = runtime["packages"]
    for name in ("fluvgeo", "RegionalCurve", "arcgisbinding"):
        actual, wanted = packages[name], expected["packages"][name]
        assert actual["loaded"] is True, f"{name} was not actually loaded by Pro"
        assert actual["loaded_version"] == wanted["version"], f"Different loaded {name} version"
        assert actual["disk_version"] == wanted["version"], f"Different installed {name} version"
        if re.fullmatch(r"[a-fA-F0-9]{40}", wanted.get("sha") or ""):
            assert actual["disk_source_sha"] == wanted["sha"], f"Different on-disk {name} source"
        # Loaded source SHAs remain explicitly unknown. Compare paths to the
        # Pro-selected library; do not infer loaded source from disk metadata.
        for field in ("loaded_path", "disk_path"):
            assert support_path(actual[field]) == support_path(wanted["path"]), f"Different {name} library"
    document = output / REPORT_OUTPUTS[tool]
    verify_docx(document)
    # The worker starts with an empty directory, so this cannot be an old file.
    assert document.stat().st_size > 0, "Empty Report output"
    return x
