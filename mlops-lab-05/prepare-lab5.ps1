$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
docker build --target base -t churn-base:lab5 .
if ($LASTEXITCODE) { throw 'Image de base indisponible' }
docker run --rm -v "${PWD}:/app" churn-base:lab5 sh -ec 'python src/generate_data.py && python src/prepare_data.py && python src/train.py && python src/evaluate.py && python src/register.py --gate-f1 0.60'
if ($LASTEXITCODE) { throw 'Entrainement ou validation en echec' }
$model = (Get-Content registry/current_model.txt -Raw).Trim()
if (!(Test-Path "models/$model")) { throw 'Modele actif introuvable' }
docker build -t churn-api:latest .
if ($LASTEXITCODE) { throw 'Construction API en echec' }
docker image inspect churn-api:latest --format '{{.Id}}'
