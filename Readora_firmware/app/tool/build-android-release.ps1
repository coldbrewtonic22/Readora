param([string]$FirebaseConfig, [switch]$UseExistingReleaseKey, [string]$OutputApk, [switch]$FirebaseOnly, [switch]$PromptForSigningPassword)

$ErrorActionPreference = 'Stop'
$app = Split-Path -Parent $PSScriptRoot
$tools = Join-Path $env:LOCALAPPDATA 'ReadoraTools'
if ($FirebaseOnly -and (!$FirebaseConfig -or !$OutputApk)) {
  throw 'Set FirebaseConfig and a separate OutputApk for a Firebase-only test.'
}
if ($PromptForSigningPassword -and !$UseExistingReleaseKey) {
  throw 'The interactive signing prompt requires the team key.'
}
if ($UseExistingReleaseKey -and !$FirebaseConfig) {
  throw 'The team key requires an explicit Firebase release configuration.'
}
if ($FirebaseConfig) {
  if (!$UseExistingReleaseKey) { throw 'A Firebase release requires the team signing key.' }
  $FirebaseConfig = (Resolve-Path -LiteralPath $FirebaseConfig).Path
  $settings = Get-Content -LiteralPath $FirebaseConfig -Raw | ConvertFrom-Json
  foreach ($name in @('READORA_FIREBASE_API_KEY','READORA_FIREBASE_APP_ID','READORA_FIREBASE_PROJECT_ID','READORA_FIREBASE_SENDER_ID','READORA_GOOGLE_CLIENT_ID','READORA_RELEASE_SHA1')) {
    if (!$settings.$name) { throw "Missing Firebase setting: $name" }
  }
  if ($settings.READORA_FIREBASE_EMULATOR -ne $false -or $settings.READORA_DEMO -ne $false -or
      $settings.READORA_FIREBASE_PROJECT_ID.StartsWith('demo-') -or
      $settings.READORA_RELEASE_SHA1 -notmatch '^[0-9a-fA-F]{40}$') {
    throw 'The team release requires a real Firebase project, explicit production flags and a registered certificate.'
  }
  $gateway = $null
  if ($FirebaseOnly -and $settings.READORA_IOT_GATEWAY_URL) {
    throw 'Use a Firebase-only configuration with no gateway URL.'
  }
  if (!$FirebaseOnly -and (![Uri]::TryCreate($settings.READORA_IOT_GATEWAY_URL, [UriKind]::Absolute, [ref]$gateway) -or
      $gateway.Scheme -ne 'https' -or $gateway.IsLoopback -or
      $gateway.UserInfo -or $gateway.Query -or $gateway.Fragment)) {
    throw 'The team release requires a valid HTTPS gateway URL.'
  }
}
if (!$env:JAVA_HOME) { $env:JAVA_HOME = 'D:/Android/Android Main/jbr' }
if (!$env:ANDROID_HOME) { $env:ANDROID_HOME = 'D:/Android/SDK' }
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:Path = "$env:JAVA_HOME/bin;$env:Path"
$env:PUB_CACHE = Join-Path $tools 'pub-cache'
$env:GRADLE_USER_HOME = Join-Path $tools 'gradle'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$flutter = Join-Path $tools 'flutter/bin/flutter.bat'
$envKeys = @('READORA_KEYSTORE', 'READORA_KEYSTORE_PASSWORD', 'READORA_KEY_ALIAS', 'READORA_KEY_PASSWORD')
$before = @{}
foreach ($key in $envKeys) { $before[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }

Push-Location $app
try {
  $review = 'build/five-deliverables'
  New-Item -ItemType Directory -Force $review | Out-Null
  if (!$UseExistingReleaseKey) {
    $local = Join-Path $tools 'signing'
    New-Item -ItemType Directory -Force $local | Out-Null
    $store = Join-Path $local 'readora-qa-release.p12'
    $secretPath = Join-Path $local 'readora-qa-password.dpapi'
    if ((Test-Path -LiteralPath $store) -xor (Test-Path -LiteralPath $secretPath)) {
      throw 'Incomplete local QA signing pair. Recover the existing pair before building.'
    }
    $env:READORA_KEYSTORE = $store
    $env:READORA_KEY_ALIAS = 'readora-qa'
    if (Test-Path -LiteralPath $store) {
      $protected = (Get-Content -LiteralPath $secretPath -Raw).Trim() | ConvertTo-SecureString
      $env:READORA_KEYSTORE_PASSWORD = [System.Net.NetworkCredential]::new('', $protected).Password
    } else {
      $random = [Security.Cryptography.RandomNumberGenerator]::Create()
      $buffer = [byte[]]::new(36)
      try { $random.GetBytes($buffer) } finally { $random.Dispose() }
      $env:READORA_KEYSTORE_PASSWORD = [Convert]::ToBase64String($buffer)
      $protected = ConvertTo-SecureString $env:READORA_KEYSTORE_PASSWORD -AsPlainText -Force
      $protected | ConvertFrom-SecureString | Set-Content -LiteralPath $secretPath -NoNewline
      $ErrorActionPreference='Continue'
      & (Join-Path $env:JAVA_HOME 'bin/keytool.exe') -genkeypair -alias $env:READORA_KEY_ALIAS -keyalg RSA -keysize 3072 -validity 3650 -storetype PKCS12 -keystore $store -dname 'CN=Readora QA, O=Readora' -storepass:env READORA_KEYSTORE_PASSWORD *> "$review/keytool.log"
      $result = $LASTEXITCODE
      $ErrorActionPreference='Stop'
      if ($result) { throw 'Could not generate the QA signing key. See keytool.log.' }
    }
    $env:READORA_KEY_PASSWORD = $env:READORA_KEYSTORE_PASSWORD
  }

  if ($PromptForSigningPassword) {
    $env:READORA_KEYSTORE = Join-Path $env:LOCALAPPDATA 'ReadoraSigning/readora-release.p12'
    if (!(Test-Path -LiteralPath $env:READORA_KEYSTORE -PathType Leaf)) {
      throw 'The Readora team keystore was not found.'
    }
    $env:READORA_KEY_ALIAS = 'readora-release'
    $password = Read-Host 'Nhap mat khau moi cua khoa ky Readora' -AsSecureString
    try {
      $env:READORA_KEYSTORE_PASSWORD = [Net.NetworkCredential]::new('', $password).Password
      $env:READORA_KEY_PASSWORD = $env:READORA_KEYSTORE_PASSWORD
    } finally {
      $password.Dispose()
    }
    Write-Host 'Dang build APK Readora...'
  }

  $define = if ($FirebaseConfig) { "--dart-define-from-file=$FirebaseConfig" } else { '--dart-define=READORA_DEMO=true' }
  $ErrorActionPreference='Continue'
  & $flutter --no-version-check build apk --release --no-pub --target-platform android-arm64 $define *> "$review/release.log"
  if ($LASTEXITCODE) { Get-Content "$review/release.log" -Tail 30; throw 'Flutter release failed.' }
  $ErrorActionPreference='Stop'
  $out = if ($OutputApk) { $OutputApk } elseif ($FirebaseConfig) { 'build/readora-release.apk' } else { 'build/readora-five-qa-release.apk' }

  $signer = Get-ChildItem (Join-Path $env:ANDROID_HOME 'build-tools') -Directory |
    Sort-Object { try { [version]$_.Name } catch { [version]'0.0' } } -Descending |
    ForEach-Object { Join-Path $_.FullName 'apksigner.bat' } |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  $ErrorActionPreference='Continue'
  $built = 'build/app/outputs/flutter-apk/app-release.apk'
  & $signer verify --print-certs $built *> "$review/apksigner-release.log"
  if ($LASTEXITCODE) { throw 'APK signature verification failed.' }
  $certificates = Get-Content "$review/apksigner-release.log" |
    Select-String 'Signer #[0-9]+ certificate SHA-1 digest:\s*([0-9a-fA-F]{40})'
  if ($FirebaseConfig -and
      (@($certificates).Count -ne 1 -or
       $certificates.Matches[0].Groups[1].Value -ine $settings.READORA_RELEASE_SHA1)) {
    throw 'APK certificate does not match the SHA-1 registered for the Firebase Android client.'
  }
  $ErrorActionPreference='Stop'
  Copy-Item -LiteralPath $built -Destination $out -Force
  Get-Content "$review/apksigner-release.log" | Select-String 'Signer #1 certificate (DN|SHA-256|SHA-1)'
  Write-Output $out
} finally {
  foreach ($key in $envKeys) { [Environment]::SetEnvironmentVariable($key, $before[$key], 'Process') }
  Pop-Location
}
