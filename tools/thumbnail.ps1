# Makes the Challenge menu picture (512x256) and the mod's poster (512x512) from one screen capture, with dollar bills and
# silver and gold coins over it, and the mod's name on the poster (the Challenge menu writes the name itself). Run tools\pack.py afterwards.
#   -capture  the picture (png or jpg); -wide -square  for each picture: what goes in the middle (x, y: 0..1 of its width and
#             height) and how much of its height to show; -light  above 1 brightens the dark parts
#   -ingots   how many loose gold bars lie among the coins (0 to 10)
#   -out      another folder for a trial: nothing in the mod is changed then
param([Parameter(Mandatory)][string]$capture, [double[]]$wide = @(0.5, 0.478, 0.594), [double[]]$square = @(0.5, 0.554, 0.764), [double]$light = 1.7, [string]$out, [int]$ingots = 10)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
function New-Color([int]$a, [int]$r, [int]$g, [int]$b) { [Drawing.Color]::FromArgb($a, $r, $g, $b) }
function New-Fill($c) { New-Object Drawing.SolidBrush $c }
function New-Line($c, [single]$w) { New-Object Drawing.Pen $c, $w }
# the two piles, made from the game's own vault pallets, bills and coins by render_pile.py (kept in art\money; delete them there to draw them again)
$moneyDir = Join-Path (Split-Path $PSScriptRoot) 'art\money'; $python = 'C:\llm\venv\Scripts\python.exe'; $pics = @{}
foreach ($n in 'gold', 'bills') {
    $file = if ($n -eq 'gold') { "$moneyDir\pile_gold_$ingots.png" } else { "$moneyDir\pile_$n.png" }
    if (-not (Test-Path $file)) { & $python "$PSScriptRoot\render_pile.py" $n $file 600 $ingots | Out-Null; if ($LASTEXITCODE) { throw "render_pile.py failed for $n" } }
    $pics[$n] = [Drawing.Image]::FromFile($file)
}
# puts a pile on the ground of the capture: cx, cy is the middle of its pallets and wide its width, all in pixels of the capture
function Add-Pile($g, [string]$kind, [double]$cx, [double]$cy, [double]$wide) {
    $i = $pics[$kind]; $w = $wide * $map.scale; $h = $w * $i.Height / $i.Width; $mx, $my = if ($kind -eq 'gold') { 0.41, 0.6 } else { 0.43, 0.62 }
    $g.DrawImage($i, [single](($cx - $map.x) * $map.scale - $mx * $w), [single](($cy - $map.y) * $map.scale - $my * $h), [single]$w, [single]$h)
}
# the mod's name across the bottom, over a dark fade: gold letters with a black edge, the rest of the name in white below
function Add-Words($g, [string]$text, [string]$font, [int]$style, [double]$cx, [double]$top, [double]$wide, $brush, [single]$edge) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath; $family = New-Object Drawing.FontFamily $font
    $p.AddString($text, $family, $style, 100, (New-Object Drawing.PointF 0, 0), [Drawing.StringFormat]::GenericTypographic)
    $b = $p.GetBounds(); $k = $wide / $b.Width; $m = New-Object Drawing.Drawing2D.Matrix
    $m.Translate([single]($cx - $wide / 2), [single]$top); $m.Scale([single]$k, [single]$k); $m.Translate(-$b.X, -$b.Y); $p.Transform($m)
    $pen = New-Line (New-Color 255 0 0 0) $edge; $pen.LineJoin = 'Round'; $g.DrawPath($pen, $p); $g.FillPath($brush, $p)
}
function Add-Title($g) {
    $fade = New-Object Drawing.Rectangle 0, 402, 512, 40
    $g.FillRectangle((New-Object Drawing.Drawing2D.LinearGradientBrush $fade, (New-Color 0 0 0 0), (New-Color 215 0 0 0), 90), 0, 403, 512, 39)
    $g.FillRectangle((New-Fill (New-Color 215 0 0 0)), 0, 442, 512, 70)
    $gold = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.Rectangle 0, 420, 512, 62), (New-Color 255 255 236 150), (New-Color 255 214 146 22), 90
    Add-Words $g 'PROJECT CAPITALISM' 'Impact' 0 256 425 470 $gold 7
    Add-Words $g "Can't let the commie zomboids stop profiteering" 'Arial' 1 256 487 450 (New-Fill (New-Color 255 255 255 255)) 3
}
$src = [Drawing.Image]::FromFile((Resolve-Path $capture))
function New-Thumb([int]$w, [int]$h, [double[]]$crop, [scriptblock]$money, [string]$file) {
    $x, $y, $part = $crop
    $big = New-Object Drawing.Bitmap ($w * 2), ($h * 2)                                     # drawn at twice the size, then reduced
    $g = [Drawing.Graphics]::FromImage($big); $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.PixelOffsetMode = 'HighQuality'
    $ch = $src.Height * $part; $cw = $ch * $w / $h
    if ($cw -gt $src.Width) { $cw = $src.Width; $ch = $cw * $h / $w }
    $sx = [Math]::Max(0, [Math]::Min($src.Width - $cw, $src.Width * $x - $cw / 2)); $sy = [Math]::Max(0, [Math]::Min($src.Height - $ch, $src.Height * $y - $ch / 2))
    $look = New-Object Drawing.Imaging.ImageAttributes; $look.SetGamma([single](1 / $light))
    $g.DrawImage($src, (New-Object Drawing.Rectangle 0, 0, ($w * 2), ($h * 2)), [single]$sx, [single]$sy, [single]$cw, [single]$ch, [Drawing.GraphicsUnit]::Pixel, $look)
    $g.ScaleTransform(2, 2); $script:map = @{ x = $sx; y = $sy; scale = $w / $cw }
    $shade = New-Object Drawing.Rectangle 0, ([int]($h * 0.6)), $w, ([int]($h * 0.4) + 1)
    $g.FillRectangle((New-Object Drawing.Drawing2D.LinearGradientBrush $shade, (New-Color 0 0 0 0), (New-Color 60 0 0 0), 90), 0, ($shade.Y + 1), $w, $shade.Height)
    & $money $g; $g.Dispose()
    $small = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($small); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($big, 0, 0, $w, $h); $g.Dispose(); $null = New-Item -ItemType Directory -Force (Split-Path $file); $small.Save($file, [Drawing.Imaging.ImageFormat]::Png); $small.Dispose(); $big.Dispose()
    "$file ${w}x$h"
}
$root = Join-Path (Split-Path $PSScriptRoot) 'source'
$wideFile = if ($out) { Join-Path $out 'challenge.png' } else { "$root\media\textures\ProjectCapitalism\challenge.png" }
$squareFile = if ($out) { Join-Path $out 'poster.png' } else { "$root\poster.png" }
# gold on the left corner of the helipad, bills on the right one: the helicopter and the rope are in the middle
New-Thumb 512 256 $wide { param($g) Add-Pile $g gold 808 866 410; Add-Pile $g bills 1190 866 400 } $wideFile
New-Thumb 512 512 $square { param($g) Add-Pile $g gold 812 872 375; Add-Pile $g bills 1194 872 365; Add-Title $g } $squareFile
$pics.Values | ForEach-Object { $_.Dispose() }
$src.Dispose()
