# Lab MLOps 05 — Docker et Compose

Projet local de prédiction du churn sur des données synthétiques. Le pipeline entraîne une régression logistique, ajuste son seuil sur la validation et effectue l'évaluation sur un jeu de test distinct.

## Installer l’environnement

Depuis le dossier `mlops-lab-05`, avec Python 3.14

```powershell
python -m venv venv_mlops
.\venv_mlops\Scripts\python.exe -m pip install -r requirements-local.txt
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

## Lab 5 — Déployer l’API churn avec Docker

Depuis la racine du dépôt, dans PowerShell avec Docker Desktop en mode Linux.
Le port local 8002 évite les services déjà présents sur 8000 et 8001.

### Préparer le modèle

Après un clonage, les modèles sont absents de Git. La cible `base` installe les
dépendances de `requirements.txt` sous Python 3.10. Le montage du projet permet
au pipeline de déposer les fichiers sur la machine hôte.

```powershell
docker build --target base -t churn-base:lab5 .
docker run --rm -v "${PWD}:/app" churn-base:lab5 sh -ec 'python src/generate_data.py && python src/prepare_data.py && python src/train.py && python src/evaluate.py && python src/register.py --gate-f1 0.60'
Get-Content registry/current_model.txt
Get-ChildItem models
docker build -t churn-api:latest .
```

Le lab 5 fixe le minimum F1 à 0,60 pour cet essai. Le candidat doit également
dépasser la référence. Vérifier le message de register.py avant de construire
l’image, car un refus conserve le modèle précédent. Reconstruire après chaque
changement de modèle. L’image contient les modèles versionnés présents et
les métadonnées du registre. Les CSV, les logs et le dépôt Git sont exclus.

### Tester avec Docker

```powershell
docker run -d --name churn-api-demo -p 127.0.0.1:8002:8000 churn-api:latest
.\test-lab5.ps1
docker exec churn-api-demo head logs/predictions.log
docker stop churn-api-demo
docker rm churn-api-demo
```

La commande lance l’image en arrière-plan (`-d`), nomme le conteneur
(`--name`) et relie le port local 8002 au port 8000 du conteneur (`-p`).
Le script vérifie GET /health et envoie deux profils à POST /predict.

### Tester avec Compose

Pour suivre le démarrage, lancer `docker compose up`, tester depuis un autre
terminal puis arrêter avec Ctrl+C. Pour le mode détaché, utiliser les commandes suivantes.

```powershell
docker compose up -d --wait
docker compose ps
.\test-lab5.ps1
docker compose logs churn-api
Get-Content logs/predictions.log -Tail 2
docker compose down
```

Swagger est accessible sur http://127.0.0.1:8002/docs pendant l’exécution.
Pour changer le port, définir par exemple `$env:CHURN_PORT = '8010'` avant
le démarrage et tester avec `.\test-lab5.ps1 -Port 8010`.

Git conserve le code et la configuration. DVC décrit la génération des données,
la préparation, l’entraînement et l’évaluation dans `dvc.yaml`. Avec
l’environnement local, `dvc repro` rejoue ces étapes et actualise le cache.
L’activation par register.py reste séparée. Compose conserve les prédictions
dans `logs/` après l’arrêt pour le suivi de la dérive.
