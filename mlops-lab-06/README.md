# Lab 6 — API churn sur Kubernetes

Le pipeline du lab 5 tourne dans un Job. Il génère les données, les prépare,
entraîne un modèle et le compare à la référence. Le registre ne change de modèle
que si le score F1 atteint le minimum de training_gate.txt et dépasse la référence.

## Déploiement dans PowerShell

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
kubectl --context minikube -n churn-mlops-lab6 logs job/churn-train
```

Ouvrir http://127.0.0.1:30081/docs pour tester manuellement. Ctrl+C dans
le premier terminal arrête la redirection et laisse le déploiement actif.

## Architecture et vérifications

- Le namespace churn-mlops-lab6, le port 30081 et le tag v6 évitent tout conflit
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
`kubectl --context minikube -n churn-mlops-lab6 delete job churn-train`
puis relancer le script. Le PVC reste en place.
