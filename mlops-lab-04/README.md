# Lab MLOps 04 — GitHub Actions et GitFlow

Projet local de prédiction du churn sur des données synthétiques. Le pipeline entraîne une régression logistique, ajuste son seuil sur la validation et effectue l'évaluation sur un jeu de test distinct.

## Installer l’environnement

Depuis le dossier `mlops-lab-04`, avec Python 3.14

```powershell
python -m venv venv_mlops
.\venv_mlops\Scripts\python.exe -m pip install -r requirements.txt
```

## Rejouer le pipeline dans PowerShell

```powershell
$py = '.\venv_mlops\Scripts\python.exe'
& $py src/generate_data.py
& $py src/prepare_data.py
& $py src/train.py --version v1
& $py src/evaluate.py
& $py src/register.py --gate-f1 0.70
```

Le gate exige une F1 d'au moins 0,70 et une F1 strictement supérieure à celle de la baseline. Les métriques sont dans `reports/metrics.json`. Les décisions et les versions figurent dans `registry/metadata.json`.

## Tester l'API et la dérive

Dans une première fenêtre PowerShell, à la racine du projet

```powershell
.\venv_mlops\Scripts\python.exe -m uvicorn src.api:app --host 127.0.0.1 --port 8000
```

Dans une deuxième fenêtre PowerShell, au même emplacement

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
$body = '{"tenure_months":30,"num_complaints":30,"avg_session_minutes":35,"plan_type":"basic","region":"EU","request_id":"drift-test"}'
Invoke-RestMethod http://127.0.0.1:8000/predict -Method Post -ContentType 'application/json' -Body $body
.\venv_mlops\Scripts\python.exe src/monitor_drift.py
```

L'API applique le seuil du modèle actif et écrit une ligne JSON par prédiction dans `logs/predictions.log`. Le script de suivi compare les moyennes des dernières requêtes à celles du jeu d'entraînement du modèle actif.

## Versionner et revenir en arrière

```powershell
$py = '.\venv_mlops\Scripts\python.exe'
& $py src/train.py --version v2
& $py src/evaluate.py
& $py src/register.py --gate-f1 0.70
& $py src/rollback.py
```

Le retour automatique nécessite une version acceptée antérieure. Pour choisir une version acceptée précise, utilisez `src/rollback.py --target` avec le nom exact du fichier indiqué dans le registre.

Avant le démarrage, vérifiez que le registre contient un modèle accepté. Après le démarrage, vérifiez que /health renvoie un statut ok et le nom du modèle attendu. Si le registre est vide, exécutez le pipeline et contrôlez la décision de register.py.

## CI/CD

Consulter [le compte rendu](LAB4.md) pour les conditions des trois jobs. Le workflow se trouve dans [le dossier Actions](../.github/workflows/mlops-ci-cd.yml). Les branches feature déclenchent la compilation. La livraison sur staging est simulée.
