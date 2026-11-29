# Code & Verdicts

Application R Shiny pour analyser la réussite aux exercices de programmation selon le langage et le numéro de tentative, à partir du jeu de données CodeStream v2.

## Démarrer

1. Dans RStudio, installez les dépendances avec `install.packages(c("shiny", "bslib", "ggplot2", "withr", "DBI", "RMariaDB", "jsonlite"))`.
2. Démarrez MySQL. Sur une nouvelle installation, exécutez `code_source/Submissions.sql` dans MySQL Workbench. La table `codestream.submission` doit contenir 5 729 lignes. Une installation qui utilise déjà cette table peut passer à l’étape suivante.
3. Ouvrez `code_source/app.R` dans RStudio, puis cliquez sur **Run App**. Dans la version locale, saisissez le mot de passe du compte MySQL pour charger les données.

Depuis la racine du dépôt, `shiny::runApp("code_source")` lance aussi l’application. Par défaut, elle se connecte à `127.0.0.1:3306` avec le compte `root` et utilise la table `codestream.submission`. Les variables locales `CODESTREAM_DB_HOST`, `CODESTREAM_DB_PORT`, `CODESTREAM_DB_USER`, `CODESTREAM_DB_NAME` et `CODESTREAM_DB_PASSWORD` permettent de configurer une autre connexion. Un fichier `.Renviron` local peut fournir ces paramètres. Ne commitez aucun mot de passe.

## Version en ligne

[Code & Verdicts sur Posit Connect Cloud](https://01a22537-0c6b-f8e1-8a64-3bb06b9cec10.share.connect.posit.cloud/) embarque une copie SQLite en lecture seule du jeu de données public. Le code source des soumissions est remplacé par le nombre de lignes non vides. Les visiteurs accèdent aux graphiques directement, sans identifiants MySQL.

## Architecture

```text
Project_R/
├── data/
│   ├── submission_data.csv
│   ├── problem_data.csv
│   └── sources.txt
├── code_source/
│   ├── Submissions.sql
│   ├── preparation.R
│   ├── analyses.R
│   ├── app.R
│   └── www/
│       └── styles.css
├── rapport_et_presentation/
├── .gitignore
└── README.md
```

- `preparation.R` récupère les soumissions dans MySQL et lit les exercices depuis `data/problem_data.csv`. La jointure gauche sur `problem_id` conserve une ligne par soumission après vérification de l’unicité des exercices et de la présence de toutes les clés.
- `analyses.R` calcule les statistiques descriptives, les comparaisons appariées et les intervalles.
- `app.R` gère la connexion, les filtres, les cinq espaces, les tableaux et les exports CSV et PNG. `www/styles.css` porte la mise en forme.

## Données et méthode

Les cinq mesures suivies sont le langage, le rang d’essai, le verdict final, le nombre de lignes de code non vides et le nombre de cas de test fournis. `user_id` et `problem_id` servent à l’appariement. Est considérée comme réussie toute soumission dont le verdict vaut `Accepted`. Les cas de test sont comptés en lisant le JSON fourni avec chaque exercice.

Les résultats descriptifs conservent les tentatives échouées et les rangs répétés. L’analyse des deux premiers essais requiert un seul enregistrement par rang 1 et par rang 2 chez le même utilisateur sur le même exercice. Les rangs ambigus sont donc exclus de cette comparaison. Les analyses descriptives réagissent aux trois filtres. Les transitions appariées utilisent les filtres de langage et d’exercice. Les tests utilisent le filtre d’exercice et leurs propres groupes.

Les deux tests bilatéraux portent sur les différences moyennes chez les mêmes utilisateurs. Le premier compare C++ et C sur les mêmes exercices, le second compare les rangs 2 et 1. Le test par inversion de signe utilise 50 000 permutations et suppose des écarts symétriques sous l’hypothèse nulle. Les p-valeurs des deux tests sont ajustées par Holm. Les IC à 95 % reposent sur 20 000 rééchantillonnages d’utilisateurs. Les exercices observés sont traités comme fixes. La troisième analyse est l’intervalle du taux moyen par utilisateur.

Sur le jeu complet, 1 649 tentatives sur 5 729 sont acceptées. Les taux bruts sont de 21,4 % en C, 25,3 % en Java et 46,0 % en C++. Chez les mêmes utilisateurs sur les mêmes exercices, l’écart estimé C++ moins C est de 42,2 points sur 69 utilisateurs. Pour les essais 1 et 2 identifiables, l’écart moyen est de 23,7 points sur 199 utilisateurs. Ces résultats sont des associations dans un jeu observationnel. L’ordre d’utilisation des langages et le choix de retenter un exercice peuvent influencer les écarts.

## Démonstration et rendu

Ouvrez la vue d’ensemble, filtrez Java, réinitialisez, ouvrez un énoncé, puis comparez les essais et consultez les tests. Le CSV des soumissions filtrées se télécharge depuis l’en-tête. Les onglets Langages et Tentatives donnent accès aux exports PNG.

Le dossier `rapport_et_presentation/` est destiné au rapport final et à la présentation PowerPoint. Complétez dans le rapport la rubrique **Contributions individuelles** avec les tâches réalisées par chaque membre, en accord avec les tickets Trello et l’historique Bitbucket.
