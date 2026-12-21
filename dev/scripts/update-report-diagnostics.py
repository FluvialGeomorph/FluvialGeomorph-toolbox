"""Update only Level 1 Report help, then fingerprint the pilot's runtime files.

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
FILES = ("FluvialGeomorph.atbx", "report/_Level_1_Report_b.R", "report/diagnostics.R",
         "install/FG_utils.R", "install/runtime-info.R", "install/package-refs.R")
MANIFEST = ROOT / "report/diagnostics-manifest.json"
HELP = ("Creates a Level 1 report. Writes a per-run diagnostic log and shows its path "
        "in Messages, with stage progress and relevant runtime/source information. "
        "Review the log before attaching it to an issue. Support: "
        "https://github.com/FluvialGeomorph/FluvialGeomorph-toolbox/blob/main/.github/SUPPORT.md")


def update_help(payloads):
    result = dict(payloads)
    name = "LevelOneReportb.tool/tool.content.rc"
    value = json.loads(result[name])
    value["map"].update(description=HELP, summary=HELP)
    result[name] = (json.dumps(value, indent=2) + "\n").encode()
    name = "LevelOneReportb.tool/tool.metadata.xml"
    tree = ET.fromstring(result[name])
    tree.find("tool/summary").text = HELP
    result[name] = ET.tostring(tree, encoding="utf-8", xml_declaration=True)
    return result


def fingerprint(root=ROOT):
    def content(name):
        raw = (root / name).read_bytes()
        return raw if name.endswith(".atbx") else raw.replace(b"\r\n", b"\n")
    hashes = {name: hashlib.sha256(content(name)).hexdigest() for name in FILES}
    source_id = hashlib.sha256(json.dumps(hashes, sort_keys=True).encode()).hexdigest()
    return hashes, source_id


def pilot_archive_fingerprints(root=ROOT):
    # Decompressed entries distinguish an altered report definition from a ZIP
    # container rewrite. The full archive fingerprint is retained separately.
    with zipfile.ZipFile(root / "FluvialGeomorph.atbx") as archive:
        return {entry.filename: hashlib.sha256(archive.read(entry)).hexdigest()
                for entry in archive.infolist()
                if entry.filename.startswith("LevelOneReportb.tool/") and not entry.is_dir()}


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
    changed = [n for n in before if before[n] != after[n]]
    if args.apply and changed:
        with tempfile.NamedTemporaryFile(dir=ROOT, suffix=".atbx", delete=False) as temp:
            temporary = Path(temp.name)
        try:
            with zipfile.ZipFile(temporary, "w") as z:
                for entry in entries:
                    z.writestr(entry, after[entry.filename])
            temporary.replace(archive)
        finally:
            temporary.unlink(missing_ok=True)
    elif changed:
        raise SystemExit("Level 1 Report help is stale; run with --apply")
    hashes, source_id = fingerprint()
    archive_entries = pilot_archive_fingerprints()
    if args.apply:
        base = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        MANIFEST.write_text(json.dumps(dict(schema="fg.report.source/1", source_id=source_id,
            git_base_commit=base, release="unreleased pilot", hash_scope="SHA256; text CRLF normalized to LF",
            files=hashes, pilot_archive_entries=archive_entries), indent=2) + "\n", encoding="utf-8")
    else:
        actual = json.loads(MANIFEST.read_text(encoding="utf-8"))
        assert actual["files"] == hashes and actual["source_id"] == source_id, "Pilot source manifest is stale"
        assert actual["pilot_archive_entries"] == archive_entries, "Pilot archive entry manifest is stale"
    print("Pilot help and source manifest checked; changed help entries:", len(changed))


if __name__ == "__main__":
    main()
