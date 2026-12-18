# Generates the large sample books used by the phase 1 timing test.
# Output goes to tests/fixtures/ (git-ignored); the files are identical on every run.
# The script is pure ASCII so it reads the same in Windows PowerShell and PowerShell 7.
param(
  [string]$OutDir = (Join-Path $PSScriptRoot '..\tests\fixtures')
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path

$gbk = [System.Text.Encoding]::GetEncoding(936)
$utf8 = New-Object System.Text.UTF8Encoding($false)

# Pool of common characters: GB2312 rows 0xB0..0xCF decoded through the GBK code page.
$pool = New-Object System.Collections.Generic.List[char]
for ($row = 0xB0; $row -le 0xCF; $row++) {
  for ($col = 0xA1; $col -le 0xFE; $col++) {
    $pool.Add($gbk.GetString([byte[]]@($row, $col))[0])
  }
}
$comma = [char]0xFF0C
$stop = [char]0x3002
$chapA = [string][char]0x7B2C   # the character before the chapter number
$chapB = [string][char]0x7AE0   # the character after the chapter number

# A small deterministic generator; the .NET Random is not guaranteed stable across versions.
$script:seed = [uint64]12345
function Next-Rand([int]$Max) {
  $script:seed = ($script:seed * 1103515245 + 12345) % 2147483648
  return [int]($script:seed % $Max)
}

function New-Paragraph([int]$Chars) {
  $sb = New-Object System.Text.StringBuilder
  $n = 0
  while ($n -lt $Chars) {
    $clause = 6 + (Next-Rand 10)
    for ($i = 0; $i -lt $clause; $i++) { [void]$sb.Append($pool[(Next-Rand $pool.Count)]) }
    $n += $clause + 1
    if ((Next-Rand 3) -eq 0) { [void]$sb.Append($stop) } else { [void]$sb.Append($comma) }
  }
  $sb.Length = $sb.Length - 1
  [void]$sb.Append($stop)
  return $sb.ToString()
}

$paras = @()
foreach ($len in 120, 180, 240, 300, 150, 210) { $paras += New-Paragraph $len }

# 1. gbk-10mb.txt: about 5 million characters, GBK, CRLF, a chapter heading every 300 paragraphs.
$sb = New-Object System.Text.StringBuilder
$target = 5000000
$p = 0
$chapter = 0
while ($sb.Length -lt $target) {
  if ($p % 300 -eq 0) {
    $chapter++
    [void]$sb.Append($chapA + $chapter + $chapB + ' ' + $paras[$chapter % $paras.Count].Substring(0, 6) + "`r`n")
  }
  [void]$sb.Append('  ' + $paras[$p % $paras.Count] + "`r`n")
  $p++
}
[System.IO.File]::WriteAllBytes((Join-Path $OutDir 'gbk-10mb.txt'), $gbk.GetBytes($sb.ToString()))

# 2. one-line.txt: about 200 000 characters, UTF-8 without BOM, no line break at all.
$sb = New-Object System.Text.StringBuilder
$p = 0
while ($sb.Length -lt 200000) { [void]$sb.Append($paras[$p % $paras.Count]); $p++ }
[System.IO.File]::WriteAllBytes((Join-Path $OutDir 'one-line.txt'), $utf8.GetBytes($sb.ToString()))

# 3. utf8-nobom.txt: about 70 000 characters, UTF-8 without BOM, LF line endings.
$sb = New-Object System.Text.StringBuilder
$p = 0
while ($sb.Length -lt 70000) { [void]$sb.Append($paras[$p % $paras.Count] + "`n"); $p++ }
[System.IO.File]::WriteAllBytes((Join-Path $OutDir 'utf8-nobom.txt'), $utf8.GetBytes($sb.ToString()))

Get-ChildItem $OutDir -Filter *.txt | ForEach-Object { '{0}  {1} bytes' -f $_.Name, $_.Length }
