param(
  [Parameter(Mandatory)][string]$ProjectId,
  [string]$EmulatorHost,
  [switch]$Apply
)

$ErrorActionPreference = 'Stop'
if ($ProjectId -notmatch '^[a-z][a-z0-9-]+$') { throw 'Invalid project ID.' }
if ($EmulatorHost) {
  if ($EmulatorHost -notmatch '^(localhost|127\.0\.0\.1):\d+$' -or
      !$ProjectId.StartsWith('demo-')) { throw 'Use a local emulator and a demo project.' }
  $origin = "http://$EmulatorHost"
  $token = 'owner'
} else {
  $origin = 'https://firestore.googleapis.com'
  $token = (& gcloud auth application-default print-access-token)
  if ($LASTEXITCODE -ne 0 -or !$token) { throw 'Application Default Credentials are required.' }
}
$api = "$origin/v1/projects/$ProjectId/databases/(default)/documents"
$headers = @{ Authorization = "Bearer $token" }

function Send-Json($Url, $Payload) {
  $json = $Payload | ConvertTo-Json -Compress -Depth 20
  Invoke-RestMethod -Uri $Url -Method Post -ContentType 'application/json' -Headers $headers -Body $json
}

function Count-Documents($Parent, $Collection, [switch]$Finished) {
  $query = @{ from = @(@{ collectionId = $Collection }) }
  if ($Finished) {
    $query.where = @{ fieldFilter = @{
      field = @{ fieldPath = 'status' }; op = 'EQUAL'; value = @{ stringValue = 'finished' }
    }}
  }
  $response = Send-Json ($Parent + ':runAggregationQuery') @{
    structuredAggregationQuery = @{
      structuredQuery = $query
      aggregations = @(@{ alias = 'documents'; count = @{} })
    }
  }
  $count = @($response | ForEach-Object { $_.result.aggregateFields.documents.integerValue } |
    Where-Object { $null -ne $_ })
  if ($count.Count -ne 1) { throw 'Firestore did not return a single count.' }
  [long]$count[0]
}

$checked = 0
$changes = 0
$pageToken = ''
do {
  $page = Invoke-RestMethod "$api/users?pageSize=100&pageToken=$([Uri]::EscapeDataString($pageToken))" -Headers $headers
  foreach ($listed in $page.documents) {
    $accountUri = "$origin/v1/$($listed.name)"
    $checked++
    for ($attempt = 1; $attempt -le 4; $attempt++) {
      $account = Invoke-RestMethod $accountUri -Headers $headers
      $existing = $account.fields.stats.mapValue.fields
      $updated = @{
        totalBooks = Count-Documents $accountUri 'books'
        finishedBooks = Count-Documents $accountUri 'books' -Finished
        entryCount = Count-Documents $accountUri 'entries'
      }
      $changed = @($updated.Keys | Where-Object { [long]$existing.$_.integerValue -ne $updated[$_] })
      if ($changed.Count -eq 0) { break }
      if (!$Apply) {
        $changes++
        break
      }
      $fields = @{}
      foreach ($key in $changed) {
        $fields[$key] = @{ integerValue = [string]$updated[$key] }
      }
      try {
        Send-Json ($api + ':commit') @{ writes = @(@{
          update = @{ name = $account.name; fields = @{ stats = @{ mapValue = @{ fields = $fields } } } }
          updateMask = @{ fieldPaths = @($changed | ForEach-Object { "stats.$_" }) }
          currentDocument = @{ updateTime = $account.updateTime }
        }) } | Out-Null
        $changes++
        break
      } catch {
        $status = [int]$_.Exception.Response.StatusCode
        if ($status -notin 409,412 -and $_.ErrorDetails.Message -notmatch 'FAILED_PRECONDITION|ABORTED') { throw }
        if ($attempt -eq 4) { throw }
      }
    }
  }
  $pageToken = [string]$page.nextPageToken
} while ($pageToken)
[pscustomobject]@{ AccountsChecked = $checked; AccountsChanged = $changes; Applied = $Apply.IsPresent }
