#requires -Version 7.2
# Build and validate a candidate first. -Apply replaces the toolbox only after
# unrelated entry payloads and existing parameters have been proven unchanged.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$path = Join-Path $root 'FluvialGeomorph.atbx'
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('level1-atbx-' + [guid]::NewGuid())
[IO.Directory]::CreateDirectory($scratch) | Out-Null
$before = Join-Path $scratch 'before.atbx'
$candidate = Join-Path $scratch 'candidate.atbx'
[IO.File]::Copy($path, $before)
[IO.File]::Copy($path, $candidate)
$utf8 = [Text.UTF8Encoding]::new($false)
$tools = [ordered]@{
    LevelOneReportb = '_Level_1_Report_b.R'
    LongitudinalProfileCompare = '_Longitudinal_Profile_Compare.R'
    XSComparePlotL1 = '_XS_Compare_Plot_L1.R'
    XSMetricsPlotL1 = '_XS_Metrics_Plot_L1.R'
}
$help = [ordered]@{
    vert_units = 'Native elevation units shared by all project surveys: ft or m. Match the source units used to calculate Level 1 dimensions. Does not convert stored elevations or horizontal units.'
    vertical_datum = 'Project elevation reference label only. Defaults to NAVD88 for compatibility. Clear to omit an unknown datum. Does not transform elevations or establish a datum from units.'
}
function Read-Entry($archive, $name) {
    $reader = [IO.StreamReader]::new($archive.GetEntry($name).Open())
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}
function Write-Entry($archive, $name, $text) {
    $entry = $archive.GetEntry($name)
    if ($null -ne $entry) {
        if ((Read-Entry $archive $name) -ceq $text) { return }
        $entry.Delete()
    }
    $entry = $archive.CreateEntry($name)
    $writer = [IO.StreamWriter]::new($entry.Open(), $utf8)
    try { $writer.Write($text) } finally { $writer.Dispose() }
}
function Payloads($file) {
    $archive = [IO.Compression.ZipFile]::OpenRead($file)
    $hashes = [ordered]@{}
    try {
        foreach ($entry in $archive.Entries) {
            if ($hashes.Contains($entry.FullName)) { throw 'Duplicate archive entry.' }
            $stream = $entry.Open()
            try { $hashes[$entry.FullName] = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
            finally { $stream.Dispose() }
            if ($entry.FullName -match '\.(content|rc)$') {
                $null = (Read-Entry $archive $entry.FullName) | ConvertFrom-Json
            }
        }
    } finally { $archive.Dispose() }
    return ,$hashes
}
$original = Payloads $before
$archive = [IO.Compression.ZipFile]::Open($candidate, [IO.Compression.ZipArchiveMode]::Update)
$allowed = [Collections.Generic.HashSet[string]]::new()
try {
    foreach ($tool in $tools.Keys) {
        $folder = "$tool.tool"
        $contentPath = "$folder/tool.content"
        $resourcePath = "$folder/tool.content.rc"
        $content = (Read-Entry $archive $contentPath) | ConvertFrom-Json -AsHashtable
        $resources = (Read-Entry $archive $resourcePath) | ConvertFrom-Json -AsHashtable
        foreach ($name in $help.Keys) {
            $resources.map["$name.title"] = if ($name -eq 'vert_units') { 'Native elevation units' } else { 'Vertical datum / reference' }
            $resources.map["$name.descr"] = $help[$name]
            $parameter = [ordered]@{ type = 'optional'; displayname = "`$rc:$name.title";
                datatype = [ordered]@{ type = 'GPString' }; description = "`$rc:$name.descr" }
            if ($name -eq 'vert_units') {
                $parameter.domain = [ordered]@{ type = 'GPCodedValueDomain'; items = @(
                    [ordered]@{ value = 'ft'; code = '$rc:vert_units.domain.ft' },
                    [ordered]@{ value = 'm'; code = '$rc:vert_units.domain.m' }) }
                $parameter.value = 'ft'
                $resources.map['vert_units.domain.ft'] = 'ft'
                $resources.map['vert_units.domain.m'] = 'm'
            } else { $parameter.value = 'NAVD88' }
            $content.params[$name] = $parameter
        }
        # Confirm every old parameter is unchanged, including order and defaults.
        $old = (Read-Entry $archive $contentPath) | ConvertFrom-Json -AsHashtable
        $oldNames = @($old.params.Keys | Where-Object { $_ -notin $help.Keys })
        $newPrefix = @($content.params.Keys | Select-Object -First $oldNames.Count)
        if (($oldNames -join '|') -cne ($newPrefix -join '|')) { throw "$tool parameter order changed." }
        foreach ($name in $oldNames) {
            if (($old.params[$name] | ConvertTo-Json -Depth 100 -Compress) -cne
                ($content.params[$name] | ConvertTo-Json -Depth 100 -Compress)) { throw "$tool changed $name." }
        }
        Write-Entry $archive $contentPath ($content | ConvertTo-Json -Depth 100)
        Write-Entry $archive $resourcePath ($resources | ConvertTo-Json -Depth 100)
        $null = $allowed.Add($contentPath); $null = $allowed.Add($resourcePath)
        $metadataPath = "$folder/tool.metadata.xml"
        if ($null -ne $archive.GetEntry($metadataPath)) {
            $xml = [xml]::new(); $xml.PreserveWhitespace = $true
            $xml.LoadXml((Read-Entry $archive $metadataPath))
            foreach ($name in $help.Keys) {
                $parameters = $xml.SelectSingleNode('//tool/parameters')
                if ($null -ne $parameters.SelectSingleNode("param[@name='$name']")) { continue }
                $param = $xml.CreateElement('param')
                foreach ($pair in @{ name = $name; direction = 'Input'; type = 'Optional';
                    displayname = $resources.map["$name.title"]; datatype = 'GPString' }.GetEnumerator()) {
                    $param.SetAttribute($pair.Key, $pair.Value)
                }
                $description = $xml.CreateElement('dialogReference'); $description.InnerText = $help[$name]
                $null = $param.AppendChild($description); $null = $parameters.AppendChild($param)
            }
            Write-Entry $archive $metadataPath $xml.OuterXml
            $null = $allowed.Add($metadataPath)
        }
        $linkPath = "$folder/tool.script.execute.link"
        if ($null -eq $archive.GetEntry($linkPath)) {
            Write-Entry $archive $linkPath ("..\..\report\" + $tools[$tool])
        } elseif (((Read-Entry $archive $linkPath).Trim() -replace '\\','/') -cne ("../../report/" + $tools[$tool])) {
            throw "$tool has an unexpected script link."
        }
        $null = $allowed.Add($linkPath)
        $scriptPath = "$folder/tool.script.execute.R"
        $entry = $archive.GetEntry($scriptPath)
        if ($null -ne $entry) { $entry.Delete() }
        $null = $allowed.Add($scriptPath)
    }
} finally { $archive.Dispose() }
$updated = Payloads $candidate
$changes = foreach ($name in @(@($original.Keys) + @($updated.Keys) | Sort-Object -Unique)) {
    if ($original[$name] -cne $updated[$name]) {
        if (!$allowed.Contains($name)) { throw "Unexpected archive change: $name" }
        [ordered]@{ entry = $name; before = $original[$name]; after = $updated[$name] }
    }
}
$manifest = [ordered]@{ baseline = (Get-FileHash $before).Hash; candidate = (Get-FileHash $candidate).Hash;
    unchangedEntries = $original.Count - @($changes | Where-Object before).Count; changes = @($changes) }
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $scratch 'manifest.json') -Encoding utf8NoBOM
if ($Apply) {
    if ((Get-FileHash $path).Hash -cne (Get-FileHash $before).Hash) { throw 'Toolbox changed during preparation.' }
    [IO.File]::Copy($candidate, $path, $true)
}
Write-Output ("Validated {0} changed entries; {1} unrelated entry payloads unchanged." -f @($changes).Count, $manifest.unchangedEntries)
Write-Output "Candidate, original backup and manifest: $scratch"
Write-Output "Applied: $Apply"
