# Proefdraai van Earthworks buiten het spel: voert proefdraai.lua uit (de scripts van de mod met een nagebootst spel),
# toont het verslag en tekent wat het scherm getekend heeft als png. Het beeld recht van voren komt in
# docs\scherm-voorbeeld.png.
#   powershell -ExecutionPolicy Bypass -File tools\proefdraai.ps1
# Er staat geen Lua op deze pc; de LuaJIT van OBS Studio (lua51.dll) voert het uit. Met een andere Lua 5.1-dll: -LuaDll.
param(
    [string]$EarthAssist = "$env:USERPROFILE\Documents\My Games\FarmingSimulator2025\mods\FS25_0_EarthAssist",
    [string]$LuaDll = "C:\Program Files\obs-studio\bin\64bit\lua51.dll"
)
$mod = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $env:TEMP "earthworks-proefdraai"
New-Item -ItemType Directory -Force $dir | Out-Null
if (-not (Test-Path $LuaDll)) { throw "Geen Lua gevonden: $LuaDll" }
# De mappen gaan als globale waarden mee in een startbestandje (de dll ziet omgevingsvariabelen van PowerShell niet)
$start = Join-Path $dir "start.lua"
$lines = foreach ($pair in @(@("EW_MOD", $mod), @("EW_EARTHASSIST", $EarthAssist), @("EW_OUT", $dir), @("dofile", "$PSScriptRoot\proefdraai.lua"))) {
    $path = $pair[1] -replace '\\', '/'
    if ($pair[0] -eq "dofile") { "dofile([[$path]])" } else { "$($pair[0]) = [[$path/]]" }
}
[System.IO.File]::WriteAllLines($start, [string[]]$lines)
Add-Type -TypeDefinition (@'
using System;
using System.Runtime.InteropServices;
public static class LuaRun {
    const string D = @"LUA_DLL";
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr luaL_newstate();
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern void luaL_openlibs(IntPtr L);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern int luaL_loadfile(IntPtr L, string f);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern int lua_pcall(IntPtr L, int a, int r, int e);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr lua_tolstring(IntPtr L, int i, IntPtr len);
    [DllImport(D, CallingConvention = CallingConvention.Cdecl)] static extern void lua_close(IntPtr L);
    public static string Run(string file) {
        IntPtr L = luaL_newstate();
        luaL_openlibs(L);
        int rc = luaL_loadfile(L, file);
        if (rc == 0) rc = lua_pcall(L, 0, 0, 0);
        string result = rc == 0 ? "lua: uitgevoerd" : "lua FOUT: " + Marshal.PtrToStringAnsi(lua_tolstring(L, -1, IntPtr.Zero));
        lua_close(L);
        return result;
    }
}
'@).Replace("LUA_DLL", $LuaDll)
Remove-Item "$dir\report.txt", "$dir\draws*.txt" -ErrorAction SilentlyContinue
[LuaRun]::Run($start)
if (Test-Path "$dir\report.txt") { Get-Content "$dir\report.txt" -Encoding UTF8 }

Add-Type -AssemblyName System.Drawing
$W, $H = 1142, 730
$images = @{
    "shapes.png"       = New-Object System.Drawing.Bitmap "$mod\textures\shapes.png"
    "font_regular.png" = New-Object System.Drawing.Bitmap "$EarthAssist\textures\font_regular.png"
    "font_bold.png"    = New-Object System.Drawing.Bitmap "$EarthAssist\textures\font_bold.png"
}
function ToSrgb([double]$v) { return [Math]::Pow([Math]::Max([double]0, [Math]::Min([double]1, $v)), 1 / 2.2) }

foreach ($file in Get-ChildItem "$dir\draws*.txt") {
    $H = if ($file.BaseName -eq "draws_glas") { [int]($W / 1.2) } else { 730 } # draws_glas: glas van 1,2 (de Volvo)
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.InterpolationMode = 'HighQualityBilinear'
    $g.Clear([System.Drawing.Color]::FromArgb(255, 60, 20, 60)) # paars = hier is niets getekend
    foreach ($line in [System.IO.File]::ReadAllLines($file.FullName)) {
        $p = $line.Split('|')
        $c = $p[1].Split(',') | ForEach-Object { [double]::Parse($_, [cultureinfo]::InvariantCulture) }
        $r = $p[2].Split(',') | ForEach-Object { [double]::Parse($_, [cultureinfo]::InvariantCulture) }
        $rot = [double]::Parse($p[3], [cultureinfo]::InvariantCulture)
        $cx = ($r[0] + $r[2] / 2) * $W; $cy = ($r[1] + $r[3] / 2) * $H     # y omhoog
        $hw = $r[2] * $W / 2; $hh = $r[3] * $H / 2
        $e1x = [Math]::Cos($rot); $e1y = [Math]::Sin($rot)
        $ul = New-Object System.Drawing.PointF ([single]($cx - $hw * $e1x - $hh * $e1y)), ([single]($H - ($cy - $hw * $e1y + $hh * $e1x)))
        $ur = New-Object System.Drawing.PointF ([single]($cx + $hw * $e1x - $hh * $e1y)), ([single]($H - ($cy + $hw * $e1y + $hh * $e1x)))
        $ll = New-Object System.Drawing.PointF ([single]($cx - $hw * $e1x + $hh * $e1y)), ([single]($H - ($cy - $hw * $e1y - $hh * $e1x)))
        $lr = New-Object System.Drawing.PointF ([single]($cx + $hw * $e1x + $hh * $e1y)), ([single]($H - ($cy + $hw * $e1y - $hh * $e1x)))
        if ($p[0] -eq "pixel.png" -or $p[4] -eq "") {
            $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb([int](255 * $c[3]), [int](255 * (ToSrgb $c[0])), [int](255 * (ToSrgb $c[1])), [int](255 * (ToSrgb $c[2]))))
            $g.FillPolygon($brush, [System.Drawing.PointF[]]@($ul, $ur, $lr, $ll))
            $brush.Dispose()
        } else {
            $img = $images[$p[0]]
            $uv = $p[4].Split(',') | ForEach-Object { [double]::Parse($_, [cultureinfo]::InvariantCulture) }
            # uv: linksonder, linksboven, rechtsonder, rechtsboven van de (gedraaide) rechthoek. Een staande letter wordt een
            # kwartslag gedraaid getekend, dus: het omsluitende vak in de afbeelding, en waar de hoeken daarvan op het beeld komen.
            $ax = $uv[0] * $img.Width; $ay = (1 - $uv[1]) * $img.Height
            $bx = $uv[2] * $img.Width - $ax; $by = (1 - $uv[3]) * $img.Height - $ay   # naar linksboven
            $dx = $uv[4] * $img.Width - $ax; $dy = (1 - $uv[5]) * $img.Height - $ay   # naar rechtsonder
            $det = $bx * $dy - $by * $dx
            $xs = @($uv[0], $uv[2], $uv[4], $uv[6]) | ForEach-Object { $_ * $img.Width }
            $ys = @($uv[1], $uv[3], $uv[5], $uv[7]) | ForEach-Object { (1 - $_) * $img.Height }
            $x0 = ($xs | Measure-Object -Minimum).Minimum; $x1 = ($xs | Measure-Object -Maximum).Maximum
            $y0 = ($ys | Measure-Object -Minimum).Minimum; $y1 = ($ys | Measure-Object -Maximum).Maximum
            $map = {
                param($qx, $qy)
                $al = (($qx - $ax) * $dy - ($qy - $ay) * $dx) / $det
                $be = ($bx * ($qy - $ay) - $by * ($qx - $ax)) / $det
                New-Object System.Drawing.PointF ([single]($ll.X + $al * ($ul.X - $ll.X) + $be * ($lr.X - $ll.X))), ([single]($ll.Y + $al * ($ul.Y - $ll.Y) + $be * ($lr.Y - $ll.Y)))
            }
            $src = New-Object System.Drawing.RectangleF ([single]$x0), ([single]$y0), ([single]($x1 - $x0)), ([single]($y1 - $y0))
            $nul = & $map $x0 $y0; $nur = & $map $x1 $y0; $nll = & $map $x0 $y1
            $ul = $nul; $ur = $nur; $ll = $nll
            $cm = New-Object System.Drawing.Imaging.ColorMatrix
            $cm.Matrix00 = [single](ToSrgb $c[0]); $cm.Matrix11 = [single](ToSrgb $c[1]); $cm.Matrix22 = [single](ToSrgb $c[2]); $cm.Matrix33 = [single]$c[3]
            $ia = New-Object System.Drawing.Imaging.ImageAttributes
            $ia.SetColorMatrix($cm)
            $g.DrawImage($img, [System.Drawing.PointF[]]@($ul, $ur, $ll), $src, [System.Drawing.GraphicsUnit]::Pixel, $ia)
            $ia.Dispose()
        }
    }
    $g.Dispose()
    $out = Join-Path $dir ($file.BaseName + ".png")
    if ($file.BaseName -eq "draws") { $out = Join-Path $mod "docs\scherm-voorbeeld.png" }
    $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    "getekend: $out"
}
