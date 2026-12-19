param([int]$Port = 8002)
$ErrorActionPreference = 'Stop'
$url = "http://127.0.0.1:$Port"
$health = $null
foreach ($attempt in 1..30) {
    try {
        $health = Invoke-RestMethod "$url/health" -TimeoutSec 3
        break
    } catch { Start-Sleep -Seconds 1 }
}
if ($health.status -ne 'ok') { throw "API indisponible : $($health.detail)" }
$health
foreach ($complaints in 0, 5) {
    $body = @{
        tenure_months = 12
        num_complaints = $complaints
        avg_session_minutes = 23.5
        plan_type = 'basic'
        region = 'EU'
    } | ConvertTo-Json
    $result = Invoke-RestMethod "$url/predict" -Method Post -ContentType 'application/json' -Body $body
    if ($result.model_version -ne $health.current_model -or
        $result.prediction -notin 0,1 -or $null -eq $result.probability -or
        $result.probability -lt 0 -or $result.probability -gt 1) {
        throw 'Prediction invalide'
    }
    $result | ConvertTo-Json -Compress
}
