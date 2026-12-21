"""Update supported Reports help/execution links and fingerprint their runtime files.

Run locally with --apply before committing; --check validates shipped content.
The manifest identifies content and its Git base, never claims its own commit.
No Git command or Python installation is needed by an analyst running the report.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parents[2]
REPORTS = {
    "LevelOneReportb": ("Level 1 report", "_Level_1_Report_b.R"),
    "Level2Reportb": ("Level 2 report", "_Level_2_Report_b.R"),
    "Level3Report": ("Level 3 report", "_Level_3_Report.R"),
    "EstimateBankfull": ("bankfull estimation report", "_Estimate_Bankfull.R"),
}
FILES = ("FluvialGeomorph.atbx", "report/_Level_1_Report_b.R", "report/diagnostics.R",
         "install/FG_utils.R", "install/runtime-info.R", "install/package-refs.R",
         "report/_Level_2_Report_b.R", "report/_Level_3_Report.R", "report/_Estimate_Bankfull.R",
         "install/Test_Reports.py", "install/Test_Elevation_Reports.py", "tests/prepare-pro-tests.R",
         "tests/harness/fixtures.R", "tests/harness/core.R", "tests/arcgis_pro/report_protocol.py",
         "tests/arcgis_pro/report_worker.py", "tests/arcgis_pro/test_reports.py",
         "tests/arcgis_pro/protocol.py", "tests/arcgis_pro/fg_process.py",
         "tests/arcgis_pro/worker.py", "tests/arcgis_pro/test_level_1_tools.py")
MANIFEST = ROOT / "report/diagnostics-manifest.json"
HELP = ("Creates a Level 1 report. Writes a per-run diagnostic log and shows its path "
        "in Messages, with stage progress and relevant runtime/source information. "
        "Review the log before attaching it to an issue. Support: "
        "https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/blob/main/.github/SUPPORT.md")


def update_help(payloads):
    # ReachMetrics source was deliberately retired in 028b1e8; owner approved
    # removal of its stale entry. Do not touch other toolsets or parameter maps.
    result = {n: data for n, data in payloads.items() if not n.startswith("ReachMetrics.tool/")}
    content = json.loads(result["toolbox.content"])
    reports = content["toolsets"]["$rc:toolset6.name"]["tools"]
    if "ReachMetrics" in reports:
        reports.remove("ReachMetrics")
        result["toolbox.content"] = (json.dumps(content, indent=2) + "\n").encode()
    assert set(reports) == set(REPORTS), "Review changed Reports membership before packaging"
    for tool, (label, script) in REPORTS.items():
        prefix = tool + ".tool/"
        # The external wrapper matches the registered interface; discard stale
        # embedded copies only in supported Reports (not Graphs or Levels).
        result.pop(prefix + "tool.script.execute.R", None)
        assert result[prefix + "tool.script.execute.link"].decode().strip().replace("\\", "/").endswith("report/" + script)
        help_text = HELP.replace("a Level 1 report", "a " + label)
        name = prefix + "tool.content.rc"
        value = json.loads(result[name])
        value["map"].update(description=help_text, summary=help_text)
        result[name] = (json.dumps(value, indent=2) + "\n").encode()
        name = prefix + "tool.metadata.xml"
        if name in result:
            tree = ET.fromstring(result[name])
            tree.find("tool/summary").text = help_text
            result[name] = ET.tostring(tree, encoding="utf-8", xml_declaration=True)
    return result


def fingerprint(root=ROOT):
    def content(name):
        raw = (root / name).read_bytes()
        return raw if name.endswith(".atbx") else raw.replace(b"\r\n", b"\n")
    hashes = {name: hashlib.sha256(content(name)).hexdigest() for name in FILES}
    source_id = hashlib.sha256(json.dumps(hashes, sort_keys=True).encode()).hexdigest()
    return hashes, source_id


def pilot_archive_fingerprints(root=ROOT, tool="LevelOneReportb"):
    # Decompressed entries distinguish an altered report definition from a ZIP
    # container rewrite. The full archive fingerprint is retained separately.
    with zipfile.ZipFile(root / "FluvialGeomorph.atbx") as archive:
        return {entry.filename: hashlib.sha256(archive.read(entry)).hexdigest()
                for entry in archive.infolist()
                if entry.filename.startswith(tool + ".tool/") and not entry.is_dir()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    archive = ROOT / "FluvialGeomorph.atbx"
    with zipfile.ZipFile(archive) as z:
        entries = z.infolist()
        before = {e.filename: z.read(e) for e in entries}
    assert len(before) == len(entries), "Duplicate toolbox archive entries"
    after = update_help(before)
    changed = [n for n in before if n not in after or before[n] != after[n]]
    if args.apply and changed:
        with tempfile.NamedTemporaryFile(dir=ROOT, suffix=".atbx", delete=False) as temp:
            temporary = Path(temp.name)
        try:
            with zipfile.ZipFile(temporary, "w") as z:
                for entry in entries:
                    if entry.filename in after:
                        z.writestr(entry, after[entry.filename])
            temporary.replace(archive)
        finally:
            temporary.unlink(missing_ok=True)
    elif changed:
        raise SystemExit("Reports archive is stale; run with --apply")
    hashes, source_id = fingerprint()
    archive_entries = pilot_archive_fingerprints()
    report_entries = {tool: pilot_archive_fingerprints(tool=tool) for tool in REPORTS}
    if args.apply:
        base = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        MANIFEST.write_text(json.dumps(dict(schema="fg.report.source/1", source_id=source_id,
            git_base_commit=base, release="unreleased Reports diagnostics", hash_scope="SHA256; text CRLF normalized to LF",
            files=hashes, pilot_archive_entries=archive_entries, report_archive_entries=report_entries), indent=2) + "\n", encoding="utf-8")
    else:
        actual = json.loads(MANIFEST.read_text(encoding="utf-8"))
        assert actual["files"] == hashes and actual["source_id"] == source_id, "Pilot source manifest is stale"
        assert actual["pilot_archive_entries"] == archive_entries, "Pilot archive entry manifest is stale"
        assert actual["report_archive_entries"] == report_entries, "Reports archive entry manifest is stale"
    print("Reports archive and source manifest checked; changed entries:", len(changed))


if __name__ == "__main__":
    main()
