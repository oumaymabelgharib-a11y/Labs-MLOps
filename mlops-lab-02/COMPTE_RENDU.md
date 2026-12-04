# Lab 2 — GitFlow et DVC

## Exercices Git

- **`git add` et `git commit`**. `git add` copie la version choisie des fichiers dans l’index. `git commit` enregistre un instantané de cet index dans l’historique.
- **Pourquoi protéger `main` ?** Elle représente les versions stables. Passer par les branches de travail permet d’intégrer et de vérifier les changements avant de les livrer.
- **Pourquoi une branche `feature/*` ?** Elle permet de committer et de tester un changement sans perturber la branche d’intégration. En travaillant directement dans `develop`, chaque commit modifie immédiatement la branche d’intégration locale. Un conflit reste possible si deux branches modifient les mêmes lignes de manière incompatible.
- **Conflit observé**. Git a opposé `gate_f1=0.75` sur `develop` à `gate_f1=0.60` sur `feature/change-gate`. Le commit de fusion retient `gate_f1=0.70`. Le fichier sert à l’exercice et le script d’enregistrement garde son propre paramètre.
- **Stash**. Le commentaire temporaire a été mis de côté, réappliqué et vérifié avant de supprimer l’entrée du stash et de restaurer le fichier.
- **Reset**. Sur `practice/reset`, le reset soft a ramené la branche à `v2` en gardant `v3` dans l’index. Le reset mixed l’a ramenée à `v1` en gardant `v3` dans le fichier de travail. Le reset hard a restauré le contenu `v1`. Un reset hard peut écraser des modifications locales de fichiers suivis qui n’ont jamais été enregistrées.
- **Revert**. Sur `practice/revert`, le commit inverse retire le commentaire de test tout en conservant l’historique. Sur une branche partagée, cette approche évite de réécrire les commits sur lesquels des collègues travaillent.
- **Rebase**. Le passage de la fenêtre de surveillance à 500 prédictions a été rejoué au-dessus de `develop`. Le commit de cette fonctionnalité reste sur `feature/drift-last-n`, conformément à l’étape 10 qui s’arrête au rebase.

## Releases et hotfix

- **Branche et tag**. `release/1.2.0` est une branche qui avance avec les commits de stabilisation. `v1.2.0` est un tag annoté qui identifie le commit de la version stable sur `main`.
- **Release candidate**. Elle identifie un état précis du code à valider avant de publier la version stable. Dans ce TP, `beta.2` et `rc.1` pointent sur le même commit vérifié.
- **Retour dans `develop`**. La fusion y rapporte les corrections de stabilisation et de production pour que les versions suivantes les contiennent aussi.
- **Types de branches**. Une branche `feature/*` isole une fonctionnalité, `release/*` stabilise une version et `hotfix/*` corrige rapidement une version en production. Démarrer le hotfix sur `main` évite d’embarquer les fonctionnalités en cours d’intégration. Une fusion limitée à `main` laisserait `develop` sans le correctif.
- **Vérification du hotfix**. L’application FastAPI a renvoyé HTTP 422 pour un `plan_type` vide et pour une `region` vide. La validation intervient avant le chargement du modèle.
- **Identité Git**. Les commits du TP utilisent l’identité locale `MLOps Lab <mlops-lab@example.invalid>`, car Git ne disposait pas d’une identité configurée.

## DVC

Git versionne les commandes, les chemins et les empreintes dans `dvc.yaml`, `dvc.lock` et la configuration DVC. Le contenu des sorties est conservé dans le cache DVC. Les données synthétiques peuvent être régénérées localement. Les versions des bibliothèques et les métadonnées générées pendant l’exécution peuvent influencer les résultats et les empreintes.

Le script d’entraînement écrit les statistiques du candidat dans `registry/train_stats.json`. La surveillance utilise les statistiques du modèle promu, conservées dans `registry/current_model.json` après enregistrement ou rollback.

### Relancer sous PowerShell

Depuis le dossier `mlops-lab-02`, avec Python 3.14 et Git disponibles, créer deux environnements pour isoler les dépendances du pipeline de celles de DVC.

```powershell
py -3.14 -m venv venv_mlops
py -3.14 -m venv .venv/dvc-cli
& .\venv_mlops\Scripts\python.exe -m pip install -r requirements.txt
& .\.venv\dvc-cli\Scripts\python.exe -m pip install dvc==3.67.1
$env:Path = "$(Resolve-Path .\venv_mlops\Scripts);$env:Path"
& .\.venv\dvc-cli\Scripts\dvc.exe dag
& .\.venv\dvc-cli\Scripts\dvc.exe repro
& .\.venv\dvc-cli\Scripts\dvc.exe status
Get-Content reports/metrics.json
```

Pour inspecter le dépôt, utiliser `git log --oneline --graph --decorate --all` et `git tag --list`.

### Résultats observés

- Premier `dvc repro` : génération de 1 200 lignes, préparation, entraînement et évaluation sur 300 lignes de test. F1 test de **0,7081**, contre **0,6957** pour la référence majoritaire. Le seuil de prédiction de **0,31** a été choisi sur le jeu de validation.
- Deuxième exécution : les quatre étapes étaient déjà à jour.
- Après l’ajout du message de préparation : seule l’étape `prepare` a été recalculée. Les empreintes de `processed.csv` et de `metrics.json` sont restées identiques. DVC a mis à jour la dépendance `src/prepare_data.py` dans `dvc.lock`.
- La branche `feature/dvc-pipeline` a été fusionnée dans `develop` et `dvc status` a confirmé que le pipeline était à jour.
- Trois requêtes valides envoyées à l’application FastAPI en mémoire avec le modèle du Lab 1 ont confirmé la génération d’un UUID pour un identifiant absent ou vide, la conservation de l’identifiant fourni après suppression des espaces et la présence des identifiants dans les journaux.
- Publication de `develop` en attente d’une URL de dépôt distant. Aucun `origin` n’est configuré.
