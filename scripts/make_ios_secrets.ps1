param(
    [string]$P12Password = "JobsInKL#2026iOS"
)

$ErrorActionPreference = "Stop"
$openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
if (-not (Test-Path $openssl)) {
    throw "OpenSSL not found at $openssl"
}

$dir = Join-Path $PSScriptRoot "..\ios_signing"
$keyPath = Join-Path $dir "apple_distribution.key"
$cerPath = Join-Path $dir "distribution.cer"
$pemPath = Join-Path $dir "distribution.pem"
$existingP12 = Get-ChildItem $dir -Filter "*.p12" | Select-Object -First 1
$p12Path = if ($existingP12) { $existingP12.FullName } else { Join-Path $dir "distribution.p12" }
$provPath = Get-ChildItem $dir -Filter "*.mobileprovision" | Select-Object -First 1
$p8Path = Get-ChildItem $dir -Filter "*.p8" | Select-Object -First 1

if (-not $existingP12) {
    if (-not (Test-Path $keyPath)) { throw "Missing $keyPath" }
    if (-not (Test-Path $cerPath)) {
        throw "Missing $cerPath — Download the Apple Distribution certificate (.cer) and save it as ios_signing\distribution.cer (or put your existing .p12 in ios_signing\)"
    }
    & $openssl x509 -in $cerPath -inform DER -out $pemPath -outform PEM
    & $openssl pkcs12 -export -out $p12Path -inkey $keyPath -in $pemPath -passout "pass:$P12Password"
}
if (-not $provPath) {
    throw "Missing .mobileprovision in ios_signing\ — Download your App Store provisioning profile into ios_signing\"
}
if (-not $p8Path) {
    throw "Missing .p8 API key in ios_signing\ — Download your App Store Connect API key (.p8) into ios_signing\"
}

$p12Base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($p12Path))
$provBase64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($provPath.FullName))
$p8Base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($p8Path.FullName))

$outFile = Join-Path $dir "GITHUB_SECRETS.txt"
@"
Add these 6 Repository Secrets in GitHub:
https://github.com/Utsavthesiya146/jobsinkl/settings/secrets/actions

1) APPLE_DIST_CERT_BASE64
$p12Base64

2) APPLE_DIST_CERT_PASSWORD
$P12Password

3) APPLE_PROVISIONING_PROFILE_BASE64
$provBase64

4) APP_STORE_CONNECT_API_KEY_ID
(Paste your 10-character Key ID from App Store Connect)

5) APP_STORE_CONNECT_API_ISSUER_ID
(Paste your Issuer ID UUID from App Store Connect)

6) APP_STORE_CONNECT_API_KEY_BASE64
$p8Base64
"@ | Set-Content -Path $outFile -Encoding UTF8

Write-Host "DONE! Secrets saved to $outFile"

