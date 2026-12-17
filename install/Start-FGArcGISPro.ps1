#requires -Version 5.1
param([Parameter(Mandatory)][string]$BundleRoot,
      [Parameter(Mandatory)][string]$RScript,
      [Parameter(Mandatory)][string]$ArcGISProExe,
      [string]$PandocDirectory,
      [string]$Project,
      [switch]$AllowCandidate)
. (Join-Path $PSScriptRoot 'BundleTools.ps1')
$bundle = Read-FGBundle -BundleRoot $BundleRoot -AllowCandidate:$AllowCandidate
Invoke-FGRuntimeCheck -RScript $RScript -BundleRoot $bundle.Root -PandocDirectory $PandocDirectory
if (-not (Test-Path -LiteralPath $ArcGISProExe -PathType Leaf)) { throw 'ArcGIS Pro executable is missing.' }
$start = [Diagnostics.ProcessStartInfo]::new([IO.Path]::GetFullPath($ArcGISProExe))
$start.UseShellExecute = $false
$start.WorkingDirectory = Join-Path $bundle.Root 'toolbox'
$start.EnvironmentVariables['R_LIBS_USER'] = Join-Path $bundle.Root 'library'
$start.EnvironmentVariables['R_LIBS'] = Join-Path $bundle.Root 'library'
$start.EnvironmentVariables['FG_ROLLOUT_BUNDLE'] = $bundle.Root
$start.EnvironmentVariables['FG_ROLLOUT_RECEIPT'] = ''
if($PandocDirectory){$start.EnvironmentVariables['RSTUDIO_PANDOC']=[IO.Path]::GetFullPath($PandocDirectory)}
if ($Project) { Set-FGNativeArguments $start @([IO.Path]::GetFullPath($Project)) }
# ArcGIS Pro is the interactive application explicitly requested by the operator.
$null = [Diagnostics.Process]::Start($start)
Write-Output 'Started ArcGIS Pro with process-local qualified library selection.'
if ($AllowCandidate) { Write-Output 'Candidate mode: development testing only, not distribution qualification.' }
