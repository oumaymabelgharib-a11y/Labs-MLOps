param([switch]$Build, [switch]$Enonce, [switch]$Render)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$context = if ($Enonce) { 'lab6-128' } else { 'minikube' }
$ns = if ($Enonce) { 'churn-mlops' } else { 'churn-mlops-lab6' }
$job = if ($Enonce) { 'churn-train' } else { 'churn-train-312' }
$resources = 'configmap','pvc','networkpolicy','service','job-train'
function Get-LabManifest([string]$resource) {
    $yaml = Get-Content "k8s/$resource.yaml" -Raw
    if (!$Enonce) {
        $yaml = $yaml.Replace('namespace: churn-mlops', "namespace: $ns").Replace('nodePort: 30080','nodePort: 30081').Replace('name: churn-train', "name: $job")
    }
    $yaml
}
if ($Render) {
    foreach ($resource in ($resources + 'deployment')) {
        '---'
        Get-LabManifest $resource
    }
    return
}
function Set-LabResource([string]$resource) {
    Get-LabManifest $resource | kubectl --context $context -n $ns apply -f -
    if ($LASTEXITCODE) { throw "Cannot apply $resource" }
}
function Invoke-LabKubectl {
    kubectl --context $context -n $ns @args
    if ($LASTEXITCODE) { throw "kubectl failed: $args" }
}
if ($Enonce) {
    $version = Invoke-LabKubectl get --raw=/version | ConvertFrom-Json
    if ($version.gitVersion -ne 'v1.28.3') { throw 'Expected Kubernetes v1.28.3 on lab6-128' }
    if ($Build -and !(Get-Command minikube -ErrorAction SilentlyContinue)) { throw 'Minikube CLI required for lab6-128' }
}
if ($Build) {
    docker build -t churn-api:v6-312 .
    if ($LASTEXITCODE) { throw 'Build failed' }
    if (Get-Command minikube -ErrorAction SilentlyContinue) {
        $archive = Join-Path $env:TEMP ("churn-api-" + [guid]::NewGuid() + ".tar")
        try {
            docker save -o $archive churn-api:v6-312
            if ($LASTEXITCODE) { throw 'Image export failed' }
            minikube -p $context image load $archive --overwrite=true
            if ($LASTEXITCODE) { throw 'Minikube image load failed' }
        } finally {
            if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive }
        }
    } else {
        python -c "import subprocess as s; p=s.Popen(['docker','save','churn-api:v6-312'],stdout=s.PIPE); s.run('docker exec -i minikube ctr -n k8s.io images import -'.split(),stdin=p.stdout,check=True); exit(p.wait())"
    }
    if ($LASTEXITCODE) { throw 'Image import failed' }
}
if (!(Invoke-LabKubectl get namespace $ns --ignore-not-found -o name)) {
    Invoke-LabKubectl create namespace $ns
}
if (!(Invoke-LabKubectl get secret churn-secret --ignore-not-found -o name)) {
    $bytes = New-Object byte[] 32
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $token = [Convert]::ToBase64String($bytes)
    "apiVersion: v1`nkind: Secret`nmetadata:`n  name: churn-secret`n  namespace: $ns`ntype: Opaque`ndata:`n  MONITORING_TOKEN: $token" | kubectl --context $context create -f -
    if ($LASTEXITCODE) { throw "Secret creation failed" }

}
foreach ($resource in $resources) {
    Set-LabResource $resource
}
Invoke-LabKubectl wait --for=condition=complete "job/$job" --timeout=300s
Invoke-LabKubectl logs "job/$job"
Set-LabResource deployment
if ($Build) { Invoke-LabKubectl rollout restart deployment/churn-api }
Invoke-LabKubectl rollout status deployment/churn-api --timeout=240s
Invoke-LabKubectl get 'pods,svc,pvc,networkpolicy'
