# Doi sheet RGBA sang anh 8-bit + bang mau. Chay tu bat ky dau:
#   powershell -ExecutionPolicy Bypass -File tools/sprite_palette/convert.ps1 -Job tools/sprite_palette/jobs/npc.json
# Chay xong thi: godot --headless --path . --import
# roi kiem tra: godot --headless --path . -s res://scripts/tests/palette_sheet_check.gd -- <layout.json>
# Sheet qua $MaxSide diem thi tu xep lai luoi, khong vua nua thi tach hai anh ("split" trong job: khung dau cua anh thu hai).
param([Parameter(Mandatory = $true)][string[]]$Job, [int]$Threads = 4, [int]$MaxSide = 4096, [string]$Root)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Join-Path $PSScriptRoot '..\..' }    # PowerShell 5.1 chua co $PSScriptRoot luc doc gia tri mac dinh
$Root = (Resolve-Path $Root).Path
Add-Type -Path (Join-Path $PSScriptRoot 'PaletteSheet.cs') -ReferencedAssemblies System.Drawing, System.Core
[PaletteSheet]::MaxSide = $MaxSide
function ConvertTo-DiskPath([string]$res) { Join-Path $Root ($res -replace '^res://', '' -replace '/', '\') }

# Mot file job chua mot viec hoac mot mang nhieu viec (moi viec mot bang mau rieng).
foreach ($file in $Job) { foreach ($j in (Get-Content -Raw -Encoding UTF8 $file | ConvertFrom-Json)) {
    $list = @(foreach ($s in $j.sheets) {
        $x = New-Object SheetJob
        $x.Src = ConvertTo-DiskPath $s.src; $x.SrcRes = $s.src; $x.Dst = ConvertTo-DiskPath $s.dst
        $x.Cell = $s.cell; $x.Row = $s.row; $x.Crop = $s.crop; $x.Split = [int]$s.split
        $x
    })
    $t = [Diagnostics.Stopwatch]::StartNew()
    try { $msg = [PaletteSheet]::Convert([SheetJob[]]$list, (ConvertTo-DiskPath $j.palette), $j.palette, (ConvertTo-DiskPath $j.layout), $j.rows, $Threads) }
    catch { throw $_.Exception.GetBaseException().Message }    # loi trong luong song song bi goi trong AggregateException
    # "cuts": cat nguyen mau mot vung cua sheet ra anh RGBA rieng (cho hieu ung doc diem anh truc tiep).
    foreach ($c in $j.cuts) {
        $bmp = New-Object Drawing.Bitmap (ConvertTo-DiskPath $c.src)
        $r = New-Object Drawing.Rectangle $c.rect[0], $c.rect[1], $c.rect[2], $c.rect[3]
        $part = $bmp.Clone($r, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $part.Save((ConvertTo-DiskPath $c.dst), [Drawing.Imaging.ImageFormat]::Png)
        $part.Dispose(); $bmp.Dispose()
    }
    '{0} {1}: {2} ({3:n1}s)' -f (Split-Path $file -Leaf), ($j.layout -split '/')[-3], $msg, $t.Elapsed.TotalSeconds
} }
