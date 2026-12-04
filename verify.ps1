param([Parameter(Mandatory)][string]$Addon)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Addon).Path)

function Read-Manifest($archive, $path) {
    $entry = $archive.GetEntry($path)
    if (-not $entry) { throw "Missing $path" }

    $reader = [System.IO.StreamReader]::new($entry.Open())
    try { $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
}

try {
    $behavior = Read-Manifest $archive 'BP/manifest.json'
    $resources = Read-Manifest $archive 'RP/manifest.json'
    $script = $behavior.modules | Where-Object type -eq 'script'
    $resourceLink = $behavior.dependencies | Where-Object uuid -eq $resources.header.uuid

    if (-not $script -or -not $archive.GetEntry("BP/$($script.entry)")) { throw 'Missing behavior script' }
    if (-not ($resources.modules | Where-Object type -eq 'resources')) { throw 'Missing resource module' }
    if (-not $resourceLink -or ($resourceLink.version -join '.') -ne ($resources.header.version -join '.')) {
        throw 'The behavior pack must link to the packaged resource pack version'
    }

    foreach ($name in @('bulwark', 'breakwater')) {
        $entry = $archive.GetEntry("BP/entities/$name.json")
        if (-not $entry) { throw "Missing gameplay entity for $name" }
        if (-not $archive.GetEntry("RP/entity/$name.entity.json")) { throw "Missing client entity for $name" }
    }
    Write-Output "Verified Colossal Mechs $($behavior.header.version -join '.')"
} finally {
    $archive.Dispose()
}
