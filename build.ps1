# Builds FastTrackPanel.exe (Visual Basic 6), the installer (NSIS 3) and the release files in dist\.
#   powershell -NoProfile -File build.ps1            exe only
#   powershell -NoProfile -File build.ps1 -Release   exe, dist\FastTrackPanel-Setup.exe, dist\FastTrackPanel-portable.zip, dist\SHA256SUMS.txt
param([switch]$Release, [string]$VB6 = '', [string]$MakeNsis = '')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $VB6) {
  $VB6 = @("${env:ProgramFiles(x86)}\Microsoft Visual Studio\VB98\VB6.EXE", 'D:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE',
           'C:\Program Files\Microsoft Visual Studio\VB98\VB6.EXE') | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $VB6) { throw 'VB6.EXE not found: pass -VB6 <path>' }
$vbp = Get-Content (Join-Path $here 'FastTrackPanel.vbp')
$version = '{0}.{1}.{2}' -f (($vbp | Where-Object { $_ -match '^MajorVer=' }) -replace '\D'), (($vbp | Where-Object { $_ -match '^MinorVer=' }) -replace '\D'), (($vbp | Where-Object { $_ -match '^RevisionVer=' }) -replace '\D')
$log = Join-Path $here 'build.log'
Remove-Item $log, (Join-Path $here 'FastTrackPanel.exe') -ErrorAction SilentlyContinue
$p = Start-Process $VB6 -ArgumentList '/make', "`"$here\FastTrackPanel.vbp`"", '/outdir', "`"$here`"", '/out', "`"$log`"" -PassThru -WindowStyle Hidden
if (-not $p.WaitForExit(180000)) { $p.Kill(); throw 'VB6 did not finish in 3 minutes' }
Get-Content $log
if (-not (Test-Path (Join-Path $here 'FastTrackPanel.exe'))) { throw 'build failed' }
"built FastTrackPanel.exe $version"
& (Join-Path $here 'tools\set-exe-icon.ps1') -Exe (Join-Path $here 'FastTrackPanel.exe')
if (-not $Release) { return }

if (-not $MakeNsis) { $MakeNsis = @("${env:ProgramFiles(x86)}\NSIS\makensis.exe", "$env:ProgramFiles\NSIS\makensis.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if (-not $MakeNsis) { throw 'makensis.exe not found: pass -MakeNsis <path>' }
$dist = Join-Path $here 'dist'
Remove-Item $dist -Recurse -ErrorAction SilentlyContinue; New-Item -ItemType Directory $dist | Out-Null
& $MakeNsis /V2 "/DVERSION=$version" (Join-Path $here 'installer\FastTrackPanel.nsi')
if ($LASTEXITCODE -ne 0) { throw 'makensis failed' }
$zipDir = Join-Path $dist 'FastTrackPanel'
New-Item -ItemType Directory $zipDir | Out-Null
'FastTrackPanel.exe', 'FastTrackPanel.ico', 'README.md', 'README.pt-BR.md', 'LICENSE', 'FastTrackPanel.ini.example' | ForEach-Object { Copy-Item (Join-Path $here $_) $zipDir }
Compress-Archive -Path $zipDir -DestinationPath (Join-Path $dist 'FastTrackPanel-portable.zip')
Remove-Item $zipDir -Recurse
Get-ChildItem $dist -File | ForEach-Object { '{0}  {1}' -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.Name } | Set-Content (Join-Path $dist 'SHA256SUMS.txt') -Encoding ascii
Get-ChildItem $dist | ForEach-Object { '{0,10:N0}  {1}' -f $_.Length, $_.Name }
