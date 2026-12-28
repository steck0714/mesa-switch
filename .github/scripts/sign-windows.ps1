# Sign every Windows driver package under -Root with ONE test certificate (the same one for all packages),
# make the catalogs with Inf2Cat, sign them, verify, and export the .cer as <Root>\SwitchWOA-Test.cer.
# Certificate: PFX_B64 / PFX_PASS (the W4T secrets SWOA_PFX_BASE64 / SWOA_PFX_PASSWORD give the same
# certificate as the W4T drivers); without them one new certificate is made for this run.
# Needs signtool and Inf2Cat from the Windows SDK / WDK. Usage: sign-windows.ps1 -Root <dir>
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path $Root).Path

$bin = "${env:ProgramFiles(x86)}\Windows Kits\10\bin"
$v = Get-ChildItem $bin -Directory |
    Where-Object { $_.Name -match '^10\.' -and (Test-Path "$($_.FullName)\x64\signtool.exe") -and (Test-Path "$($_.FullName)\x86\Inf2Cat.exe") } |
    Sort-Object { [version]$_.Name } | Select-Object -Last 1
if (-not $v) { throw 'No SDK bin folder with signtool.exe and Inf2Cat.exe' }
$signtool = "$($v.FullName)\x64\signtool.exe"
$inf2cat = "$($v.FullName)\x86\Inf2Cat.exe"

if ($env:PFX_B64) {
    $pfx = Join-Path ([IO.Path]::GetTempPath()) 'swoa-sign.pfx'
    [IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:PFX_B64))
    $cert = Import-PfxCertificate -FilePath $pfx -CertStoreLocation Cert:\CurrentUser\My -Password (ConvertTo-SecureString $env:PFX_PASS -AsPlainText -Force)
    Remove-Item $pfx
} else {
    Write-Host '::warning::no SWOA_PFX_BASE64 secret: signing with a new certificate that differs from other builds'
    $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject 'CN=SwitchWOA Test Driver Signing' -CertStoreLocation Cert:\CurrentUser\My -KeyAlgorithm RSA -KeyLength 2048 -HashAlgorithm SHA256 -NotAfter (Get-Date).AddYears(5)
}

function Invoke-Sign([string]$Path) {
    & $signtool sign /q /fd sha256 /sha1 $cert.Thumbprint /s My $Path
    if ($LASTEXITCODE) { throw "signtool $Path" }
}

# 1. every image first: the catalogs hash the signed files
$images = @(Get-ChildItem $Root -Recurse -File | Where-Object { $_.Extension -in '.sys', '.dll', '.exe' })
foreach ($f in $images) { Invoke-Sign $f.FullName }

# 2. one catalog per folder that holds an INF
$packages = @(Get-ChildItem $Root -Recurse -File -Filter *.inf | ForEach-Object { $_.DirectoryName } | Sort-Object -Unique)
if (-not $packages) { throw "No driver package (.inf) under $Root" }
foreach ($dir in $packages) {
    $out = & $inf2cat "/driver:$dir" /os:10_VB_ARM64 /uselocaltime
    if ($LASTEXITCODE) { $out | Write-Host; throw "Inf2Cat $dir" }
    Get-ChildItem $dir -File -Filter *.cat | ForEach-Object { Invoke-Sign $_.FullName }
}

# 3. every signature must carry this certificate
$signed = $images + @(Get-ChildItem $Root -Recurse -File -Filter *.cat)
foreach ($f in $signed) {
    $s = Get-AuthenticodeSignature $f.FullName
    if (-not $s.SignerCertificate -or $s.SignerCertificate.Thumbprint -ne $cert.Thumbprint) { throw "not signed with the build certificate: $($f.FullName)" }
}
Export-Certificate -Cert $cert -FilePath (Join-Path $Root 'SwitchWOA-Test.cer') | Out-Null
Write-Host "signed $($signed.Count) files, $($packages.Count) packages, certificate $($cert.Thumbprint)"
