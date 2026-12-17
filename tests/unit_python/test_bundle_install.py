"""Exercise real PowerShell copy/verification on tiny, deliberately fake bundles."""
import hashlib
import json
import os
from pathlib import Path
import subprocess

ROOT=Path(__file__).parents[2]

def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def bundle_fixture(root):
    bundle=root/"unit source bundle";bundle.mkdir()
    script=bundle/"toolbox/install/check-qualified-runtime.R";script.parent.mkdir(parents=True)
    script.write_text("cat('unit runtime stub only\\n')\n",encoding="utf-8")
    (bundle/"renv.lock").write_text("{}")
    payloads=[dict(path=str(p.relative_to(bundle)).replace("\\","/"),sha256=digest(p))
              for p in sorted(bundle.rglob("*")) if p.is_file()]
    assert os.environ.get("FG_TEST_RSCRIPT"), "Select R through the offline profile"
    runtime=subprocess.run([os.environ["FG_TEST_RSCRIPT"],"--vanilla","-e",
        "cat(as.character(getRversion()),R.version$platform,sep='|')"],capture_output=True,text=True,check=True)
    version,platform=runtime.stdout.strip().split("|")
    manifest=dict(schema_version=1,bundle_id="unit-test-only",payloads=payloads,r_version=version,platform=platform)
    (bundle/"bundle.json").write_text(json.dumps(manifest),encoding="utf-8")
    qualification=root/"unit.qualified.json"
    qualification.write_text(json.dumps(dict(status="PASS",distribution=True,bundle_id=manifest["bundle_id"],
                                             manifest_sha256=digest(bundle/"bundle.json"))),encoding="utf-8")
    return bundle,qualification

def install(bundle,qualification,target):
    assert os.environ.get("FG_TEST_PWSH") and os.environ.get("FG_TEST_RSCRIPT"), "Run offline profile with explicit PowerShell/R selection"
    return subprocess.run([os.environ["FG_TEST_PWSH"],"-NoProfile","-File",str(ROOT/"install/Install-QualifiedBundle.ps1"),
          "-BundleRoot",str(bundle),"-Qualification",str(qualification),"-Destination",str(target),
          "-RScript",os.environ["FG_TEST_RSCRIPT"]],capture_output=True,text=True,timeout=120)

def test_deployment_is_new_directory_and_idempotent(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"deployed version"
    first=install(bundle,q,target)
    assert first.returncode==0,first.stdout+first.stderr
    before=digest(target/"bundle.json")
    second=install(bundle,q,target)
    assert second.returncode==0,second.stdout+second.stderr
    assert digest(target/"bundle.json")==before
    assert "Nothing overwritten" in second.stdout

def test_changed_source_and_unqualified_bundles_cannot_deploy(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"must not exist"
    q.write_text(json.dumps(dict(status="FAIL",distribution=True,bundle_id="unit-test-only",manifest_sha256=digest(bundle/"bundle.json"))))
    assert install(bundle,q,target).returncode!=0 and not target.exists()
    bundle.joinpath("renv.lock").write_text("tampered")
    assert install(bundle,q,target).returncode!=0 and not target.exists()

def test_different_existing_environment_is_preserved(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"existing environment";target.mkdir()
    sentinel=target/"analyst-work.txt";sentinel.write_text("keep this unchanged")
    assert install(bundle,q,target).returncode!=0
    assert sentinel.read_text()=="keep this unchanged"


def test_unsafe_payload_path_is_refused_before_copy(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"must not exist"
    outside=tmp_path/"outside.txt";outside.write_text("not a bundle payload")
    manifest=json.loads((bundle/"bundle.json").read_text())
    manifest["payloads"].append(dict(path="../outside.txt",sha256=digest(outside)))
    (bundle/"bundle.json").write_text(json.dumps(manifest))
    assert install(bundle,q,target).returncode!=0 and not target.exists()
    assert outside.read_text()=="not a bundle payload"


def test_runtime_failure_does_not_activate_destination(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"must not activate"
    script=bundle/"toolbox/install/check-qualified-runtime.R"
    script.write_text("stop('deliberate unit runtime failure')\n")
    manifest=json.loads((bundle/"bundle.json").read_text())
    for entry in manifest["payloads"]:
        if entry["path"].endswith("check-qualified-runtime.R"):entry["sha256"]=digest(script)
    (bundle/"bundle.json").write_text(json.dumps(manifest))
    qualification=json.loads(q.read_text());qualification["manifest_sha256"]=digest(bundle/"bundle.json")
    q.write_text(json.dumps(qualification))
    assert install(bundle,q,target).returncode!=0 and not target.exists()


def test_unapproved_runtime_mismatch_is_actionable_and_does_not_copy(tmp_path):
    bundle,q=bundle_fixture(tmp_path);target=tmp_path/"must not copy"
    manifest=json.loads((bundle/"bundle.json").read_text());manifest["r_version"]="0.0.0"
    (bundle/"bundle.json").write_text(json.dumps(manifest))
    qualification=json.loads(q.read_text());qualification["manifest_sha256"]=digest(bundle/"bundle.json")
    q.write_text(json.dumps(qualification))
    result=install(bundle,q,target)
    assert result.returncode!=0 and not target.exists()
    assert "requires R 0.0.0" in result.stderr and "organization-approved" in result.stderr
    assert not list(tmp_path.glob(".fg-stage-*"))
