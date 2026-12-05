# Maakt textures/shapes.png (de drie witte vormen voor het scherm) en icon.png opnieuw.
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
"shapes.png en icon.png gemaakt in $root"
