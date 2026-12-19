# Lab 6 — API churn sur Kubernetes 1.28.3

Le profil Minikube **lab6-128** utilise le pilote Docker et le namespace
**churn-mlops**. Le Service expose le NodePort **30080**. Sur le poste de test,
une autre application utilise déjà ce port local. La redirection Windows
[Swagger](http://127.0.0.1:31080/docs) écoute donc sur **31080**.

## Résultats des 14 étapes

| Étape | Vérification | Résultat |
|---|---|---|
| 1 | [Nœud et namespace](preuves/etat128.txt) | lab6-128 Ready, Kubernetes v1.28.3, churn-mlops |
| 2 | [Python et dépendances](preuves/tests128.txt) | Python 3.12.16 sous Windows et dans les pods. scikit-learn 1.7.2, pandas 2.2.3, NumPy 2.1.3, joblib 1.4.2 |
| 3 | [Manifestes](k8s/) | Six fichiers YAML et création du Secret en mémoire |
| 4 | [Construction](Dockerfile) | Image versionnée churn-api:v6-312 |
| 5 | [Chargement](deploy-lab6.ps1) | Export docker save, import Minikube, suppression de l’archive temporaire. Les pods utilisent uniquement l’image locale. |
| 6 | [Deployment](k8s/deployment.yaml) | Deux répliques disponibles après redémarrage |
| 7 | [Service](k8s/service.yaml) | NodePort 30080, Service 80 et conteneur 8000 |
| 8 | [ConfigMap](k8s/configmap.yaml) | MODEL_NAME=churn_model_v1 et LOG_LEVEL=info dans chaque pod |
| 9 | [Secret](preuves/etat128.txt) | MONITORING_TOKEN présent dans les deux pods. Sa valeur reste privée. |
| 10 | [API](src/api.py) | /startup et /health renvoient ok, /ready renvoie ready et le modèle actif |
| 11 | [Sondes](k8s/deployment.yaml) | startupProbe, livenessProbe et readinessProbe configurées. Les deux pods sont prêts. |
| 12 | [Job et PVC](preuves/deploiement128.txt) | Volume de 5 Gio lié. Modèle accepté avec F1 de 0,7081 contre 0,6957 pour la référence. |
| 13 | [NetworkPolicy](preuves/reseau128.txt) | Même service joignable depuis churn-mlops (0), délai expiré depuis default (11) |
| 14 | [Tests et dérive](preuves/tests128.txt) | Trois prédictions, classes 0, 0 et 1. Aucune alerte sur ces trois exemples synthétiques. |

Les trois exemples servent à vérifier le script de surveillance. Ils ne suffisent
pas à conclure à l’absence de dérive en production. Le Job génère les données,
les prépare, entraîne le modèle, l’évalue et l’active uniquement si le F1
atteint le seuil du fichier training_gate.txt et dépasse la référence.
Le fichier registry/current_model.txt désigne le modèle réellement servi.

## Reproduire le lab dans PowerShell

Depuis le dossier mlops-lab-06, utiliser Docker Desktop en mode Linux,
Minikube, kubectl et Python 3.12. Pour créer un environnement local neuf,
exécuter les commandes suivantes. Si venv_mlops existe déjà, commencer
par la vérification de version.

```powershell
py -3.12 -m venv venv_mlops
.\venv_mlops\Scripts\python.exe --version
.\venv_mlops\Scripts\python.exe -m pip install --upgrade pip
.\venv_mlops\Scripts\python.exe -m pip install -r requirements.txt
.\venv_mlops\Scripts\python.exe -m pip check
```

Sur le poste de test, uv a fourni directement Python 3.12.16 dans le projet.
Pour un profil existant déjà démarré, passer directement au déploiement.
Sur un profil neuf, utiliser le manifeste Calico ci-dessous. Le premier essai
avec Calico 3.32.2 a rencontré une erreur de validation isCIDR pour une
ressource de politique réseau de cluster. Après reprise, le profil de test
a conservé les pods Calico 3.32.2. La règle NetworkPolicy du lab a été testée
séparément dans les deux sens d’accès au service.

```powershell
$calico = Join-Path $env:TEMP 'calico-3.27.5.yaml'
Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/projectcalico/calico/v3.27.5/manifests/calico.yaml -OutFile $calico
if ((Get-FileHash $calico).Hash -ne 'A8B89FD22E304CEA657D5A4EE06A350BB2287DC6D39FF83E06E8A7E5CF9F172B') { throw 'Calico invalide' }
minikube start -p lab6-128 --driver=docker --kubernetes-version=v1.28.3 --cni="$calico" --keep-context --memory=2200mb --cpus=2
```

### Déployer et exposer le service

```powershell
.\deploy-lab6.ps1 -Enonce -Build
kubectl --context lab6-128 -n churn-mlops get pods,svc,pvc,job,networkpolicy
kubectl --context lab6-128 -n churn-mlops port-forward --address 127.0.0.1 svc/churn-api-service 31080:80
```

Le script crée le namespace et le Secret si nécessaire. Il attend la fin
du Job avant de déployer les deux répliques. Le PVC partage models, registry
et logs sur le nœud unique. Sans -Build, le script réutilise l’image chargée.
Un Job terminé ne se rejoue pas automatiquement. Après un changement du
code d’entraînement, supprimer uniquement le Job terminé avec
`kubectl --context lab6-128 -n churn-mlops delete job churn-train` puis
relancer le déploiement. Le PVC reste en place.

### Vérifier depuis un deuxième terminal

```powershell
Invoke-RestMethod http://127.0.0.1:31080/health
.\test-lab6.ps1 -Enonce -BaseUrl http://127.0.0.1:31080
.\test-network.ps1
kubectl --context lab6-128 -n churn-mlops logs job/churn-train
```

Le test réseau crée puis supprime deux pods temporaires. Ctrl+C arrête la
redirection dans le premier terminal. Si le port local 30080 est libre,
utiliser 30080:80 et lancer simplement `.\test-lab6.ps1 -Enonce`.

## Autres profils du poste

Le contexte par défaut minikube reste sur Kubernetes 1.37.0. Sans -Enonce,
les scripts ciblent churn-mlops-lab6 sur 30081. L’option -Existing du script
de test vérifie [l’ancien déploiement sur 30080](preuves/port30080.txt).
Les fichiers de preuve dont le nom se termine par 128 concernent le profil
Kubernetes 1.28.3.
