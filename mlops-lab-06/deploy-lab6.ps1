param([switch]$Build)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$ns = 'churn-mlops-lab6'
function Invoke-LabKubectl {
    kubectl --context minikube -n $ns @args
    if ($LASTEXITCODE) { throw "kubectl failed: $args" }
}
if ($Build) {
    docker build -t churn-api:v6-312 .
    if ($LASTEXITCODE) { throw 'Build failed' }
    if (Get-Command minikube -ErrorAction SilentlyContinue) {
        minikube -p minikube image load churn-api:v6-312 --overwrite=true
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
    "apiVersion: v1`nkind: Secret`nmetadata:`n  name: churn-secret`n  namespace: $ns`ntype: Opaque`ndata:`n  MONITORING_TOKEN: $token" | kubectl --context minikube create -f -
    if ($LASTEXITCODE) { throw "Secret creation failed" }

}
foreach ($resource in 'configmap','pvc','networkpolicy','service','job-train') {
    Invoke-LabKubectl apply -f "k8s/$resource.yaml"
}
Invoke-LabKubectl wait --for=condition=complete job/churn-train-312 --timeout=300s
Invoke-LabKubectl logs job/churn-train-312
Invoke-LabKubectl apply -f k8s/deployment.yaml
if ($Build) { Invoke-LabKubectl rollout restart deployment/churn-api }
Invoke-LabKubectl rollout status deployment/churn-api --timeout=240s
Invoke-LabKubectl get 'pods,svc,pvc,networkpolicy'
