# OPrep का signed AAB (Windows PC पर)। चलाने से पहले:
#  1) Flutter और Android SDK लगे हों (flutter doctor साफ़)
#  2) app\android\key.properties बनी हो (storeFile, storePassword, keyAlias, keyPassword) — यह फ़ाइल कभी GitHub/Chat में न जाए
#  3) app\android\app\google-services.json (oprep flavor) रखी हो
# उपयोग:  powershell -File tools\release\build_aab.ps1 [-Flavor oprep]
param([string]$Flavor = 'oprep')
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\..\..\app"
if (-not (Test-Path 'android\key.properties')) { throw 'android\key.properties नहीं मिली — signing key के बिना बिल्ड नहीं' }
flutter pub get
flutter analyze
flutter build appbundle --release --flavor $Flavor
$aab = "build\app\outputs\bundle\${Flavor}Release\app-$Flavor-release.aab"
if (-not (Test-Path $aab)) { throw "AAB नहीं बनी: $aab" }
Get-Item $aab | Select-Object FullName, Length
Get-FileHash $aab -Algorithm SHA256
Write-Host 'अब Play Console > Testing > Closed testing > Create release में यह AAB चढ़ाएँ।'
