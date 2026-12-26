# Maakt textures/shapes.png, icons.png en triangle.png (witte vormen en pictogrammen voor het scherm) en icon.png opnieuw.
# Draaien vanuit elke map: powershell -File tools\maak-afbeeldingen.ps1
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot

function New-Canvas($width, $height) {
    $bmp = New-Object System.Drawing.Bitmap $width, $height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
    return $bmp, $g
}

function New-Rounded($x, $y, $w, $h, $d) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

# shapes.png: vakjes van 64 x 64 met de vorm 4 pixels binnen het vakje: schijf, driehoek (punt omlaag), afgerond vierkant,
# bak (van opzij, snijkant rechtsonder).
# Doorzichtig wit als achtergrond, zodat de randen geen donkere zoom krijgen. Het scherm kleurt de vormen zelf in.
$bmp, $g = New-Canvas 256 64
$g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
$white = [System.Drawing.Brushes]::White
$g.FillEllipse($white, 4, 4, 56, 56)
$g.FillPolygon($white, [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF 68, 4), (New-Object System.Drawing.PointF 124, 4), (New-Object System.Drawing.PointF 96, 60)))
$g.FillPath($white, (New-Rounded 132 4 56 56 22))
$bucket = New-Object System.Drawing.Drawing2D.GraphicsPath
$bucket.AddLine(214, 14, 236, 14)                 # bovenkant
$bucket.AddLine(236, 14, 238, 50)                 # rechte voorkant
$bucket.AddLine(238, 50, 248, 60)                 # de snijkant steekt uit
$bucket.AddLine(248, 60, 234, 58)
$bucket.AddBezier(234, 58, 200, 58, 192, 28, 214, 14) # ronde achterkant
$bucket.CloseFigure()
$g.FillPath($white, $bucket)
$g.FillEllipse($white, 212, 7, 10, 10)              # de twee pennen
$g.FillEllipse($white, 229, 7, 10, 10)
$g.Dispose()
# Elke pixel wit, alleen de dekking blijft: het tekenen laat doorzichtig zwart achter, en dat geeft een donkere zoom
for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
        $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($bmp.GetPixel($x, $y).A, 255, 255, 255))
    }
}
$bmp.Save((Join-Path $root "textures\shapes.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# icons.png: de pictogrammen van de nieuwe stijl (EarthworksModern.lua, dezelfde volgorde als ICONS daar), wit in vakjes van
# 64 x 64 (8 per rij). Elk pictogram is getekend op een vlak van 100 x 100, 4 pixels binnen zijn vakje. Zelf getekend.
$bmp, $g = New-Canvas 512 256
$g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
$script:cell = 0
$clear = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
$brush = [System.Drawing.Brushes]::White
function Points($c) { for ($i = 0; $i -lt $c.Count; $i += 2) { New-Object System.Drawing.PointF ([single]$c[$i]), ([single]$c[$i + 1]) } }
function Icon {
    $g.ResetTransform()
    $g.TranslateTransform(($script:cell % 8) * 64 + 4, [Math]::Floor($script:cell / 8) * 64 + 4)
    $g.ScaleTransform(0.56, 0.56)
    $script:cell++
}
function Fill { $g.FillPolygon($brush, [System.Drawing.PointF[]](Points $args)) }
function Box($x, $y, $w, $h) { $g.FillRectangle($brush, $x, $y, $w, $h) }
function Round($x, $y, $w, $h) { $g.FillEllipse($brush, $x, $y, $w, $h) }
function Stroke($t, $c) {
    $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::White), $t
    $pen.LineJoin = 'Round'
    $g.DrawLines($pen, [System.Drawing.PointF[]](Points $c))
}
function Arc($t, $x, $y, $w, $h, $from, $sweep) { $g.DrawArc((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), $t), $x, $y, $w, $h, $from, $sweep) }
function Frame($t, $x, $y, $w, $h, $d) { $g.DrawPath((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), $t), (New-Rounded $x $y $w $h $d)) }
function Hole($draw) { # wat $draw tekent wordt weer doorzichtig
    $script:brush, $keep = $clear, $script:brush
    $g.CompositingMode = 'SourceCopy'
    & $draw
    $g.CompositingMode = 'SourceOver'
    $script:brush = $keep
}
function Gear($x, $y, $r) {
    Hole { Round ($x - $r * 1.45) ($y - $r * 1.45) ($r * 2.9) ($r * 2.9) }
    Round ($x - $r * 0.8) ($y - $r * 0.8) ($r * 1.6) ($r * 1.6)
    for ($i = 0; $i -lt 6; $i++) {
        $s = $g.Save(); $g.TranslateTransform($x, $y); $g.RotateTransform($i * 60)
        Fill (-$r * 0.34) (-$r * 0.6) (-$r * 0.24) (-$r * 1.15) ($r * 0.24) (-$r * 1.15) ($r * 0.34) (-$r * 0.6)
        $g.Restore($s)
    }
    Hole { Round ($x - $r * 0.36) ($y - $r * 0.36) ($r * 0.72) ($r * 0.72) }
}
function Draw-Man { # een poppetje met helm
    Fill 36 30 64 30 61 48 55 57 45 57 39 48
    Fill 33 27 36 15 45 8 55 8 64 15 67 27
    Box 28 25 44 6
    Fill 14 90 17 72 38 62 50 76 62 62 83 72 86 90
}
Icon; Frame 9 24 6 48 88 12; Box 40 12 16 4; Gear 66 50 22                                               # 1 system
Icon; Fill 32 6 68 6 72 56 28 56; Hole { Fill 41 16 59 16 62 40 38 40 }; Box 28 54 8 14; Box 40 54 8 14; Box 52 54 8 14; Box 64 54 8 14; Fill 38 96 50 74 62 96 # 2 focus
Icon; Round 22 6 48 48; Fill 25 42 67 42 46 82; Hole { Round 36 20 20 20 }; Arc 7 16 68 58 24 20 320      # 3 points
Icon; Fill 36 12 64 12 94 88 6 88; Hole { Box 47 18 6 14; Box 46 42 8 16; Box 45 68 10 22 }              # 4 line
Icon; Fill 6 22 34 10 34 78 6 90; Fill 38 10 62 22 62 90 38 78; Fill 66 22 94 10 94 78 66 90              # 5 map
Icon; Stroke 8 @(22, 8, 46, 8, 34, 24, 22, 8); Box 30 22 8 32; Fill 12 52 56 52 56 72 34 96 12 72; Gear 70 62 22 # 6 work
Icon; Round 44 4 12 14; Round 27 12 46 52; Box 27 38 46 26; Fill 27 62 73 62 86 78 14 78; Round 41 80 18 14 # 7 bell
Icon; Draw-Man                                                                                                # 8 man
Icon; Stroke 8 @(32, 6, 68, 6, 50, 26, 32, 6); Box 45 22 10 32; Fill 24 48 76 48 76 70 50 96 24 70; Hole { Box 47 56 6 18 } # 9 shovel
Icon; Fill 50 10 94 31 50 52 6 31; Stroke 9 @(8, 49, 50, 69, 92, 49); Stroke 9 @(8, 68, 50, 88, 92, 68)   # 10 layers
Icon; Box 45 8 10 84; Box 4 44 18 12; Fill 20 30 41 50 20 70; Box 78 44 18 12; Fill 80 30 59 50 80 70     # 11 sideways
Icon; Box 8 45 84 10; Box 44 4 12 18; Fill 30 20 50 41 70 20; Box 44 78 12 18; Fill 30 80 50 59 70 80     # 12 height
Icon; foreach ($a in 1, -1) { foreach ($b in 1, -1) { Fill (50 + 8 * $a) (50 + 8 * $b) (50 + 36 * $a) (50 + 8 * $b) (50 + 27 * $a) (50 + 17 * $b) (50 + 46 * $a) (50 + 36 * $b) (50 + 36 * $a) (50 + 46 * $b) (50 + 17 * $a) (50 + 27 * $b) (50 + 8 * $a) (50 + 36 * $b) } } # 13 shrink
Icon; Arc 11 18 18 64 64 -40 260; Fill 4 46 40 40 16 14                                                   # 14 rotate
Icon; Arc 7 16 24 68 68 0 360; Fill 36 24 50 0 64 24; Stroke 8 @(39, 75, 39, 42, 61, 75, 61, 42)           # 15 north
Icon; Arc 7 28 14 44 44 0 360; Box 46 2 8 24; Box 46 46 8 24; Box 16 32 24 8; Box 60 32 24 8; Box 8 82 84 10 # 16 elevation
Icon; Fill 6 18 40 50 6 82; Box 45 8 10 84; Fill 94 18 60 50 94 82                                        # 17 offline
Icon; Fill 12 58 78 30 88 54 22 82; Arc 7 14 6 72 72 200 140; Fill 84 14 92 38 70 30                       # 18 roll
Icon; Fill 6 88 94 88 94 40; Stroke 8 @(6, 66, 78, 26); Fill 94 18 80 40 68 18                            # 19 slope
Icon; Frame 8 6 6 88 88 26; $s = $g.Save(); $g.TranslateTransform(19, 16); $g.ScaleTransform(0.62, 0.68); Draw-Man; $g.Restore($s) # 20 design
Icon; Fill 36 4 64 4 68 50 32 50; Arc 9 14 34 72 50 20 140; Fill 4 66 26 48 28 74; Fill 96 66 74 48 72 74  # 21 slew
Icon; Arc 11 14 18 60 60 60 230; Fill 58 4 58 42 88 22; Fill 58 62 90 50 84 92                            # 22 curl
Icon; foreach ($a in 0..2) { foreach ($b in 0..2) { Box (8 + 30 * $a) (8 + 30 * $b) 24 24 } }              # 23 area
Icon; Box 6 14 9 72; Box 85 14 9 72; Box 34 45 32 10; Fill 38 30 19 50 38 70; Fill 62 30 81 50 62 70      # 24 reach
Icon; Stroke 14 @(14, 52, 40, 78, 86, 24)                                                                # 25 check
Icon; Round 14 4 72 72; Fill 20 58 80 58 50 98; Hole { Round 34 24 32 32 }                                # 26 pin
$g.Dispose()
for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
        $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($bmp.GetPixel($x, $y).A, 255, 255, 255))
    }
}
$bmp.Save((Join-Path $root "textures\icons.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# triangle.png: een rechthoekige driehoek van 512 x 512 met de rechte hoek linksonder, midden in 1024 x 1024 leeg vlak: van
# scheef bekeken driehoeken valt er een stuk buiten het vakje. Een pixel te groot, zodat er geen naad tussen twee stukken zit.
$bmp, $g = New-Canvas 1024 1024
$g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
$g.FillPolygon([System.Drawing.Brushes]::White, [System.Drawing.PointF[]]@((New-Object System.Drawing.PointF 255, 769), (New-Object System.Drawing.PointF 770.4, 769), (New-Object System.Drawing.PointF 255, 253.6)))
$g.Dispose()
$bmp.Save((Join-Path $root "textures\triangle.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

# icon.png: het icoon van de mod in het spel
$bmp, $g = New-Canvas 512 512
$g.Clear([System.Drawing.Color]::FromArgb(255, 245, 178, 26))
$dark = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 38, 38, 43))
$g.FillPath($dark, (New-Rounded 56 70 400 260 40))
$sand = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 143, 113, 64))
$g.FillRectangle($sand, 80, 94, 352, 212)
$green = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 60, 194, 74)), 10
$g.DrawLine($green, 80, 250, 432, 210)
$yellow = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 242, 194, 27))
$g.FillPolygon($yellow, [System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF 200, 120), (New-Object System.Drawing.PointF 320, 120), (New-Object System.Drawing.PointF 300, 205),
    (New-Object System.Drawing.PointF 220, 205)))
$font = New-Object System.Drawing.Font "Arial", 52, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$format = New-Object System.Drawing.StringFormat
$format.Alignment = [System.Drawing.StringAlignment]::Center
$g.DrawString("EARTHWORKS", $font, $dark, 256, 372, $format)
$g.Dispose()
$bmp.Save((Join-Path $root "icon.png"), [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"shapes.png, icons.png, triangle.png en icon.png gemaakt in $root"
