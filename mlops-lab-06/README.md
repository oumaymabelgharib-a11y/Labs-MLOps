# Lab 6 — API churn sur Kubernetes

Le pipeline du lab 5 tourne dans un Job. Il génère les données, les prépare,
entraîne un modèle et le compare à la référence. Le registre ne change de modèle
que si le score F1 atteint le minimum de training_gate.txt et dépasse la référence.

## Profil de l’énoncé

Les manifestes k8s utilisent churn-mlops et le NodePort 30080. Pour éviter
de modifier un service existant, utiliser un profil dédié. La commande
minikube et de la place pour un second cluster sont nécessaires.

```powershell
minikube start -p lab6-128 --driver=docker --kubernetes-version=v1.28.3 --cni=calico --keep-context
.\deploy-lab6.ps1 -Enonce -Build
kubectl --context lab6-128 -n churn-mlops port-forward --address 127.0.0.1 svc/churn-api-service 30080:80
```

Dans un second terminal, lancer `.\test-lab6.ps1 -Enonce`. Si le port local
est pris, utiliser 31080:80 et ajouter `-BaseUrl http://127.0.0.1:31080` au test.
Le NodePort reste 30080. Le script génère le Secret en mémoire.

Pour afficher les ressources, utiliser `.\deploy-lab6.ps1 -Enonce -Render`.
Sans -Enonce, le script adapte le namespace, le nom du Job et le port au
cluster partagé. Les preuves concernent ce dernier. Les manifestes du
profil 1.28.3 ont seulement été vérifiés par simulation côté client.

## Déploiement sur le cluster partagé

Utiliser Docker Desktop en mode Linux et le profil Minikube nommé minikube.
Depuis le dossier mlops-lab-06, vérifier que le nœud est prêt. Pour un nouveau
cluster, utiliser un plugin réseau qui applique les NetworkPolicies, par exemple
Calico. Le cluster de test utilise le pilote Docker et containerd.

```powershell
kubectl --context minikube get nodes
.\deploy-lab6.ps1 -Build
kubectl --context minikube -n churn-mlops-lab6 port-forward svc/churn-api-service 30081:80
```

Dans un deuxième terminal, depuis le même dossier, lancer les contrôles.

```powershell
.\test-lab6.ps1
kubectl --context minikube -n churn-mlops-lab6 exec deploy/churn-api -- ls /app/models /app/registry /app/logs
kubectl --context minikube -n churn-mlops-lab6 logs job/churn-train-312
```

Ouvrir http://127.0.0.1:30081/docs pour tester manuellement. Ctrl+C dans
le premier terminal arrête la redirection et laisse le déploiement actif.

## Architecture et vérifications

- Le namespace churn-mlops-lab6, le port 30081 et le tag v6-312 évitent tout conflit
  avec le déploiement existant sur 30080. Le Service relaie le port 80 vers 8000.
- Le script charge l’image dans Minikube. Sans la commande minikube, Python
  transfère le flux docker save à containerd dans le conteneur minikube.
- Le ConfigMap définit MODEL_NAME et LOG_LEVEL. Le fichier current_model.txt
  détermine la version réellement servie. Le script crée le Secret churn-secret
  en mémoire lors du premier lancement et conserve sa valeur aux suivants.
- Le volume churn-storage de 5 Gio est partagé sur le nœud unique. Le Job écrit
  les modèles et le registre. Les deux répliques partagent les logs de prédiction.
- Les sondes interrogent /startup au démarrage, /health pour la vivacité et
  /ready pour le chargement du modèle et du seuil. Une indisponibilité donne HTTP 503.
- La NetworkPolicy autorise les pods du même namespace sur le port TCP 8000.
  Le transfert de port via kubectl ne démontre pas le filtrage inter-namespace.
- Le test vérifie les trois sondes et trois prédictions, puis exécute le suivi
  de dérive. Trois exemples servent à tester le script et ne suffisent pas pour
  conclure à une dérive en production.

Pour relancer le déploiement avec l’image déjà chargée, utiliser
`.\deploy-lab6.ps1`. Un Job terminé ne se rejoue pas automatiquement.
Pour entraîner une nouvelle version, supprimer uniquement le Job terminé avec
`kubectl --context minikube -n churn-mlops-lab6 delete job churn-train-312`
puis relancer le script. Le PVC reste en place.

## Vérification avant publication

| Étapes | Contrôle | Résultat |
|---|---|---|
| 1 | Minikube, pilote Docker et namespace isolé | Nœud Ready sous Kubernetes 1.37.0. Le cluster existant a été conservé au lieu de recréer un cluster 1.28.3. |
| 2 | Python et dépendances | Python 3.12.16 dans /opt/venv_mlops pour le Job et les deux pods. scikit-learn 1.7.2, pandas 2.2.3, NumPy 2.1.3 et joblib 1.4.2. |
| 3 à 5 | [Manifestes](k8s/), [Dockerfile](Dockerfile) et import | Image churn-api:v6-312 chargée par flux docker save vers containerd, sans archive intermédiaire. |
| 6 et 7 | Déploiement et Service | Deux répliques disponibles. Port 30081 vers 80 puis 8000. |
| 8 et 9 | Configuration et Secret | MODEL_NAME=churn_model_v1 et LOG_LEVEL=info. Présence du jeton vérifiée dans chaque pod sans afficher sa valeur. |
| 10 et 11 | Sondes | /startup et /health renvoient ok. /ready renvoie ready avec le modèle actif. |
| 12 | Volume et entraînement | PVC de 5 Gio lié. F1 de 0,7081 contre 0,6957 pour la référence. Les trois requêtes antérieures au remplacement des pods étaient encore présentes après le déploiement. |
| 13 | Filtrage réseau | Deux pods temporaires ont tenté de joindre le port 80 du même Service. Connexion réussie depuis churn-mlops-lab6 et délai expiré depuis default après quatre secondes. Les deux pods de test ont été supprimés. |
| 14 | API et suivi | Trois prédictions par exécution. Le dernier contrôle a porté sur neuf requêtes synthétiques sans alerte. |

Consulter les [sorties du déploiement](preuves/deploiement.txt) et les
[résultats par réplique](preuves/tests.txt). Le Job historique churn-train reste
visible. Seul churn-train-312 correspond à la version Python 3.12 du lab.

Python 3.12.16 est installé localement via uv dans le projet Windows. Les dépendances de venv_mlops ont été vérifiées avec pip check. Sur une autre machine disposant du lanceur py avec Python 3.12, utiliser les commandes suivantes.

```powershell
py -3.12 -m venv venv_mlops
.\venv_mlops\Scripts\python.exe --version
.\venv_mlops\Scripts\python.exe -m pip install --upgrade pip
.\venv_mlops\Scripts\python.exe -m pip install -r requirements.txt
```
