"""Maintain Install definitions and Level 1 datum help; no ArcGIS dependency.

Run with --apply to replace the archive. Other entry payloads remain unchanged.
"""
import argparse
import json
from pathlib import Path
import tempfile
import xml.etree.ElementTree as ET
import zipfile


def update_payloads(payloads):
    result = dict(payloads)
    def read(name):
        return json.loads(result[name])
    def put(name, value):
        result[name] = (json.dumps(value, indent=2) + "\n").encode()
    install = "InstallFGRpackages.tool/"
    info = "RInstallInfo.tool/"
    description = "Installs the selected FG revisions and required reporting packages using pak and Pro's R user library. Checks repository access and source build tools; Messages gives a persistent run log. Uses Posit's public CRAN mirror unless an approved repository is entered. Developer data is off by default. Restart Pro after installation."
    definition = read(install + "tool.content")
    definition["params"]["developer_tests"] = dict(type="optional", displayname="$rc:developer_tests.title", datatype=dict(type="GPBoolean"), value="false")
    definition["params"]["cran_repository"] = dict(type="optional", direction="in", displayname="$rc:cran_repository.title", description="$rc:cran_repository.description", datatype=dict(type="GPString"), value="https://cran.rstudio.com")
    put(install + "tool.content", definition)
    rc = read(install + "tool.content.rc")
    rc["map"].update(title="Install R Packages", description=description, summary=description)
    rc["map"]["developer_tests.title"] = "Include developer test data"
    rc["map"]["cran_repository.title"] = "CRAN repository (optional)"
    repository_help = "Defaults to https://cran.rstudio.com (Posit's public mirror). Enter an organization-approved HTTPS CRAN-compatible mirror or Posit Package Manager URL if needed. Blank uses the default. Applies only to this installation; no automatic mirror fallback."
    rc["map"]["cran_repository.description"] = repository_help
    put(install + "tool.content.rc", rc)
    tree = ET.fromstring(result[install + "tool.metadata.xml"])
    tree.find("tool/summary").text = description
    tree.find("dataIdInfo/idCitation/resTitle").text = "Install R Packages"
    tree.find("tool/parameters/param/dialogReference").text = "False installs or updates the selected FG revisions as needed. True reinstalls those FG packages. Close other R applications and run before analysis tools."
    parameters = tree.find("tool/parameters")
    parameter = parameters.find("param[@name='developer_tests']")
    if parameter is None:
        parameter = ET.SubElement(parameters, "param", dict(name="developer_tests", direction="Input", type="Optional", displayname="Include developer test data", datatype="GPBoolean"))
        ET.SubElement(parameter, "dialogReference")
    parameter.find("dialogReference").text = "Leave unchecked for normal use. Check only to install the large fluvgeodata fixtures for optional developer deployment tests."
    parameter = parameters.find("param[@name='cran_repository']")
    if parameter is None:
        parameter = ET.SubElement(parameters, "param", dict(name="cran_repository", direction="Input", type="Optional", displayname="CRAN repository (optional)", datatype="GPString"))
        ET.SubElement(parameter, "dialogReference")
    parameter.find("dialogReference").text = repository_help
    result[install + "tool.metadata.xml"] = ET.tostring(tree, encoding="utf-8", xml_declaration=True)
    definition = read(info + "tool.content")
    definition["params"] = {"runtime_info": dict(type="derived", direction="out", displayname="$rc:runtime_info.title", datatype=dict(type="GPString"))}
    put(info + "tool.content", definition)
    rc = read(info + "tool.content.rc")
    rc["map"]["runtime_info.title"] = "R runtime information"
    put(info + "tool.content.rc", rc)
    name = "TestElevationReports"
    folder = name + ".tool/"
    result[folder] = b""
    title = "Test Elevation Reports (Developer)"
    description = "Optional developer acceptance tests; not required for regular users. Requires Include developer test data during installation. Tests all four Level 1 report/graph tools with disposable feet/NAVD88, metre/custom and metre/blank-datum data. Review generated Word reports and PNGs."
    definition = dict(type="ScriptTool", displayname="$rc:title", app_ver="13.2", description="$rc:description", product="100", params={
        "output_folder": dict(type="optional", displayname="$rc:output_folder.title", datatype=dict(type="DEFolder")),
        "test_results": dict(type="derived", direction="out", displayname="$rc:test_results.title", datatype=dict(type="DEFile"))})
    put(folder + "tool.content", definition)
    put(folder + "tool.content.rc", {"map": dict(title=title, description=description, summary=description,
        **{"output_folder.title": "Results folder (optional)", "test_results.title": "Test results"})})
    result[folder + "tool.script.execute.link"] = b"../../install/Test_Elevation_Reports.py"
    result[folder + "tool.script.validate.py"] = payloads[info + "tool.script.validate.py"]
    tree = ET.fromstring(payloads[info + "tool.metadata.xml"])
    tree.find("tool").set("name", name)
    tree.find("tool").set("displayname", title)
    tree.find("tool/summary").text = description
    tree.find("dataIdInfo/idCitation/resTitle").text = title
    result[folder + "tool.metadata.xml"] = ET.tostring(tree, encoding="utf-8", xml_declaration=True)
    definition = read("toolbox.content")
    tools = next(s["tools"] for s in definition["toolsets"].values() if "InstallFGRpackages" in s["tools"])
    if name not in tools:
        tools.append(name)
    put("toolbox.content", definition)
    # Keep parameter order/defaults and external execution links unchanged.
    datum_help = ("Project elevation reference label only. Defaults to NAVD88 for compatibility. "
                  "Enter NONE to omit an unknown datum, including in Python/ModelBuilder calls "
                  "where an empty argument requests the default. Does not transform elevations "
                  "or establish a datum from units.")
    for tool in ("LevelOneReportb", "LongitudinalProfileCompare", "XSComparePlotL1", "XSMetricsPlotL1"):
        folder = tool + ".tool/"
        definition = read(folder + "tool.content")
        key = definition["params"]["vertical_datum"]["description"].removeprefix("$rc:")
        rc = read(folder + "tool.content.rc")
        rc["map"][key] = datum_help
        put(folder + "tool.content.rc", rc)
        if folder + "tool.metadata.xml" in result:
            tree = ET.fromstring(result[folder + "tool.metadata.xml"])
            node = tree.find("tool/parameters/param[@name='vertical_datum']/dialogReference")
            if node is not None:
                node.text = datum_help
                result[folder + "tool.metadata.xml"] = ET.tostring(tree, encoding="utf-8", xml_declaration=True)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    path = Path(__file__).resolve().parents[2] / "FluvialGeomorph.atbx"
    with zipfile.ZipFile(path) as archive:
        entries = archive.infolist()
        if len({e.filename for e in entries}) != len(entries):
            raise ValueError("Duplicate archive entries")
        before = {e.filename: archive.read(e) for e in entries}
    after = update_payloads(before)
    changed = [n for n in after if after[n] != before.get(n)]
    print("Changed entries:", len(changed))
    for name in changed:
        print(name)
    if args.apply and changed:
        with tempfile.TemporaryDirectory() as directory:
            candidate = Path(directory) / path.name
            with zipfile.ZipFile(candidate, "w", compression=zipfile.ZIP_DEFLATED) as archive:
                for entry in entries:
                    archive.writestr(entry, after.pop(entry.filename))
                for name, data in after.items():
                    archive.writestr(name, data)
            with zipfile.ZipFile(candidate) as archive:
                assert archive.testzip() is None
            path.write_bytes(candidate.read_bytes())


if __name__ == "__main__":
    main()
