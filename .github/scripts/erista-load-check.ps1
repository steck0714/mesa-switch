param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$Probe)
$ErrorActionPreference = 'Stop'
if ($env:PROCESSOR_ARCHITECTURE -ne 'ARM64') { throw "not an ARM64 process: $env:PROCESSOR_ARCHITECTURE" }
$Root = (Resolve-Path $Root).Path
$dlls = @(Get-ChildItem $Root -Recurse -Filter *.dll)
if (-not $dlls) { throw "no DLL under $Root" }
$groups = @{ arm64 = @(); x64 = @(); x86 = @() }
foreach ($dll in $dlls) {
  if ($dll.BaseName.EndsWith('_x64')) { $groups.x64 += $dll.FullName }
  elseif ($dll.BaseName.EndsWith('_x86')) { $groups.x86 += $dll.FullName }
  else {
    $groups.arm64 += $dll.FullName
    if (Test-Path (Join-Path $dll.DirectoryName "$($dll.BaseName)_a64.dll")) { $groups.x64 += $dll.FullName }
  }
}
$failed = @()
foreach ($arch in $groups.Keys) {
  if (-not $groups[$arch]) { throw "nothing to load for $arch" }
  Write-Host "== $arch process"
  & (Join-Path $Probe "load-$arch.exe") @($groups[$arch])
  if ($LASTEXITCODE) { $failed += $arch }
}
if ($failed) { throw "DLLs do not load in these processes: $($failed -join ', ')" }
