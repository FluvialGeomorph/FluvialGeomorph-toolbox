#requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
function Get-FGFileHash {
    param([string]$Path)
    $stream=[IO.File]::OpenRead($Path);$algorithm=[Security.Cryptography.SHA256]::Create()
    try{[BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','').ToLowerInvariant()}
    finally{$stream.Dispose();$algorithm.Dispose()}
}
function Set-FGNativeArguments {
    param($Start, [string[]]$Values)
    if($Start.PSObject.Properties.Name -contains 'ArgumentList') {
        foreach($value in $Values){$Start.ArgumentList.Add($value)}
    } else {
        # Windows native argv quoting; no command shell evaluates this string.
        $quoted=foreach($value in $Values){
            $escaped=[regex]::Replace($value,'(\\*)"','$1$1\"')
            '"'+[regex]::Replace($escaped,'(\\+)$','$1$1')+'"'
        }
        $Start.Arguments=$quoted -join ' '
    }
}
function Stop-FGChildProcess {
    param([Diagnostics.Process]$Process)
    if(-not $Process.HasExited){
        & (Join-Path $env:SystemRoot 'System32/taskkill.exe') /PID $Process.Id /T /F *> $null
    }
}
function Read-FGBundle {
    param([string]$BundleRoot, [string]$Qualification, [switch]$AllowCandidate)
    $root = [IO.Path]::GetFullPath($BundleRoot).TrimEnd('\','/')
    $manifestFile = Join-Path $root 'bundle.json'
    $manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath $manifestFile | ConvertFrom-Json
    if ($manifest.schema_version -ne 1) { throw 'Unsupported bundle version.' }
    $files = @(Get-ChildItem -LiteralPath $root -Recurse -Force)
    if (@($files | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) {
        throw 'Portable bundles must contain real files, not junctions or symbolic links.'
    }
    $listed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $manifest.payloads) {
        $target = [IO.Path]::GetFullPath((Join-Path $root $entry.path))
        if (-not $target.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe bundle payload path.' }
        if (-not $listed.Add(($entry.path -replace '\\','/'))) { throw 'Duplicate bundle payload.' }
        if ($entry.sha256 -notmatch '^[a-f0-9]{64}$' -or
            (Get-FGFileHash $target) -cne $entry.sha256) { throw "Bundle payload changed: $($entry.path)" }
    }
    $actual = @($files | Where-Object { -not $_.PSIsContainer -and $_.FullName -ne $manifestFile })
    if ($actual.Count -ne $listed.Count) { throw 'Bundle contains unexpected or missing files.' }
    foreach ($file in $actual) {
        if (-not $listed.Contains(($file.FullName.Substring($root.Length+1) -replace '\\','/'))) { throw 'Unexpected bundle file.' }
    }
    $manifestHash = Get-FGFileHash $manifestFile
    if (-not $AllowCandidate) {
        if (-not $Qualification) { $Qualification = $root + '.qualified.json' }
        $q = Get-Content -Raw -Encoding UTF8 -LiteralPath $Qualification | ConvertFrom-Json
        if ($q.status -ne 'PASS' -or -not $q.distribution -or $q.bundle_id -cne $manifest.bundle_id -or $q.manifest_sha256 -cne $manifestHash) {
            throw 'This bundle lacks passing distribution qualification.'
        }
    }
    [pscustomobject]@{Root=$root; Manifest=$manifest; ManifestHash=$manifestHash; Qualification=$Qualification}
}
function Invoke-FGRuntimeCheck {
    param([string]$RScript, [string]$BundleRoot, [string]$PandocDirectory)
    # Probe base R before loading any compiled package from another R version.
    $manifest=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $BundleRoot 'bundle.json')|ConvertFrom-Json
    $probe=[Diagnostics.ProcessStartInfo]::new($RScript)
    $probe.UseShellExecute=$false;$probe.CreateNoWindow=$true
    $probe.EnvironmentVariables['R_DEFAULT_PACKAGES']='NULL'
    $probe.RedirectStandardOutput=$true;$probe.RedirectStandardError=$true
    Set-FGNativeArguments $probe @('--vanilla','-e',"cat(as.character(getRversion()),R.version`$platform,sep='|')")
    $runtime=[Diagnostics.Process]::Start($probe)
    $stdout=$runtime.StandardOutput.ReadToEndAsync();$stderr=$runtime.StandardError.ReadToEndAsync()
    if(-not $runtime.WaitForExit(30000)){Stop-FGChildProcess $runtime;throw 'The selected R did not respond to the compatibility check.'}
    if($runtime.ExitCode -ne 0){throw 'Cannot query the selected R. Select the installed organization-approved Rscript executable.'}
    $detected=$stdout.Result.Trim().Split('|')
    $actualRuntime=if($detected.Count -eq 2){"R $($detected[0]) ($($detected[1]))"}else{'an unrecognized runtime'}
    if($detected.Count -ne 2 -or $detected[0] -cne $manifest.r_version -or $detected[1] -cne $manifest.platform){
        throw "Incompatible R runtime. This bundle requires R $($manifest.r_version) ($($manifest.platform)); detected $actualRuntime. Use a bundle qualified for your organization-approved R/Pro/Bridge combination, or ask the FG maintainer to provide one. Do not install unapproved R to bypass this check. No release was activated."
    }
    $script = Join-Path $BundleRoot 'toolbox/install/check-qualified-runtime.R'
    $start = [Diagnostics.ProcessStartInfo]::new($RScript)
    $start.UseShellExecute = $false; $start.CreateNoWindow = $true
    Set-FGNativeArguments $start @('--vanilla',$script,$BundleRoot)
    $start.EnvironmentVariables['FG_ROLLOUT_BUNDLE'] = $BundleRoot
    if($PandocDirectory){$start.EnvironmentVariables['RSTUDIO_PANDOC']=[IO.Path]::GetFullPath($PandocDirectory)}
    $p = [Diagnostics.Process]::Start($start)
    if (-not $p.WaitForExit(120000)) { Stop-FGChildProcess $p; throw 'Runtime validation timed out.' }
    if ($p.ExitCode -ne 0) { throw 'The selected R cannot load this qualified runtime.' }
}
