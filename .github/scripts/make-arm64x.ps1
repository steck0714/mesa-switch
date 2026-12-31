param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path $Root).Path
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
if (-not $vs) { throw 'no Visual Studio' }
$environment = cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" x64_arm64 >nul && set"
if ($LASTEXITCODE) { throw 'vcvarsall' }
foreach ($line in $environment) {
  $pair = $line -split '=', 2
  if ($pair.Count -eq 2 -and $pair[0]) { Set-Item "env:$($pair[0])" $pair[1] }
}
$work = Join-Path ([IO.Path]::GetTempPath()) 'arm64x'
New-Item -ItemType Directory -Force $work | Out-Null
Set-Content "$work\empty.cpp" ''
function Invoke-Tool([string]$Tool, [string[]]$Arguments) {
  $output = & $Tool @Arguments
  if ($LASTEXITCODE) { $output | Write-Host; throw "$Tool $Arguments" }
  $output
}
Invoke-Tool cl @('/nologo', '/c', "/Fo$work\empty_arm64.obj", "$work\empty.cpp") | Out-Null
Invoke-Tool cl @('/nologo', '/c', '/arm64EC', "/Fo$work\empty_x64.obj", "$work\empty.cpp") | Out-Null

$targets = @(Get-ChildItem $Root -Recurse -File -Filter *_a64.dll)
if (-not $targets) { throw "no *_a64.dll under $Root" }
foreach ($native in $targets) {
  $name = $native.BaseName -replace '_a64$', ''
  $defs = @{}
  foreach ($arch in 'a64', 'x64') {
    $dll = Join-Path $native.DirectoryName "${name}_$arch.dll"
    $exports = @(Invoke-Tool dumpbin @('/nologo', '/exports', $dll) | ForEach-Object {
        if ($_ -match '^\s+\d+\s+[0-9A-F]+\s+[0-9A-F]{8}\s+(\S+)') { $Matches[1] } })
    if (-not $exports) { throw "no exports in $dll" }
    $defs[$arch] = "$work\${name}_$arch.def"
    Set-Content $defs[$arch] (@('EXPORTS') + @($exports | ForEach-Object { "    $_ = ${name}_$arch.$_" }))
    $machine = if ($arch -eq 'a64') { 'arm64' } else { 'x64' }
    Invoke-Tool link @('/lib', '/nologo', "/machine:$machine", "/def:$($defs[$arch])", "/out:$work\${name}_$arch.lib") | Out-Null
  }
  $out = Join-Path $native.DirectoryName "$name.dll"
  Invoke-Tool link @('/dll', '/nologo', '/noentry', '/machine:arm64x', "/defArm64Native:$($defs.a64)", "/def:$($defs.x64)",
    "$work\empty_arm64.obj", "$work\empty_x64.obj", "/out:$out", "/implib:$work\$name.lib",
    "$work\${name}_a64.lib", "$work\${name}_x64.lib") | Out-Null
  Remove-Item "$($native.DirectoryName)\$name.exp", "$($native.DirectoryName)\$name.lib" -ErrorAction SilentlyContinue
  Write-Host "forwarder $out"
}

$probe = Join-Path $Root '..\probe'
New-Item -ItemType Directory -Force $probe | Out-Null
foreach ($target in @(@('arm64', 'x64_arm64'), @('x64', 'x64'), @('x86', 'x64_x86'))) {
  $source = Join-Path $PSScriptRoot 'load-probe.c'
  cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" $($target[1]) >nul && cl /nologo /W4 /WX /MT `"/Fo$work\probe-$($target[0]).obj`" `"/Fe$probe\load-$($target[0]).exe`" `"$source`""
  if ($LASTEXITCODE) { throw "load probe $($target[0])" }
}
