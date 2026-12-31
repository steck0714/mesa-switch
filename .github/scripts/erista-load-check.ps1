param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
Add-Type -Namespace Win32 -Name Loader -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern IntPtr LoadLibraryEx(string name, IntPtr file, uint flags);'
if ($env:PROCESSOR_ARCHITECTURE -ne 'ARM64') { throw "not an ARM64 process: $env:PROCESSOR_ARCHITECTURE" }
$failed = @()
$dlls = @(Get-ChildItem $Root -Recurse -Filter *.dll)
if (-not $dlls) { throw "no DLL under $Root" }
foreach ($dll in $dlls) {
  $handle = [Win32.Loader]::LoadLibraryEx($dll.FullName, [IntPtr]::Zero, 0x1100)
  $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
  $name = $dll.FullName.Substring((Resolve-Path $Root).Path.Length + 1)
  if ($handle -eq [IntPtr]::Zero) { Write-Host "FAIL $name (error $code)"; $failed += $name } else { Write-Host "ok   $name" }
}
if ($failed) { throw "these DLLs do not load: $($failed -join ', ')" }
