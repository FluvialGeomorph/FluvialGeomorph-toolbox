"""Source identity and archive boundaries for the Reports-only pilot."""
import importlib.util
import json
from pathlib import Path
import zipfile

ROOT = Path(__file__).parents[2]
spec = importlib.util.spec_from_file_location("fg_report_packaging", ROOT / "dev/scripts/update-report-diagnostics.py")
packaging = importlib.util.module_from_spec(spec)
spec.loader.exec_module(packaging)


def test_report_help_is_idempotent_and_changes_only_the_pilot_help():
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        before = {e.filename: archive.read(e) for e in archive.infolist()}
    assert packaging.update_help(before) == before
    changed = dict(before)
    name = "LevelOneReportb.tool/tool.content.rc"
    value = json.loads(changed[name])
    value["map"]["description"] = "old help"
    changed[name] = json.dumps(value).encode()
    after = packaging.update_help(changed)
    assert [n for n in after if after[n] != changed[n]] == [name]
    definition = json.loads(after["LevelOneReportb.tool/tool.content"])
    assert list(definition["params"])[-2:] == ["vert_units", "vertical_datum"]
    assert after["LevelOneReportb.tool/tool.script.execute.link"] == before["LevelOneReportb.tool/tool.script.execute.link"]


def test_fingerprints_survive_windows_checkout_but_detect_source_changes(tmp_path):
    for name in packaging.FILES:
        target = tmp_path / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(b"binary\r\n" if name.endswith(".atbx") else b"source\n")
    original = packaging.fingerprint(tmp_path)
    script = tmp_path / "report/diagnostics.R"
    script.write_bytes(b"source\r\n")
    assert packaging.fingerprint(tmp_path) == original
    script.write_bytes(b"changed\n")
    assert packaging.fingerprint(tmp_path) != original


def test_shipped_manifest_matches_current_runtime_files():
    shipped = json.loads(packaging.MANIFEST.read_text())
    hashes, source_id = packaging.fingerprint()
    assert shipped["files"] == hashes
    assert shipped["source_id"] == source_id
    assert shipped["pilot_archive_entries"] == packaging.pilot_archive_fingerprints()
    assert len(shipped["git_base_commit"]) == 40
    assert "report/_Level_1_Report.R" not in packaging.FILES
    assert "report/_Level_2_Report.R" not in packaging.FILES


def test_all_supported_reports_have_external_execution_and_entry_baselines():
    shipped = json.loads(packaging.MANIFEST.read_text())
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        names = archive.namelist()
        toolbox = json.loads(archive.read("toolbox.content"))
        assert set(toolbox["toolsets"]["$rc:toolset6.name"]["tools"]) == set(packaging.REPORTS)
        assert not any(n.startswith("ReachMetrics.tool/") for n in names)
        for tool, (_, script) in packaging.REPORTS.items():
            prefix = tool + ".tool/"
            assert prefix + "tool.script.execute.R" not in names
            assert archive.read(prefix + "tool.script.execute.link").decode().replace("\\", "/").strip().endswith("report/" + script)
            assert shipped["report_archive_entries"][tool] == packaging.pilot_archive_fingerprints(tool=tool)


def test_packaging_removes_only_authorized_stale_payloads_and_preserves_other_toolsets():
    with zipfile.ZipFile(ROOT / "FluvialGeomorph.atbx") as archive:
        before = {e.filename: archive.read(e) for e in archive.infolist()}
    stale = dict(before)
    for tool in packaging.REPORTS:
        stale[tool + ".tool/tool.script.execute.R"] = b"obsolete execution copy"
    stale["ReachMetrics.tool/tool.content"] = b"obsolete definition"
    content = json.loads(stale["toolbox.content"])
    content["toolsets"]["$rc:toolset6.name"]["tools"].append("ReachMetrics")
    stale["toolbox.content"] = json.dumps(content).encode()
    # Explicitly protect deferred mixed definitions in other toolsets.
    stale["XSComparePlotL2.tool/tool.script.execute.R"] = b"unrelated held copy"
    after = packaging.update_help(stale)
    for name, payload in before.items():
        if name == "toolbox.content":
            assert json.loads(after[name]) == json.loads(payload)
        elif name == "XSComparePlotL2.tool/tool.script.execute.R":
            assert after[name] == b"unrelated held copy"
        else:
            assert after[name] == payload
    assert not any(n.startswith("ReachMetrics.tool/") for n in after)
    assert not any(tool + ".tool/tool.script.execute.R" in after for tool in packaging.REPORTS)
    assert packaging.update_help(after) == after
