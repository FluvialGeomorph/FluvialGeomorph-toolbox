#requires -Version 7.2
# Bounded, idempotent archive maintenance; does not require ArcGIS Pro.
param([switch]$Apply)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$path=Join-Path $root 'FluvialGeomorph.atbx'
$scratch=Join-Path ([IO.Path]::GetTempPath()) ('fg-installer-atbx-'+[guid]::NewGuid())
[IO.Directory]::CreateDirectory($scratch)|Out-Null
$candidate=Join-Path $scratch 'candidate.atbx'
[IO.File]::Copy($path,$candidate)
function Read-Text($z,$name){$r=[IO.StreamReader]::new($z.GetEntry($name).Open());try{$r.ReadToEnd()}finally{$r.Dispose()}}
function Write-Text($z,$name,$text){
    if((Read-Text $z $name) -ceq $text){return}
    $z.GetEntry($name).Delete();$w=[IO.StreamWriter]::new($z.CreateEntry($name).Open(),[Text.UTF8Encoding]::new($false))
    try{$w.Write($text)}finally{$w.Dispose()}
}
function Get-Payloads($file){
    $z=[IO.Compression.ZipFile]::OpenRead($file);$result=[ordered]@{}
    try{foreach($e in $z.Entries){
        if($result.Contains($e.FullName)){throw 'Duplicate archive entry.'}
        $s=$e.Open();try{$result[$e.FullName]=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($s))}finally{$s.Dispose()}
        if($e.FullName -match '\.(content|rc)$'){$null=(Read-Text $z $e.FullName)|ConvertFrom-Json}
    }}finally{$z.Dispose()}
    return ,$result
}
$before=Get-Payloads $path
$z=[IO.Compression.ZipFile]::Open($candidate,[IO.Compression.ZipArchiveMode]::Update)
$allowed=[Collections.Generic.HashSet[string]]::new()
try{
    foreach($name in @('InstallFGRpackages','RInstallInfo')){
        $folder="$name.tool"
        $script=if($name -eq 'InstallFGRpackages'){'Install_FG_R.R'}else{'Install_R_info.R'}
        if((Read-Text $z "$folder/tool.script.execute.link").Trim().Replace('\','/') -cne "../../install/$script"){throw 'Unexpected external script link.'}
        $description=if($name -eq 'InstallFGRpackages'){
            'Validates the active team-qualified R bundle. Install or repair into a new directory with Install-QualifiedBundle.ps1, then start Pro with Start-FGArcGISPro.ps1. Does not download or upgrade packages.'
        }else{'Reports allowlisted R and FG package versions. Does not print environment variables or credentials.'}
        $resource="$folder/tool.content.rc";$resources=(Read-Text $z $resource)|ConvertFrom-Json -AsHashtable
        $resources.map.description=$description;$resources.map.summary=$description
        if($name -eq 'InstallFGRpackages'){$resources.map.title='Validate qualified R packages'}
        Write-Text $z $resource ($resources|ConvertTo-Json -Depth 100);$null=$allowed.Add($resource)
        $metadata="$folder/tool.metadata.xml";$xml=[xml]::new();$xml.PreserveWhitespace=$true;$xml.LoadXml((Read-Text $z $metadata))
        $xml.SelectSingleNode('/metadata/tool/summary').InnerText=$description
        if($name -eq 'InstallFGRpackages'){
            $xml.SelectSingleNode('/metadata/tool/parameters/param[@name="reinstall"]/dialogReference').InnerText='Keep false to validate. True stops with instructions to repair safely in a NEW directory; active libraries are never overwritten.'
            $xml.SelectSingleNode('/metadata/dataIdInfo/idCitation/resTitle').InnerText='Validate qualified R packages'
        }
        Write-Text $z $metadata $xml.OuterXml;$null=$allowed.Add($metadata)
        $embedded="$folder/tool.script.execute.R";$entry=$z.GetEntry($embedded)
        if($entry){$entry.Delete()};$null=$allowed.Add($embedded)
    }
}finally{$z.Dispose()}
$after=Get-Payloads $candidate
$changes=@(foreach($name in @($before.Keys)+@($after.Keys)|Select-Object -Unique){
    $old=$before[$name];$new=$after[$name]
    if($old -cne $new){if(-not $allowed.Contains($name)){throw "Unrelated entry changed: $name"};[ordered]@{entry=$name;before=$old;after=$new}}
})
$report=[ordered]@{baseline=(Get-FileHash $path -Algorithm SHA256).Hash;candidate=(Get-FileHash $candidate -Algorithm SHA256).Hash;unchangedEntries=(@($after.Keys).Count-@($changes|Where-Object after).Count);changes=$changes}
if($Apply -and $changes.Count){
    [IO.File]::Copy($candidate,$path,$true)
    $report|ConvertTo-Json -Depth 10|Set-Content -LiteralPath (Join-Path $root 'dev/reviews/installer-atbx-entry-diff.json') -Encoding utf8
}
$report|ConvertTo-Json -Depth 10
