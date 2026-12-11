# Lab 2 — GitFlow et DVC

## Rejouer le pipeline

Sur `develop`, depuis la racine, avec Python 3.14 et l’environnement du README installé avec les dépendances mises à jour, exécuter dans PowerShell

```powershell
$env:Path = "$PWD\venv_mlops\Scripts;$env:Path"
dvc dag
dvc repro
Get-Content reports/metrics.json
dvc status
git log --oneline --graph --decorate --all
```

Le pipeline génère 1 200 lignes avec la graine 42, prépare les données, entraîne le modèle et l’évalue. Il s’arrête avant la promotion. Le modèle actif reste inchangé.

| Mesure | Résultat |
|---|---:|
| Seuil choisi sur validation | 0,31 |
| F1 de validation | 0,7216 |
| F1 sur 300 exemples de test | 0,7081 |
| F1 de référence | 0,6957 |
| Précision | 0,5736 |
| Rappel | 0,9250 |

Le candidat dépasse le seuil pédagogique de 0,70 et la référence de 0,0125 point de F1. Le rappel élevé s’accompagne de nombreuses fausses alertes. Le seuil métier doit tenir compte de leur coût.

## Exercices et réponses

### 1 à 5 — Historique et branches

- `git add` copie la version courante d’un fichier dans l’index. `git commit` enregistre l’état de cet index dans l’historique. Une modification ultérieure demande un nouvel ajout.
- Le seuil de dérive passe de 2,5 à 3,0. La différence apparaît dans `git diff` avant indexation et dans `git diff --staged` après.
- Garder `main` stable permet de tester les changements ensemble dans `develop` avant livraison. Une branche `feature/*` permet de revoir ou d’abandonner un travail isolément. Un commit directement dans `develop` affecte immédiatement les autres travaux intégrés.
- Un conflit reste possible si deux branches modifient la même zone depuis leur ancêtre commun. La fusion avec `--no-ff` garde une trace explicite de l’intégration.
- L’API conserve un identifiant fourni après suppression des espaces extérieurs et génère un UUID si nécessaire.

### 6 à 10 — Conflit, stash, reset, revert et rebase

Le conflit entre 0,75 et 0,60 a été résolu à 0,70 dans la fusion 62acf96. Le fichier training_gate.txt sert à l’exercice Git. Le registre reçoit son seuil via --gate-f1.

Le TODO de rollback a été mis de côté, réappliqué et contrôlé. L’entrée WIP rollback a ensuite été supprimée et le fichier restauré.

| Commande sur practice/reset | HEAD | Index | Fichier |
|---|---|---|---|
| git reset --soft HEAD~1 | v2 | v3 | v3 |
| git reset HEAD~1 | v1 | v1 | v3 |
| git reset --hard HEAD | v1 | v1 | v1 |

Le mode hard écrase les modifications locales des fichiers suivis. Git peut être incapable de récupérer un contenu jamais enregistré. Sur une branche partagée, revert crée un commit inverse en préservant les références des collaborateurs. Sur practice/revert, f55c5d6 annule b8df455.

Le rebase rejoue le changement de fenêtre sur 4851cd8. Son nouvel identifiant est 27607d2. La fenêtre de 500 reste sur feature/drift-last-n. La version livrée conserve 200 requêtes.

### 11 et 12 — Versions et correctif

La branche release/1.2.0 évolue pendant la stabilisation. Le tag annoté v1.2.0 désigne le commit stable sur main. Après les deux bêtas, la candidate permet de tester la version envisagée avant publication. La seconde bêta et la candidate pointent sur le même commit car aucune correction supplémentaire n’a été nécessaire.

Une feature ajoute une fonctionnalité, une release prépare une version et un hotfix corrige la version stable. Partir de main évite de livrer les fonctionnalités en cours. Réintégrer la release et le hotfix dans develop évite de perdre les corrections à la prochaine livraison. Les deux tests de /predict avec une région ou un abonnement composé d’espaces ont renvoyé HTTP 422. Le tag v1.2.1 identifie le correctif.

### 13 à 15 — Dépendances et cache

Git conserve les commandes et dépendances dans dvc.yaml et les empreintes dans dvc.lock. Ces petits fichiers permettent de comparer les versions sans alourdir l’historique avec les données et modèles. Les exclusions locales protègent les sorties que DVC conserve en cache. Les données synthétiques peuvent être régénérées sans stockage distant.

L’entraînement écrit registry/train_stats.json pour le candidat. La promotion et le rollback écrivent registry/active_stats.json pour le suivi du modèle actif.

Sans changement, DVC ignore les quatre étapes. Après ajout du message dans prepare_data.py, seule la préparation a tourné car processed.csv est resté identique. Après fusion, la conversion des fins de ligne a changé deux empreintes. Le dépôt fixe désormais les scripts en CRLF. La dernière exécution a ignoré les quatre étapes. Les versions des bibliothèques, les horodatages et les UUID peuvent faire varier les sorties lors d’un recalcul.
