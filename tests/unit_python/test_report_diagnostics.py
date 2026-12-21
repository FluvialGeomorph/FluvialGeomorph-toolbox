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
