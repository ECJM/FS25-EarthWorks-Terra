# Maakt de piepjes in sounds/ opnieuw: elk geluid wordt hier berekend (sinussen met een omhullende), als wav
# weggeschreven en met ffmpeg (libvorbis) naar ogg gezet. Draaien vanuit elke map:
#   powershell -File tools\maak-geluiden.ps1 [-Ffmpeg pad\naar\ffmpeg.exe]
# Zonder -Ffmpeg zoekt het script een ffmpeg met libvorbis in het pad en in de gewone programmamappen.
param([string]$Ffmpeg)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$rate = 44100

if (-not $Ffmpeg) {
    $list = @((Get-Command ffmpeg -ErrorAction SilentlyContinue).Source) + @(Get-ChildItem 'C:\Program Files', 'C:\Program Files (x86)', "$env:LOCALAPPDATA\Programs" -Recurse -Depth 4 -Filter ffmpeg.exe -ErrorAction SilentlyContinue | ForEach-Object FullName)
    $Ffmpeg = $list | Where-Object { $_ -and ((& $_ -hide_banner -encoders 2>$null) -match 'libvorbis') } | Select-Object -First 1
    if (-not $Ffmpeg) { throw 'Geen ffmpeg met libvorbis gevonden; geef er een op met -Ffmpeg.' }
}

# Een toon: per stuk (freq in Hz, duur in s) met boventonen (veelvoud = sterkte); attack / release in s; decay = de
# tijd waarin een tik wegsterft (0 = blijft gelijk). Geeft de samples (-1..1).
function New-Tone($parts, $harmonics, $attack, $release, $decay) {
    $out = New-Object System.Collections.Generic.List[double]
    $phase = 0.0
    foreach ($p in $parts) {
        $n = [int]($p.dur * $rate)
        for ($i = 0; $i -lt $n; $i++) {
            $t = $i / $rate
            $phase += 2 * [Math]::PI * $p.freq / $rate
            $v = 0.0
            foreach ($h in $harmonics.GetEnumerator()) { $v += $h.Value * [Math]::Sin($phase * $h.Key) }
            if ($decay -gt 0) { $v *= [Math]::Exp(-$t / $decay) }
            $out.Add($v)
        }
    }
    $total = $out.Count
    $a, $r = [int]($attack * $rate), [int]($release * $rate)
    $peak = 0.0
    for ($i = 0; $i -lt $total; $i++) {
        $g = 1.0
        if ($i -lt $a) { $g = $i / $a }
        if ($i -gt $total - $r) { $g = [Math]::Min($g, ($total - $i) / $r) }
        $out[$i] = $out[$i] * [Math]::Sin($g * [Math]::PI / 2) # zachte flanken, geen klik
        $peak = [Math]::Max($peak, [Math]::Abs($out[$i]))
    }
    for ($i = 0; $i -lt $total; $i++) { $out[$i] = $out[$i] / $peak * 0.8 }
    return $out
}

function Save-Ogg($name, $samples) {
    $wav = Join-Path $env:TEMP "earthworks-$name.wav"
    $ms = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter $ms
    $bytes = $samples.Count * 2
    $w.Write([Text.Encoding]::ASCII.GetBytes('RIFF')); $w.Write([int](36 + $bytes)); $w.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
    $w.Write([int]16); $w.Write([int16]1); $w.Write([int16]1); $w.Write([int]$rate); $w.Write([int]($rate * 2)); $w.Write([int16]2); $w.Write([int16]16)
    $w.Write([Text.Encoding]::ASCII.GetBytes('data')); $w.Write([int]$bytes)
    foreach ($s in $samples) { $w.Write([int16][Math]::Round($s * 32767)) }
    [IO.File]::WriteAllBytes($wav, $ms.ToArray())
    New-Item -ItemType Directory -Force (Join-Path $root 'sounds') | Out-Null
    $ogg = Join-Path $root "sounds\$name.ogg"
    & $Ffmpeg -hide_banner -loglevel error -y -i $wav -c:a libvorbis -q:a 5 $ogg
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg faalde voor $name" }
    Remove-Item $wav
    "sounds\$name.ogg  $([Math]::Round($samples.Count / $rate, 2)) s"
}

$soft = @{ 1 = 1.0; 2 = 0.25; 3 = 0.08 }      # warm: grondtoon met een beetje boventoon
$alarm = @{ 1 = 1.0; 3 = 0.3; 5 = 0.12 }      # scherper: oneven boventonen, richting blokgolf
# te hoog: kort en helder (A6), snel herhaald
Save-Ogg 'hoog' (New-Tone @(@{ freq = 1760; dur = 0.09 }) $soft 0.004 0.03 0.05)
# op hoogte: een rustige vaste toon (E6); 0,31 s lang en elke 0,28 s opnieuw, zodat hij doorloopt
Save-Ogg 'goed' (New-Tone @(@{ freq = 1318.5; dur = 0.31 }) $soft 0.03 0.03 0)
# te laag: lager en ronder (D5), traag herhaald
Save-Ogg 'laag' (New-Tone @(@{ freq = 587.3; dur = 0.16 }) $soft 0.006 0.05 0.09)
# te diep: twee tonen omlaag als alarm, heel snel herhaald
Save-Ogg 'diep' (New-Tone @(@{ freq = 1396.9; dur = 0.05 }, @{ freq = 1046.5; dur = 0.05 }) $alarm 0.003 0.012 0)
