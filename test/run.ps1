# Tests the built mod with the game's own classes, in its own data folders. Needs no graphics and touches no save.
# Four parts run at the same time: the rules, everything about the helicopter, the world map drawing, and the land with the map Raven Creek.
param([string[]]$parts = @('rules', 'flight', 'map', 'raven'))
$t = 'C:\llm\local-llm-setup\project-capitalism\test'; $p = 'C:\llm\local-llm-setup\project-capitalism'; $py = 'C:\llm\venv\Scripts\python.exe'
$g = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid'; $u = New-Object Text.UTF8Encoding $false; $jobs = @()
$w = 'C:\Program Files (x86)\Steam\steamapps\workshop\content\108600'; $needed = "$w\3854608005\mods\HangarBell206", "$w\3842986397\mods\XHangarCore"      # the required mod and what it requires
foreach ($part in $parts) {
  $c = "$t\data_$part"
  if (Test-Path $c) { Remove-Item $c -Recurse -Force }
  New-Item -ItemType Directory -Force "$c\mods", "$c\harness" | Out-Null
  Copy-Item "$p\ProjectCapitalism" "$c\mods\ProjectCapitalism" -Recurse
  foreach ($m in $needed) { robocopy $m "$c\mods\$(Split-Path $m -Leaf)" *.info *.lua *.txt *.json /S /NJH /NJS /NFL /NDL /NP | Out-Null }          # copies, without pictures, models and sounds
  if ($part -eq 'raven') { robocopy "$w\3484263516\mods\Raven Creek B42" "$c\mods\Raven Creek B42" *.info /S /NJH /NJS /NFL /NDL /NP | Out-Null; $i = "$c\mods\ProjectCapitalism\42\mod.info"; [IO.File]::WriteAllText($i, ([IO.File]::ReadAllText($i) -replace '(?m)^(require=[^\r\n]*)', '$1,\RavenCreekB42'), $u) }      # enough for the game to list the map; the copy asks for it, so its files are registered
  & $py "$t\points.py" "$c\points.lua"
  $z = "$c\mods\ProjectCapitalism\42\media\lua\server\zz"; New-Item -ItemType Directory -Force $z | Out-Null; Copy-Item "$t\before.lua" "$z\zz_before.lua"   # the game runs Lua only from inside a mod
  [IO.File]::WriteAllText("$z\zz_test.lua", "local PART = '$part'`nlocal ANIM = [==[" + [IO.File]::ReadAllText("$p\ProjectCapitalism\42\media\AnimSets\player\emote\pcaprappel.xml") + "]==]`n" + [IO.File]::ReadAllText("$c\points.lua") + "`n" + [IO.File]::ReadAllText("$t\test.lua"), $u)
  & $py "$t\make_harness.py" 'C:\llm\local-llm-setup\pz-real-calories\test-tools\work\harness_player.py' "$c\harness\harness.py"
  & $py -I "$c\harness\harness.py" "$c\harness\Harness.class" sandbox
  $arg = @('--enable-native-access=ALL-UNNAMED', '--add-exports=java.base/jdk.internal.misc=ALL-UNNAMED', '-Xms64m', '-Xmx1500m', '-XX:+UseSerialGC', '-XX:ActiveProcessorCount=2', '-Djava.library.path=./natives/;./natives/win64/;./',
    '-cp', "`"./;projectzomboid.jar;$c\harness`"", 'Harness', "`"$c`"", "`"$c\items.txt`"", 'ProjectCapitalism', "`"$z\zz_before.lua`"", "`"$z\zz_test.lua`"")
  $j = Start-Process -FilePath "$g\jre64\bin\java.exe" -ArgumentList $arg -WorkingDirectory $g -PassThru -WindowStyle Hidden -RedirectStandardOutput "$c\run.log" -RedirectStandardError "$c\run.err"
  $null = $j.Handle; $j.PriorityClass = 'BelowNormal'; $jobs += [pscustomobject]@{ part = $part; java = $j; folder = $c }
}
$w = [Diagnostics.Stopwatch]::StartNew()
foreach ($x in $jobs) {
  $left = [Math]::Max(1000, 100000 - $w.ElapsedMilliseconds)
  if ($x.java.WaitForExit($left)) { "== $($x.part): exit $($x.java.ExitCode), $([int]$w.Elapsed.TotalSeconds) s" } else { $x.java.Kill(); "== $($x.part): timed out" }
  $r = Get-ChildItem $x.folder -Recurse -Filter pcap_test.txt | Select-Object -First 1
  if ($r) { [IO.File]::ReadAllText($r.FullName) } else { 'no result file' }
}
