# Generates STUDIQ launcher icons: legacy mipmaps plus Android adaptive foregrounds.
# Run from the repository root:  powershell -ExecutionPolicy Bypass -File tool/generate_icons.ps1
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$res = Join-Path $root 'android/app/src/main/res'

function New-RoundedRectPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $path.AddArc($x, $y, $d, $d, 180, 90)
    $path.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $path.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $path.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function New-PointArray([float[]]$coords) {
    $points = New-Object 'System.Drawing.PointF[]' ($coords.Length / 2)
    for ($i = 0; $i -lt $coords.Length; $i += 2) {
        $points[$i / 2] = New-Object System.Drawing.PointF($coords[$i], $coords[$i + 1])
    }
    return ,$points
}

# Draws Quill the owl centered at (cx, cy) inside a W x H box.
function Draw-Owl($g, [float]$cx, [float]$cy, [float]$w, [float]$h) {
    $cream = [System.Drawing.ColorTranslator]::FromHtml('#FBF7EE')
    $creamBrush = New-Object System.Drawing.SolidBrush($cream)
    $sand = [System.Drawing.ColorTranslator]::FromHtml('#EFE3CE')
    $sandBrush = New-Object System.Drawing.SolidBrush($sand)
    $ink = [System.Drawing.ColorTranslator]::FromHtml('#241F35')
    $inkBrush = New-Object System.Drawing.SolidBrush($ink)
    $gold = [System.Drawing.ColorTranslator]::FromHtml('#F0B45A')
    $goldBrush = New-Object System.Drawing.SolidBrush($gold)

    $left = $cx - $w / 2
    $top = $cy - $h / 2

    # Small feather tufts behind the head.
    $leftTuft = New-PointArray @(
        ($left + $w * 0.16), ($top + $h * 0.24),
        ($left + $w * 0.21), ($top + $h * 0.04),
        ($left + $w * 0.40), ($top + $h * 0.15)
    )
    $rightTuft = New-PointArray @(
        ($left + $w * 0.84), ($top + $h * 0.24),
        ($left + $w * 0.79), ($top + $h * 0.04),
        ($left + $w * 0.60), ($top + $h * 0.15)
    )
    $g.FillPolygon($creamBrush, $leftTuft)
    $g.FillPolygon($creamBrush, $rightTuft)

    # Body behind the head.
    $g.FillEllipse(
        $creamBrush,
        $left + $w * 0.17,
        $top + $h * 0.44,
        $w * 0.66,
        $h * 0.52
    )

    # Head.
    $g.FillEllipse(
        $creamBrush,
        $left + $w * 0.10,
        $top + $h * 0.08,
        $w * 0.80,
        $h * 0.56
    )

    # Soft chest patch.
    $g.FillEllipse(
        $sandBrush,
        $left + $w * 0.31,
        $top + $h * 0.58,
        $w * 0.38,
        $h * 0.32
    )

    # Eyes.
    $eyeR = $w * 0.105
    $eyeY = $top + $h * 0.35
    $leftEyeX = $left + $w * 0.36
    $rightEyeX = $left + $w * 0.64
    $g.FillEllipse($inkBrush, $leftEyeX - $eyeR / 2, $eyeY - $eyeR / 2, $eyeR, $eyeR)
    $g.FillEllipse($inkBrush, $rightEyeX - $eyeR / 2, $eyeY - $eyeR / 2, $eyeR, $eyeR)

    # Catchlights.
    $dot = $w * 0.034
    $g.FillEllipse($creamBrush, $leftEyeX - $eyeR * 0.28, $eyeY - $eyeR * 0.30, $dot, $dot)
    $g.FillEllipse($creamBrush, $rightEyeX - $eyeR * 0.28, $eyeY - $eyeR * 0.30, $dot, $dot)

    # Beak between the eyes.
    $beak = New-PointArray @(
        $cx, ($top + $h * 0.39),
        ($cx - $w * 0.052), ($top + $h * 0.47),
        $cx, ($top + $h * 0.53),
        ($cx + $w * 0.052), ($top + $h * 0.47)
    )
    $g.FillPolygon($goldBrush, $beak)

    # Tiny feet.
    $footW = $w * 0.06
    $footY = $top + $h * 0.90
    $leftFoot = New-PointArray @(
        ($cx - $w * 0.12), $footY,
        ($cx - $w * 0.12 - $footW), ($footY + $h * 0.05),
        ($cx - $w * 0.12 + $footW), ($footY + $h * 0.05)
    )
    $rightFoot = New-PointArray @(
        ($cx + $w * 0.12), $footY,
        ($cx + $w * 0.12 - $footW), ($footY + $h * 0.05),
        ($cx + $w * 0.12 + $footW), ($footY + $h * 0.05)
    )
    $g.FillPolygon($goldBrush, $leftFoot)
    $g.FillPolygon($goldBrush, $rightFoot)

    # Little gold spark above the head.
    $sx = $left + $w * 0.94
    $sy = $top + $h * 0.04
    $sparkW = $w * 0.07
    $sparkH = $h * 0.08
    $spark = New-PointArray @(
        $sx, ($sy - $sparkH / 2),
        ($sx + $sparkW / 2), $sy,
        $sx, ($sy + $sparkH / 2),
        ($sx - $sparkW / 2), $sy
    )
    $g.FillPolygon($goldBrush, $spark)

    $creamBrush.Dispose()
    $sandBrush.Dispose()
    $inkBrush.Dispose()
    $goldBrush.Dispose()
}

