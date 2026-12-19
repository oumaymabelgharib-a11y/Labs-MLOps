# Lab 5 — Conteneurisation de l’API churn

L’API FastAPI estime le risque de départ d’un client. Docker embarque le modèle
validé et son seuil de décision. Compose conserve les prédictions sur l’hôte.

## Démarrage rapide

Depuis le dossier qui contient le Dockerfile, ouvrir PowerShell avec Docker Desktop
en mode conteneurs Linux. Vérifier que le port 8002 est libre. Le premier lancement
nécessite Internet pour récupérer Python et les dépendances.

```powershell
docker version
.\prepare-lab5.ps1
.\verifier-lab5.ps1
```

Le premier script génère 1 200 lignes synthétiques, entraîne le modèle,
l’évalue et construit l’image. Le second teste Docker puis Compose, vérifie
la persistance et arrête les conteneurs. Pour laisser le service accessible,
exécuter ensuite les commandes suivantes.

```powershell
docker compose up -d --wait
Invoke-RestMethod http://127.0.0.1:8002/health
.\test-lab5.ps1
docker compose logs churn-api
```

Ouvrir [Swagger](http://127.0.0.1:8002/docs) puis arrêter avec
`docker compose down`. Le service écoute sur 8000 dans le conteneur.
Les ports 8000 et 8001 de la machine de test étant occupés, la publication
locale utilise 8002. Pour utiliser 8000 sur une autre machine, définir
`$env:CHURN_PORT = '8000'` avant Compose et lancer `.\test-lab5.ps1 -Port 8000`.

## Compte rendu des 15 étapes

| Étape | Travail et résultat | Fichier ou sortie |
|---|---|---|
| 1 | Docker 29.1.2 et démon opérationnel | [Version et conteneurs](preuves/nginx.txt) |
| 2 | Page d’accueil Nginx reçue sur 18080, HTTP 200 | [Essai 1](preuves/nginx.txt) |
| 3 | Bash sous Ubuntu, répertoire courant / et installation de curl 8.18.0 | [Terminal](preuves/ubuntu.txt) |
| 4 | Second lancement de Nginx, HTTP 200, puis arrêt et suppression | [Essai 2](preuves/nginx.txt) |
| 5 | API churn et schéma de la requête | [FastAPI](src/api.py) |
| 6 | Versions des bibliothèques Python pour l’image | [Dépendances](requirements.txt) |
| 7 | Python 3.10 slim, installation, copie du modèle et démarrage Uvicorn | [Dockerfile](Dockerfile) |
| 8 | F1 de test de 0,7081 contre 0,6957 pour la référence. Modèle accepté au minimum de 0,60 | [Entraînement](preuves/construction.txt) |
| 9 | Construction de churn-api:latest et contrôle du chargement du modèle | [Construction et identifiant](preuves/construction.txt) |
| 10 | État ok et deux prédictions pour 0 et 5 plaintes | [Réponses JSON](preuves/tests.txt) |
| 11 | Lecture de logs/predictions.log dans le conteneur | [Lignes journalisées](preuves/tests.txt) |
| 12 | Port local, contrôle de santé et montage de logs/ | [Compose](docker-compose.yml) |
| 13 | Compose au premier plan, trois réponses HTTP 200 et sortie 0 | [Sortie Compose](preuves/compose.txt) |
| 14 | Mode détaché, service sain et deux nouvelles prédictions conservées après arrêt | [Tests](preuves/tests.txt) |
| 15 | Git versionne le code, DVC décrit les données et le modèle candidat, Docker distribue l’API | [Pipeline](dvc.yaml) et [versions](dvc.lock) |

## Rejouer les exercices Docker

Le port 8080 était indisponible sous Windows. Le port 18080 relaie les requêtes
au port 80 de Nginx. L’option -d lance le conteneur en arrière-plan, --name
lui attribue un nom et -p publie son port uniquement sur la machine locale.

```powershell
docker ps
docker run -d --name demo-nginx -p 127.0.0.1:18080:80 nginx
(Invoke-WebRequest -UseBasicParsing http://127.0.0.1:18080).StatusCode
docker stop demo-nginx
docker rm demo-nginx
docker run --name demo-ubuntu ubuntu bash -ec 'ls && cat /etc/os-release && pwd && apt-get update -qq && apt-get install -y curl && curl --version'
docker ps -a --filter name=demo-ubuntu
docker rm demo-ubuntu
```

Pour explorer Ubuntu en direct, utiliser `docker run -it --rm ubuntu bash`.
Les sorties jointes proviennent de commandes Bash automatisées.

## Entraîner et construire sans les scripts

Exécuter les commandes dans l’ordre. Arrêter si une commande échoue ou si le
registre refuse le modèle. Les fichiers volumineux sont régénérés après clonage.

```powershell
docker build --target base -t churn-base:lab5 .
docker run --rm -v "${PWD}:/app" churn-base:lab5 sh -ec 'python src/generate_data.py && python src/prepare_data.py && python src/train.py && python src/evaluate.py && python src/register.py --gate-f1 0.60'
Get-Content registry/current_model.txt
Get-ChildItem models
docker build -t churn-api:latest .
docker images churn-api
docker run -d --name churn-api-demo -p 127.0.0.1:8002:8000 churn-api:latest
.\test-lab5.ps1
docker exec churn-api-demo head logs/predictions.log
docker stop churn-api-demo
docker rm churn-api-demo
```

En mode attaché, lancer `docker compose up` et exécuter le test dans un second
terminal. Arrêter avec Ctrl+C puis `docker compose down`. En mode détaché,
suivre les requêtes avec `docker compose logs -f churn-api`.

## Interpréter les tests

Les deux profils ont 12 mois d’ancienneté, une durée moyenne de session de
23,5 minutes, le forfait basic et la région EU. La probabilité passe de
0,658047 à 0,942128 entre zéro et cinq plaintes. Les deux dépassent le seuil
de décision de 0,31 sélectionné en validation. Le minimum F1 de 0,60 sert
à valider le modèle avant son activation.

Le registre associe un seuil à chaque modèle accepté. Après un nouvel entraînement,
reconstruire l’image pour inclure le modèle et le registre actualisés.
Le script de préparation exécute les étapes Python directement. Pour rejouer
le pipeline via DVC, utiliser un environnement local avec requirements-local.txt,
puis `dvc repro`. L’activation via register.py reste une étape distincte.
