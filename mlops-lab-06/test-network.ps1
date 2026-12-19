$ErrorActionPreference = 'Stop'
$ip = kubectl --context lab6-128 -n churn-mlops get svc churn-api-service -o jsonpath='{.spec.clusterIP}'
if (!$ip -or $LASTEXITCODE) { throw 'Service missing' }
foreach ($from in 'churn-mlops','default') {
    $name = 'lab6-net-' + [guid]::NewGuid().ToString('N').Substring(0,8)
    $code = "import socket; s=socket.socket(); s.settimeout(4); print(s.connect_ex(('$ip',80)))"
    $result = kubectl --context lab6-128 -n $from run $name --restart=Never --image=churn-api:v6-312 --image-pull-policy=Never --rm -i --command -- python -c $code
    if ($LASTEXITCODE) { throw "Failed to run probe from $from" }
    $status = $result | Where-Object { $_ -match '^[0-9]+$' }
    Write-Output "$from -> churn-api-service:80 TCP connect_ex=$status"
    if (($from -eq 'churn-mlops' -and $status -ne '0') -or ($from -eq 'default' -and $status -notin '11','110')) {
        throw "Unexpected network response from $from"
    }
}
