# Generates thumbnail.png for the mod portal.
#
# Kept in the repo rather than committing only the PNG, so the thumbnail can be regenerated or
# adjusted without hunting for whatever drew it. Not shipped -- build.ps1 copies an explicit
# file list and this is not on it.
#
# The image has to read at 144px, which is what the portal displays, so: three map pins at
# different sizes with the smallest faded out. Size and disappearing are the two things the mod
# does, and they are legible even when the image is tiny.

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$size = 256
$bmp = New-Object System.Drawing.Bitmap($size, $size)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

# Factorio's UI is dark slate; the accent is its orange.
$bg = [System.Drawing.Color]::FromArgb(255, 38, 40, 44)
$g.Clear($bg)

# A faint map grid, enough to read as "map" without competing with the pins.
$grid = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 52, 55, 60), 2)
for ($i = 32; $i -lt $size; $i += 32) {
    $g.DrawLine($grid, $i, 0, $i, $size)
    $g.DrawLine($grid, 0, $i, $size, $i)
}
$grid.Dispose()

function New-Pin {
    param($cx, $cy, $r, $alpha)

    $orange = [System.Drawing.Color]::FromArgb($alpha, 255, 156, 34)
    $dark = [System.Drawing.Color]::FromArgb($alpha, 140, 80, 10)

    # Head and tail are filled as one region and never stroked. Stroking the combined path draws
    # the triangle's top edge straight across the circle, and the seam makes the pin read as a
    # bucket. The outline is faked instead by filling the same silhouette slightly larger in a
    # darker colour underneath.
    function New-Silhouette {
        param($grow)
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        # Winding, not the default Alternate: with two overlapping subpaths Alternate XORs the
        # overlap away, which punches a notch where the tail meets the head.
        $p.FillMode = [System.Drawing.Drawing2D.FillMode]::Winding
        $rr = $r + $grow
        $p.AddEllipse($cx - $rr, $cy - $rr * 2.2, $rr * 2, $rr * 2)
        $tail = New-Object 'System.Drawing.PointF[]' 3
        $tail[0] = New-Object System.Drawing.PointF(($cx - $rr * 0.60), ($cy - $rr * 0.85))
        $tail[1] = New-Object System.Drawing.PointF(($cx + $rr * 0.60), ($cy - $rr * 0.85))
        $tail[2] = New-Object System.Drawing.PointF($cx, ($cy + $rr * 0.75))
        $p.AddPolygon($tail)
        return $p
    }

    $outline = New-Silhouette -grow 3
    $outlineBrush = New-Object System.Drawing.SolidBrush($dark)
    $g.FillPath($outlineBrush, $outline)
    $outlineBrush.Dispose()
    $outline.Dispose()

    $path = New-Silhouette -grow 0
    $brush = New-Object System.Drawing.SolidBrush($orange)
    $g.FillPath($brush, $path)
    $brush.Dispose()
    $path.Dispose()

    # Hole in the head, so the shape still reads as a map pin at small sizes.
    $holeBrush = New-Object System.Drawing.SolidBrush($bg)
    $hr = $r * 0.40
    $g.FillEllipse($holeBrush, ($cx - $hr), ($cy - $r * 1.2 - $hr), ($hr * 2), ($hr * 2))
    $holeBrush.Dispose()
}

# Large, medium, small-and-fading: the mod makes tags bigger, and makes them come and go.
New-Pin -cx 74  -cy 186 -r 46 -alpha 255
New-Pin -cx 162 -cy 150 -r 30 -alpha 200
New-Pin -cx 216 -cy 108 -r 18 -alpha 90

$g.Dispose()

$out = Join-Path $PSScriptRoot "thumbnail.png"
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

Write-Output "wrote $out ($([math]::Round((Get-Item $out).Length / 1KB, 1)) KB)"
