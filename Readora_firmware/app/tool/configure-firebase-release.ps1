param(
  [Parameter(Mandatory)][string]$GoogleServicesFile,
  [Parameter(Mandatory)][string]$ProjectId,
  [string]$GatewayUrl, [switch]$FirebaseOnly,
  [Parameter(Mandatory)][string]$SigningSha1,
  [string]$OutputPath = "$PSScriptRoot/../env/firebase.release.json"
)

$ErrorActionPreference = 'Stop'
$source = Get-Content -LiteralPath $GoogleServicesFile -Raw | ConvertFrom-Json
if ($ProjectId -notmatch '^[a-z][a-z0-9-]{4,28}[a-z0-9]$' -or
    $ProjectId.StartsWith('demo-') -or $source.project_info.project_id -cne $ProjectId) {
  throw 'Firebase SDK export does not match the intended team project.'
}
$gateway = $null
if ($FirebaseOnly -and $GatewayUrl) { throw 'Leave GatewayUrl empty for a Firebase-only test.' }
if (!$FirebaseOnly -and (![Uri]::TryCreate($GatewayUrl, [UriKind]::Absolute, [ref]$gateway) -or
    $gateway.Scheme -ne 'https' -or $gateway.IsLoopback -or
    $gateway.UserInfo -or $gateway.Query -or $gateway.Fragment)) {
  throw 'Enter the HTTPS URL of the Readora IoT gateway.'
}
$sha = ($SigningSha1 -replace '[:\s]', '').ToUpperInvariant()
if ($sha -notmatch '^[0-9A-F]{40}$') { throw 'Enter the 40-digit SHA-1 of the team certificate.' }

$android = @($source.client | Where-Object {
  $_.client_info.android_client_info.package_name -ceq 'com.readora.app'
})
if ($android.Count -ne 1) { throw 'Export exactly one Android entry for com.readora.app.' }
$entry = $android[0]
$sender = [string]$source.project_info.project_number
$appId = [string]$entry.client_info.mobilesdk_app_id
$api = [string]($entry.api_key | Select-Object -First 1).current_key
if ($sender -notmatch '^\d+$' -or $appId -notmatch "^1:${sender}:android:[0-9a-f]+$" -or !$api) {
  throw 'Firebase SDK export is missing valid Android SDK options.'
}

$androidOauth = @($entry.oauth_client | Where-Object {
  $_.client_type -eq 1 -and $_.android_info.package_name -ceq 'com.readora.app' -and
    (($_.android_info.certificate_hash -replace '[:\s]', '').ToUpperInvariant()) -eq $sha
})
if ($androidOauth.Count -eq 0) {
  throw 'The team SHA-1 is absent from the export. Register the certificate, enable Google Auth, and export again.'
}
$webClients = @($entry.oauth_client | Where-Object {
  $_.client_type -eq 3 -and $_.client_id -match '^\d+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$'
})
if ($webClients.Count -ne 1) { throw 'The Android export must identify one Google Web OAuth client.' }

$config = [ordered]@{
  READORA_DEMO = $false
  READORA_FIREBASE_EMULATOR = $false
  READORA_FIREBASE_PROJECT_ID = $ProjectId
  READORA_FIREBASE_SENDER_ID = $sender
  READORA_FIREBASE_APP_ID = $appId
  READORA_FIREBASE_API_KEY = $api
  READORA_GOOGLE_CLIENT_ID = [string]$webClients[0].client_id
  READORA_IOT_GATEWAY_URL = if ($gateway) { $gateway.AbsoluteUri.TrimEnd('/') } else { '' }
  READORA_RELEASE_SHA1 = $sha
}
if (Test-Path -LiteralPath $OutputPath) {
  throw 'Output already exists. Use a new path, then replace the local configuration after reviewing it.'
}
$json = $config | ConvertTo-Json
$destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
[IO.File]::WriteAllText($destination, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
Write-Output "Release SDK configuration created for $ProjectId."