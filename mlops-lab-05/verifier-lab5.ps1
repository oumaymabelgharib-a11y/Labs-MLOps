$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$env:CHURN_PORT = '8002'
docker run -d --name churn-api-demo -p 127.0.0.1:8002:8000 churn-api:latest
if ($LASTEXITCODE) { throw 'Docker run' }
try {
    .\test-lab5.ps1
    docker exec churn-api-demo head logs/predictions.log
    if ($LASTEXITCODE) { throw 'Logs absents' }
} finally {
    docker stop churn-api-demo
    docker rm churn-api-demo
}
$file = 'logs/predictions.log'
$before = if (Test-Path $file) { @(Get-Content $file).Count } else { 0 }
docker compose up -d --wait
if ($LASTEXITCODE) { throw 'Compose indisponible' }
try {
    docker compose ps
    .\test-lab5.ps1
    docker compose logs --tail 10 churn-api
} finally { docker compose down }
$count = @(Get-Content $file).Count - $before
if ($count -lt 2) { throw 'Logs non persistants' }
"Predictions conservees apres compose down = $count"