function New-Canvas([int]$size) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    return @($bmp, $g)
}

function New-LegacyIcon([int]$size, [string]$path) {
    $pair = New-Canvas $size
    $bmp = $pair[0]
    $g = $pair[1]
    $g.Clear([System.Drawing.Color]::Transparent)

    $r = [float]($size * 0.22)
    $shape = New-RoundedRectPath 0 0 $size $size $r
    $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        (New-Object System.Drawing.PointF(0, 0)),
        (New-Object System.Drawing.PointF($size, $size)),
        [System.Drawing.ColorTranslator]::FromHtml('#6A55D8'),
        [System.Drawing.ColorTranslator]::FromHtml('#3F2E86')
    )
    $g.FillPath($brush, $shape)
    $brush.Dispose()
    $shape.Dispose()

    Draw-Owl $g ($size / 2) ($size * 0.52) ($size * 0.68) ($size * 0.72)
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose()
    $bmp.Dispose()
}

function New-Foreground([int]$size, [string]$path) {
    $pair = New-Canvas $size
    $bmp = $pair[0]
    $g = $pair[1]
    $g.Clear([System.Drawing.Color]::Transparent)
    # Adaptive foreground safe zone: keep the mark within the centre 66/108.
    Draw-Owl $g ($size / 2) ($size * 0.52) ($size * 0.56) ($size * 0.60)
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose()
    $bmp.Dispose()
}

$densities = @(
    @{ dir = 'mipmap-mdpi'; legacy = 48; foreground = 108 },
    @{ dir = 'mipmap-hdpi'; legacy = 72; foreground = 162 },
    @{ dir = 'mipmap-xhdpi'; legacy = 96; foreground = 216 },
    @{ dir = 'mipmap-xxhdpi'; legacy = 144; foreground = 324 },
    @{ dir = 'mipmap-xxxhdpi'; legacy = 192; foreground = 432 }
)

foreach ($d in $densities) {
    $dir = Join-Path $res $d.dir
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    New-LegacyIcon $d.legacy (Join-Path $dir 'ic_launcher.png')
    New-Foreground $d.foreground (Join-Path $dir 'ic_launcher_foreground.png')
}

$anydpi = Join-Path $res 'mipmap-anydpi-v26'
New-Item -ItemType Directory -Force -Path $anydpi | Out-Null
$adaptive = @'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
'@
Set-Content -Path (Join-Path $anydpi 'ic_launcher.xml') -Value $adaptive -Encoding UTF8

$drawable = Join-Path $res 'drawable'
New-Item -ItemType Directory -Force -Path $drawable | Out-Null
@'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <gradient
        android:angle="315"
        android:startColor="#6A55D8"
        android:endColor="#3F2E86"
        android:type="linear" />
</shape>
'@ | Set-Content -Path (Join-Path $drawable 'ic_launcher_background.xml') -Encoding UTF8

# A high-resolution preview for design review.
New-LegacyIcon 512 (Join-Path $PSScriptRoot 'icon_preview.png')

Write-Output 'Launcher icons generated.'
