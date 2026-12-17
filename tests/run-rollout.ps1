#requires -Version 7.2
param([ValidateSet('offline','candidate-install','arcgis-pro','release','live-install')][string]$Profile='offline',
      [string]$RScript, [string]$Python, [string]$AnalystPowerShell, [string]$Config, [string]$DependencyLock,
      [string]$BackendSource, [string]$Bundle, [string]$Output,
      [string[]]$Evidence, [string]$Review, [string]$BackendCheck,
      [switch]$Distribution, [string]$LiveEvidence, [switch]$SeedInstalled,
      [string]$ReleaseTag,
      [ValidateRange(1,86400)][int]$TimeoutSeconds=1800)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if(-not $RScript){$rHome=(Get-ItemProperty 'HKCU:\SOFTWARE\R-core\R').InstallPath;$RScript=Join-Path $rHome 'bin/Rscript.exe'}
if(-not $Output){$Output=Join-Path ([IO.Path]::GetTempPath()) ('FG rollout '+[guid]::NewGuid())}
$argsList=[Collections.Generic.List[string]]::new()
foreach($arg in @('--vanilla',(Join-Path $PSScriptRoot 'harness/run.R'),'--root',$root,'--profile',$Profile,'--output',([IO.Path]::GetFullPath($Output)),'--timeout',"$TimeoutSeconds")){$argsList.Add($arg)}
foreach($entry in @{'python'=$Python;'config'=$Config;'lock'=$DependencyLock;'backend-source'=$BackendSource;'bundle'=$Bundle;'review'=$Review;'backend-check'=$BackendCheck;'live'=$LiveEvidence}.GetEnumerator()){
 if($entry.Value){$argsList.Add('--'+$entry.Key);$argsList.Add([IO.Path]::GetFullPath($entry.Value))}
}
foreach($file in $Evidence){$argsList.Add('--evidence');$argsList.Add([IO.Path]::GetFullPath($file))}
if($ReleaseTag){$argsList.Add('--release-tag');$argsList.Add($ReleaseTag)}
if($Distribution){$argsList.Add('--distribution');$argsList.Add('true')}
if($SeedInstalled){$argsList.Add('--seed-installed');$argsList.Add('true')}
# ProcessStartInfo.ArgumentList avoids shell quoting and command interpolation.
$start=[Diagnostics.ProcessStartInfo]::new([IO.Path]::GetFullPath($RScript))
$start.UseShellExecute=$false;$start.CreateNoWindow=$true;$start.WorkingDirectory=$root
$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
if(-not $AnalystPowerShell){
 $AnalystPowerShell=Join-Path $env:SystemRoot 'System32/WindowsPowerShell/v1.0/powershell.exe'
 if(-not (Test-Path -LiteralPath $AnalystPowerShell)){$AnalystPowerShell=Join-Path $PSHOME 'pwsh.exe'}
}
$start.Environment['FG_TEST_PWSH']=[IO.Path]::GetFullPath($AnalystPowerShell)
$start.Environment['FG_TEST_RSCRIPT']=[IO.Path]::GetFullPath($RScript)
foreach($arg in $argsList){$start.ArgumentList.Add($arg)}
$process=[Diagnostics.Process]::Start($start)
$line=$process.StandardOutput.ReadLineAsync();$stderr=$process.StandardError.ReadToEndAsync()
# Individual workers also have timeouts; this is the coordinator's outer bound.
$deadline=[DateTime]::UtcNow.AddSeconds($TimeoutSeconds * 12 + 120)
while(-not $process.WaitForExit(100)){
 if($line.IsCompleted){
  if($null -ne $line.Result){Write-Output $line.Result;$line=$process.StandardOutput.ReadLineAsync()}
 }
 if([DateTime]::UtcNow -gt $deadline){$process.Kill($true);throw 'Rollout coordinator exceeded its time limit.'}
}
while($null -ne $line.Result){Write-Output $line.Result;$line=$process.StandardOutput.ReadLineAsync()}
if($stderr.Result){[Console]::Error.WriteLine($stderr.Result.TrimEnd())}
Write-Output "Rollout artifacts: $Output"
exit $process.ExitCode
