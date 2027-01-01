# Copies the built mod to both places the game loads it from, then checks every file. Run it after tools\pack.py and test\run.ps1,
# with the game closed. It uploads nothing.
#   Zomboid\mods\ProjectCapitalism                                 the local copy
#   Zomboid\Workshop\ProjectCapitalism\Contents\mods\...           what the game's uploader sends to Steam. The game prefers this copy
#                                                                  to the other one, so they must always be the same.
# workshop.txt is written once and then left alone: the game keeps the item's number (id=) in it. To take over a changed
# workshop\description.txt, use -text: it replaces the title, description and tags, and keeps the id and the visibility.
param([switch]$text)
$ErrorActionPreference = 'Stop'
if (Get-Process ProjectZomboid* -ErrorAction SilentlyContinue) { throw 'Close the game first.' }
$root = Split-Path $PSScriptRoot; $built = "$root\ProjectCapitalism"; $z = "$env:USERPROFILE\Zomboid"; $item = "$z\Workshop\ProjectCapitalism"
foreach ($to in "$z\mods\ProjectCapitalism", "$item\Contents\mods\ProjectCapitalism") {
    $null = robocopy $built $to /MIR /NJH /NJS /NFL /NDL /NP; if ($LASTEXITCODE -ge 8) { throw "copy to $to failed" }
    $files = @(Get-ChildItem $built -Recurse -File); $bad = @($files | Where-Object { (Get-FileHash $_.FullName).Hash -ne (Get-FileHash ($to + $_.FullName.Substring($built.Length))).Hash })
    "$($files.Count) files, $($bad.Count) differ: $to"
}
Copy-Item "$root\source\poster.png" "$item\preview.png" -Force
$txt = "$item\workshop.txt"; $id = ''; $see = 'unlisted'; $u = New-Object Text.UTF8Encoding $false
if ($text -or -not (Test-Path $txt)) {
    if (Test-Path $txt) { foreach ($l in [IO.File]::ReadAllLines($txt)) { if ($l -match '^id=(.*)$') { $id = $Matches[1] } elseif ($l -match '^visibility=(.*)$') { $see = $Matches[1] } } }
    $title = ([IO.File]::ReadAllLines("$root\source\mod.info") | Where-Object { $_ -like 'name=*' }) -replace '^name=', ''
    $about = [IO.File]::ReadAllText("$root\workshop\description.txt").Trim() -split "`r?`n" | ForEach-Object { "description=$_" }
    [IO.File]::WriteAllLines($txt, [string[]](@('version=1', "id=$id", "title=$title") + $about + @('tags=Build 42;Hardmode;WIP', "visibility=$see")), $u)
    "written: $txt"
}
