# Lab 4 — Validation et livraison avec GitHub Actions

## GitFlow

Le dépôt local contient les fichiers de travail, l’index et l’historique sur le poste. Le dépôt distant sert de point de partage et déclenche les exécutions GitHub Actions. La commande `git push -u origin develop` publie la branche et configure sa branche distante de suivi pour les prochains échanges.

On enregistre le workflow sur `develop` pour le tester en intégration avant la livraison sur `main`. Les branches de fonctionnalité créées ensuite héritent de ce workflow. Les corrections apportées pendant une release doivent revenir dans `develop` pour éviter de les perdre à la livraison suivante.

## Configuration

| Paramètre | Valeur ou rôle |
|---|---|
| PY_VERSION | 3.11 sur le runner |
| F1_GATE_THRESHOLD | 0.70, seuil public de validation |
| APP_ENV | staging |
| DEMO_SECRET | Secret pédagogique, inutilisé par les jobs |

Le seuil ne donne accès à aucune ressource. Une clé SSH ou un jeton peut donner accès à un service et doit rester dans le gestionnaire de secrets, hors du dépôt et des journaux. Une branche désigne une ligne de développement. Un environnement désigne une cible de livraison et peut imposer des règles d’accès. Pour une production avec approbation, créer l’environnement `production`, configurer les réviseurs requis et le référencer dans le job de livraison.

## Conditions du workflow

| Événement | CI | Validation ML | Simulation staging |
|---|---|---|---|
| Push feature/* ou hotfix/* | Oui | Non | Non |
| Push develop ou release/* | Oui | Après CI | Non |
| Pull request vers develop ou main | Oui | Non | Non |
| Push main | Oui | Après CI | Après validation ML |
| Lancement manuel | Oui | Après CI | Non |
| Publication du tag seul | Aucun déclenchement | — | — |

La CI compile les scripts. Le cache pip accélère les installations sur le job CI. Les artefacts transmettent le modèle, les métadonnées et les métriques du même entraînement au job de livraison.

La directive `needs: ci` impose d’attendre le succès de la CI. Les branches de fonctionnalité reçoivent un retour rapide. Une release candidate doit aussi prouver que le pipeline peut entraîner un modèle acceptable. Seul un push sur main est autorisé à simuler la livraison. Aucun serveur externe ne reçoit le modèle.

## Vérifications locales

La compilation de src a réussi et DVC a confirmé que les quatre étapes étaient à jour. Le script de contrôle du workflow a accepté le F1 de 0,7081 au seuil de 0,70 et rejeté la même mesure au seuil temporaire de 0,75. En cas de rejet, la validation échoue avant la publication des artefacts et bloque la livraison.

## Exécutions dans Labs-MLOps

La branche mlops-lab-04 suit les mêmes contrôles sur push que develop. Les scripts et les sorties DVC résident dans mlops-lab-04/ et le workflow est à la racine du dépôt.

- [Push develop](https://github.com/oumaymabelgharib-a11y/Labs-MLOps/actions/runs/48876802020) — compilation et validation ML réussies, livraison ignorée.
- [Push feature](https://github.com/oumaymabelgharib-a11y/Labs-MLOps/actions/runs/48876802139) et [pull request](https://github.com/oumaymabelgharib-a11y/Labs-MLOps/actions/runs/48876805804) — compilation réussie, validation ML et livraison ignorées.
