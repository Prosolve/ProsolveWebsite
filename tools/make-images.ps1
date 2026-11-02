# Generates web-sized images in site\assets\images from the originals in Assets\.
# Originals are never modified. Re-run any time an original changes:
#   powershell -ExecutionPolicy Bypass -File tools\make-images.ps1

Add-Type -AssemblyName System.Drawing

$root   = Split-Path -Parent $PSScriptRoot
$assets = Join-Path $root 'Assets'
$out    = Join-Path $root 'site\assets\images'
New-Item -ItemType Directory -Force $out | Out-Null

$jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$green     = [System.Drawing.Color]::FromArgb(68, 149, 60)   # Prosolve logo green (#44953c)

function New-Graphics($bmp) {
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode  = 'HighQualityBicubic'
    $g.SmoothingMode      = 'HighQuality'
    $g.PixelOffsetMode    = 'HighQuality'
    $g.CompositingQuality = 'HighQuality'
    $g.TextRenderingHint  = 'AntiAliasGridFit'
    $g
}

function Save-Bitmap($bmp, [string]$name, [int]$quality = 85) {
    $dest = Join-Path $out $name
    if ($name -like '*.jpg') {
        $p = New-Object System.Drawing.Imaging.EncoderParameters 1
        $p.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$quality)
        $bmp.Save($dest, $jpegCodec, $p)
    } else {
        $bmp.Save($dest, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    '{0,-30} {1,5}x{2,-5} {3,7:N0} KB' -f $name, $bmp.Width, $bmp.Height, ((Get-Item $dest).Length / 1KB)
}

# Crops (optional) then resizes to $width, returning a new bitmap. $white fills the background first.
function Get-Resized {
    param([string]$src, [int]$width, [int[]]$crop = $null, [int]$height = 0, [switch]$white)
    $img = [System.Drawing.Image]::FromFile($src)
    try {
        if ($crop) { $sx, $sy, $sw, $sh = $crop } else { $sx = 0; $sy = 0; $sw = $img.Width; $sh = $img.Height }
        $w = [Math]::Min($width, $sw)
        $h = if ($height) { $height } else { [int][Math]::Round($sh * $w / $sw) }
        $bmp = New-Object System.Drawing.Bitmap $w, $h
        $g = New-Graphics $bmp
        if ($white) { $g.Clear([System.Drawing.Color]::White) }
        $attr = New-Object System.Drawing.Imaging.ImageAttributes
        $attr.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)  # avoids faint edge lines
        $g.DrawImage($img, (New-Object System.Drawing.Rectangle 0, 0, $w, $h), $sx, $sy, $sw, $sh, [System.Drawing.GraphicsUnit]::Pixel, $attr)
        $g.Dispose()
        $bmp
    } finally { $img.Dispose() }
}

# Crops (optional) then resizes to $width, saving as .jpg or .png by extension.
function Save-Web {
    param([string]$src, [string]$name, [int]$width, [int]$quality = 85, [int[]]$crop = $null, [int]$height = 0)
    $bmp = Get-Resized $src $width -crop $crop -height $height -white:($name -like '*.jpg')
    Save-Bitmap $bmp $name $quality
    $bmp.Dispose()
}

