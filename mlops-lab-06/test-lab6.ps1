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
$pods = kubectl --context minikube -n churn-mlops-lab6 get pods -l app=churn-api -o name
if ($LASTEXITCODE -or @($pods).Count -ne 2) { throw 'Two replicas required' }
foreach ($pod in $pods) {
    Write-Output $pod
    kubectl --context minikube -n churn-mlops-lab6 exec $pod -- python -c "import sys, sklearn, pandas, numpy, joblib; print(sys.version.split()[0],sys.prefix); assert sys.version_info[:2]==(3,12) and sys.prefix!=sys.base_prefix; v=(sklearn.__version__,pandas.__version__,numpy.__version__,joblib.__version__); print('sklearn pandas numpy joblib',v); assert v==('1.7.2','2.2.3','2.1.3','1.4.2')"
    if ($LASTEXITCODE) { throw 'Version mismatch' }
    kubectl --context minikube -n churn-mlops-lab6 exec $pod -- printenv MODEL_NAME LOG_LEVEL
    if ($LASTEXITCODE) { throw 'Missing configuration' }
    $model = kubectl --context minikube -n churn-mlops-lab6 exec $pod -- cat registry/current_model.txt
    if ($model -ne $result.current_model) { throw 'Model mismatch' }
    Write-Output $model
    kubectl --context minikube -n churn-mlops-lab6 exec $pod -- wc -l logs/predictions.log
    if ($LASTEXITCODE) { throw 'Missing logs' }
}
