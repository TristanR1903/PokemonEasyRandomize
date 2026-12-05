Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$projectRoot = Split-Path -Parent $PSScriptRoot
$pngPath = Join-Path $projectRoot 'assets\app_icon.png'
$icoPath = Join-Path $projectRoot 'windows\runner\resources\app_icon.ico'

function New-IconBitmap([int]$size) {
    $visual = New-Object System.Windows.Media.DrawingVisual
    $context = $visual.RenderOpen()
    $scale = $size / 256.0
    $context.PushTransform([System.Windows.Media.ScaleTransform]::new($scale, $scale))

    # Lucide Shuffle paths, with the Poké Ball drawn over their crossing.
    $context.PushTransform([System.Windows.Media.MatrixTransform]::new(8.4, 0, 0, 8.4, 27, 27))
    $red = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.ColorConverter]::ConvertFromString('#d83a42'))
    $white = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Colors]::White)
    $redLine = [System.Windows.Media.Pen]::new($red, 1.9)
    $whiteLine = [System.Windows.Media.Pen]::new($white, 1.9)
    $redLine.StartLineCap = 'Round'; $redLine.EndLineCap = 'Round'; $redLine.LineJoin = 'Round'
    $whiteLine.StartLineCap = 'Round'; $whiteLine.EndLineCap = 'Round'; $whiteLine.LineJoin = 'Round'
    $context.DrawGeometry($null, $redLine, [System.Windows.Media.Geometry]::Parse('M2 18h1.973a4 4 0 0 0 3.3-1.7l5.454-8.6a4 4 0 0 1 3.3-1.7h3.8'))
    $context.DrawGeometry($null, $whiteLine, [System.Windows.Media.Geometry]::Parse('M2 6h1.972a4 4 0 0 1 3.6 2.2M19.5 18h-3.541a4 4 0 0 1-3.3-1.8l-.359-.45'))
    $context.DrawGeometry($red, $null, [System.Windows.Media.Geometry]::Parse('M19.25 4.5Q19.25 4 19.7 4.28l2.2 1.4q.52.32 0 .64l-2.2 1.4q-.45.28-.45-.22Z'))
    $context.DrawGeometry($white, $null, [System.Windows.Media.Geometry]::Parse('M19.25 16.5Q19.25 16 19.7 16.28l2.2 1.4q.52.32 0 .64l-2.2 1.4q-.45.28-.45-.22Z'))
    $context.Pop()

    $outline = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.ColorConverter]::ConvertFromString('#39272b'))
    $redTop = [System.Windows.Media.LinearGradientBrush]::new(
        [System.Windows.Media.ColorConverter]::ConvertFromString('#f47766'),
        [System.Windows.Media.ColorConverter]::ConvertFromString('#cc3540'), 90)
    $ballWhite = [System.Windows.Media.LinearGradientBrush]::new(
        [System.Windows.Media.Colors]::White,
        [System.Windows.Media.ColorConverter]::ConvertFromString('#dce6df'), 90)
    $border = [System.Windows.Media.Pen]::new($outline, 8)
    $centerBorder = [System.Windows.Media.Pen]::new($outline, 7)
    $ball = [System.Windows.Media.EllipseGeometry]::new([System.Windows.Point]::new(126, 126), 48, 48)
    $context.DrawGeometry($ballWhite, $border, $ball)
    $context.DrawGeometry($redTop, $null, [System.Windows.Media.Geometry]::Parse('M78 126a48 48 0 0 1 96 0Z'))
    $context.DrawLine($border, [System.Windows.Point]::new(78, 126), [System.Windows.Point]::new(174, 126))
    $center = [System.Windows.Media.EllipseGeometry]::new([System.Windows.Point]::new(126, 126), 15, 15)
    $context.DrawGeometry($ballWhite, $centerBorder, $center)
    $shine = [System.Windows.Media.Pen]::new([System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Colors]::White), 5)
    $shine.StartLineCap = 'Round'; $shine.EndLineCap = 'Round'
    $context.DrawGeometry($null, $shine, [System.Windows.Media.Geometry]::Parse('M91 96q17-15 38-13'))

    $context.Pop()
    $context.Close()

    $bitmap = [System.Windows.Media.Imaging.RenderTargetBitmap]::new($size, $size, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($visual)
    return $bitmap
}

function Get-PngBytes([System.Windows.Media.Imaging.BitmapSource]$bitmap) {
    $encoder = [System.Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [System.IO.MemoryStream]::new()
    $encoder.Save($stream)
    $bytes = $stream.ToArray()
    $stream.Dispose()
    return ,$bytes
}

$pngBytes = Get-PngBytes (New-IconBitmap 512)
[System.IO.File]::WriteAllBytes($pngPath, $pngBytes)

$sizes = @(16, 24, 32, 48, 64, 128, 256)
$images = @($sizes | ForEach-Object { Get-PngBytes (New-IconBitmap $_) })
$stream = [System.IO.MemoryStream]::new()
$writer = [System.IO.BinaryWriter]::new($stream)
$writer.Write([UInt16]0); $writer.Write([UInt16]1); $writer.Write([UInt16]$sizes.Count)
$offset = 6 + (16 * $sizes.Count)
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $dimension = if ($sizes[$i] -eq 256) { [byte]0 } else { [byte]$sizes[$i] }
    $writer.Write($dimension); $writer.Write($dimension); $writer.Write([byte]0); $writer.Write([byte]0)
    $writer.Write([UInt16]1); $writer.Write([UInt16]32)
    $writer.Write([UInt32]$images[$i].Length); $writer.Write([UInt32]$offset)
    $offset += $images[$i].Length
}
foreach ($image in $images) { $writer.Write([byte[]]$image) }
$writer.Flush()
[System.IO.File]::WriteAllBytes($icoPath, $stream.ToArray())
$writer.Dispose(); $stream.Dispose()
Write-Output "Wrote $pngPath and $icoPath"
