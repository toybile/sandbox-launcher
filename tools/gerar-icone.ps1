# Gera src\icone.ico (16 a 256 px): quadrado arredondado azul com uma caixa branca aberta.
Add-Type -AssemblyName System.Drawing
$out = Join-Path $PSScriptRoot '..\src\icone.ico'
$sizes = 16, 24, 32, 48, 64, 256
$pngs = foreach ($s in $sizes) {
  $bmp = New-Object Drawing.Bitmap $s, $s
  $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
  $k = $s / 256.0
  # Fundo
  $r = 56 * $k; $m = 8 * $k; $wd = $s - 2 * $m
  $p = New-Object Drawing.Drawing2D.GraphicsPath
  $p.AddArc($m, $m, 2 * $r, 2 * $r, 180, 90); $p.AddArc($m + $wd - 2 * $r, $m, 2 * $r, 2 * $r, 270, 90)
  $p.AddArc($m + $wd - 2 * $r, $m + $wd - 2 * $r, 2 * $r, 2 * $r, 0, 90); $p.AddArc($m, $m + $wd - 2 * $r, 2 * $r, 2 * $r, 90, 90); $p.CloseFigure()
  $br = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.PointF 0, 0), (New-Object Drawing.PointF $s, $s), [Drawing.Color]::FromArgb(255, 76, 141, 255), [Drawing.Color]::FromArgb(255, 0, 80, 179))
  $g.FillPath($br, $p)
  # Caixa (cubo) em linhas brancas
  $pw = [math]::Max(1.4, 16 * $k)
  $pen = New-Object Drawing.Pen ([Drawing.Color]::White), $pw; $pen.LineJoin = 'Round'; $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
  function P($x, $y) { New-Object Drawing.PointF ($x * $k), ($y * $k) }
  $top = P 128 58; $l = P 66 92; $rr = P 190 92; $mid = P 128 126; $bl = P 66 166; $brp = P 190 166; $bot = P 128 200
  $g.DrawPolygon($pen, [Drawing.PointF[]]@($top, $rr, $brp, $bot, $bl, $l))
  $g.DrawLines($pen, [Drawing.PointF[]]@($l, $mid, $rr)); $g.DrawLine($pen, $mid, $bot)
  $ms = New-Object IO.MemoryStream; $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
  , $ms.ToArray()
}
$fs = [IO.File]::Create($out); $bw = New-Object IO.BinaryWriter $fs
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$off = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $s = $sizes[$i]; $b = $(if ($s -ge 256) { 0 } else { $s })
  $bw.Write([byte]$b); $bw.Write([byte]$b); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$off); $off += $pngs[$i].Length
}
foreach ($d in $pngs) { $bw.Write($d) }
$bw.Close()
"Gerado: $out"
