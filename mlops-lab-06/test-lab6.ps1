param([string]$BaseUrl = "http://127.0.0.1:30081")
$ErrorActionPreference = "Stop"
foreach ($path in "startup", "health", "ready") {
    $result = Invoke-RestMethod "$BaseUrl/$path" -TimeoutSec 20
    $expected = if ($path -eq "ready") { "ready" } else { "ok" }
    if ($result.status -ne $expected -or !$result.current_model) {
        throw "Invalid response from /$path"
    }
    Write-Output "$path $($result.status) $($result.current_model)"
}
$body = @{
    tenure_months = 48
    num_complaints = 0
    avg_session_minutes = 60
    plan_type = "premium"
    region = "EU"
    request_id = "req-safe"
}
foreach ($n in 0,1,3) {
    $body.num_complaints = $n
    if ($n) { $body.request_id = "req-$n" }
    $r = Invoke-RestMethod "$BaseUrl/predict" -Method Post -ContentType "application/json" -Body ($body | ConvertTo-Json) -TimeoutSec 20
    if ($r.request_id -ne $body.request_id -or $r.model_version -ne $result.current_model -or $r.prediction -notin 0,1 -or $null -eq $r.probability -or $r.probability -lt 0 -or $r.probability -gt 1) {
        throw "Invalid prediction"
    }
    Write-Output "$($r.request_id) prediction=$($r.prediction) probability=$($r.probability)"
}
kubectl --context minikube -n churn-mlops-lab6 exec deploy/churn-api -- python src/monitor_drift.py
if ($LASTEXITCODE) { throw "Drift check failed" }