# Turns the logo (green and black on white) into a transparent PNG for light backgrounds.
# There is no reversed version: "VE" is a white knockout on the swoosh, so it vanishes on dark colours.
function Save-LogoAlpha {
    param([string]$src, [string]$name, [int]$width)
    $bmp = Get-Resized $src $width -crop $logoCrop -white
    $res = New-Object System.Drawing.Bitmap $bmp.Width, $bmp.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rect = New-Object System.Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height
    $sd = $bmp.LockBits($rect, 'ReadOnly', [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $dd = $res.LockBits($rect, 'WriteOnly', [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $n = $sd.Stride * $bmp.Height
    $px = New-Object byte[] $n
    [System.Runtime.InteropServices.Marshal]::Copy($sd.Scan0, $px, 0, $n)
    for ($i = 0; $i -lt $n; $i += 4) {
        $b = $px[$i]; $gg = $px[$i + 1]; $r = $px[$i + 2]
        $min = [Math]::Min($r, [Math]::Min($gg, $b)); $max = [Math]::Max($r, [Math]::Max($gg, $b))
        if ($max - $min -gt 24) {
            # green: unmix from white against the brand green's darkest channel (60)
            $a = [Math]::Min(255, [int]((255 - $min) * 255 / 195))
            $px[$i] = 60; $px[$i + 1] = 149; $px[$i + 2] = 68
        } else {
            # black lettering (grey when anti-aliased)
            $a = 255 - $min
            $px[$i] = 17; $px[$i + 1] = 17; $px[$i + 2] = 17
        }
        $px[$i + 3] = [byte]$a
    }
    [System.Runtime.InteropServices.Marshal]::Copy($px, 0, $dd.Scan0, $n)
    $bmp.UnlockBits($sd); $res.UnlockBits($dd); $bmp.Dispose()
    Save-Bitmap $res $name
    $res.Dispose()
}

# Square icon: logo-green rounded tile with an italic white "P", echoing the PROSOLVE lettering.
function Save-Icon([string]$name, [int]$size) {
    $bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = New-Graphics $bmp
    $r = [int]($size * .22)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $path.AddArc(0, 0, $r * 2, $r * 2, 180, 90); $path.AddArc($size - $r * 2 - 1, 0, $r * 2, $r * 2, 270, 90)
    $path.AddArc($size - $r * 2 - 1, $size - $r * 2 - 1, $r * 2, $r * 2, 0, 90); $path.AddArc(0, $size - $r * 2 - 1, $r * 2, $r * 2, 90, 90)
    $path.CloseFigure()
    $g.FillPath((New-Object System.Drawing.SolidBrush $green), $path)
    $font = New-Object System.Drawing.Font 'Arial', ($size * .62), ([System.Drawing.FontStyle]'Bold, Italic'), ([System.Drawing.GraphicsUnit]::Pixel)
    $fmt = New-Object System.Drawing.StringFormat
    $fmt.Alignment = 'Center'; $fmt.LineAlignment = 'Center'
    $g.DrawString('P', $font, [System.Drawing.Brushes]::White, (New-Object System.Drawing.RectangleF (-$size * .03), ($size * .04), $size, $size), $fmt)
    Save-Bitmap $bmp $name
    $g.Dispose(); $bmp.Dispose()
}

$a = { param($f) Join-Path $assets $f }
$logoSrc  = & $a 'Prosolve_Logo_HIRES.jpg'
$logoCrop = 56, 100, 1112, 652   # trims the white margin around the logo

# Brand
Save-LogoAlpha $logoSrc 'prosolve-logo.png'         560
Save-Icon 'favicon-32.png'        32
Save-Icon 'apple-touch-icon.png' 180
Save-Web (& $a 'revup-blaze-logo.png') 'revup-blaze-logo.png' 720   # same file as the RevUp Blaze website's logo

# Photography and artwork
Save-Web (& $a 'world.png')            'world-1400.jpg'    1400 -quality 80
Save-Web (& $a 'world.png')            'world-800.jpg'      800 -quality 80
Save-Web (& $a 'Football.JPG')         'football-1200.jpg' 1200 -quality 82
Save-Web (& $a 'Football.JPG')         'football-800.jpg'   800 -quality 82
Save-Web (& $a 'ProsolveLogo1999.BMP') 'logo-1999.png'      300

# Social sharing image (1200x630): logo on white with the globe to the right
$og = New-Object System.Drawing.Bitmap 1200, 630
$g = New-Graphics $og
$g.Clear([System.Drawing.Color]::White)
$world = [System.Drawing.Image]::FromFile((& $a 'world.png'))
$g.DrawImage($world, (New-Object System.Drawing.Rectangle 420, -20, 1012, 668), 0, 0, $world.Width, $world.Height, [System.Drawing.GraphicsUnit]::Pixel)
$world.Dispose()
$fade = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Object System.Drawing.Rectangle 400, 0, 380, 630), ([System.Drawing.Color]::White), ([System.Drawing.Color]::FromArgb(0, 255, 255, 255)), 0.0
$g.FillRectangle($fade, 400, 0, 380, 630)
$g.FillRectangle([System.Drawing.Brushes]::White, 0, 0, 401, 630)
$logo = [System.Drawing.Image]::FromFile((Join-Path $out 'prosolve-logo.png'))
$g.DrawImage($logo, 60, 150, 560, [int](560 * $logo.Height / $logo.Width))
$logo.Dispose()
$g.FillRectangle((New-Object System.Drawing.SolidBrush $green), 0, 600, 1200, 30)
Save-Bitmap $og 'og-image.jpg' 84
$g.Dispose(); $og.Dispose()

# favicon.ico (browsers request it at the site root): a single 32x32 PNG wrapped in an ICO header
$png = [System.IO.File]::ReadAllBytes((Join-Path $out 'favicon-32.png'))
$ico = New-Object System.IO.MemoryStream
$bw  = New-Object System.IO.BinaryWriter $ico
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)          # header: reserved, type=icon, count
$bw.Write([byte]32); $bw.Write([byte]32); $bw.Write([byte]0); $bw.Write([byte]0)
$bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$png.Length); $bw.Write([uint32]22)
$bw.Write($png); $bw.Flush()
[System.IO.File]::WriteAllBytes((Join-Path $root 'site\favicon.ico'), $ico.ToArray())
'favicon.ico written to site root'
