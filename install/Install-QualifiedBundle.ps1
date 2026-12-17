#requires -Version 5.1
param([Parameter(Mandatory)][string]$BundleRoot,
      [Parameter(Mandatory)][string]$Destination,
      [Parameter(Mandatory)][string]$RScript,
      [string]$Qualification)
. (Join-Path $PSScriptRoot 'BundleTools.ps1')
$bundle = Read-FGBundle -BundleRoot $BundleRoot -Qualification $Qualification
Invoke-FGRuntimeCheck -RScript $RScript -BundleRoot $bundle.Root
$target = [IO.Path]::GetFullPath($Destination).TrimEnd('\','/')
if ($target -eq $bundle.Root -or $target.StartsWith($bundle.Root + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Choose a deployment directory outside the source bundle.' }
if (Test-Path -LiteralPath $target) {
    $existing = Read-FGBundle -BundleRoot $target -Qualification ($target + '.qualified.json')
    if ($existing.ManifestHash -cne $bundle.ManifestHash) { throw 'Destination belongs to a different release. Use a NEW directory.' }
    Invoke-FGRuntimeCheck -RScript $RScript -BundleRoot $target
    Write-Output 'Identical qualified deployment already exists. Nothing overwritten.'
    exit 0
}
$parent = [IO.Path]::GetDirectoryName($target)
[IO.Directory]::CreateDirectory($parent) | Out-Null
$stage = Join-Path $parent ('.fg-stage-' + [guid]::NewGuid())
# Both resolved paths stay below the explicitly named destination parent.
if (-not ([IO.Path]::GetFullPath($stage)).StartsWith($parent + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid staging path.' }
[IO.Directory]::CreateDirectory($stage) | Out-Null
foreach ($item in Get-ChildItem -LiteralPath $bundle.Root -Force) { Copy-Item -LiteralPath $item.FullName -Destination $stage -Recurse }
$null = Read-FGBundle -BundleRoot $stage -Qualification $bundle.Qualification
Invoke-FGRuntimeCheck -RScript $RScript -BundleRoot $stage
[IO.Directory]::Move($stage,$target)
Copy-Item -LiteralPath $bundle.Qualification -Destination ($target + '.qualified.json')
Write-Output "Deployed a new qualified directory: $target"
Write-Output 'The previous environment remains available. Launch the new bundle explicitly.'
