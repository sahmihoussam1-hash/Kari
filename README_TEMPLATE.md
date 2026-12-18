# Kraya — Modélisation, Nettoyage et Requêtes SQL

## 1. Environnement et méthode de travail

* **Base et outils :** base `kraya.db` (SQLite) construite à partir de `sql/schema.sql` et `sql/seed.sql`, interrogée via `sqlite3` depuis Windows PowerShell 5.1. Le fichier `kraya.db` est généré par les scripts et n'est pas versionné.
* **Formats normalisés :** dates en `AAAA-MM-JJ`, montants en centimes entiers (`INT`), immatriculations au format `12345-A-6` et téléphones au format `06XXXXXXXX`.
* **Volume de données (`seed.sql`) :** 10 clients, 6 véhicules, 23 réservations, 18 paiements et 9 entretiens, au-dessus des minimums demandés (8 clients, 6 véhicules, 20 réservations, 12 paiements et 8 entretiens).
* **Organisation des requêtes :** requêtes numérotées et commentées dans `sql/queries.sql` (`-- Q1` à `-- Q10`), exécutées en lot avec `.read sql/queries.sql`.
* **Versioning Git :** une branche par user story, fusionnée dans `main` par pull request, avec des commits progressifs (`feat(us05): ...`, `fix: ...`, `docs: ...`) pour garder un historique clair et traçable.

---

## 2. Modélisation

![ERD de la base Kraya](docs/erd.png)

### Entités et attributs

| Entité | Attributs et types | Clé primaire |
|---|---|---|
| `client` | `id` (INT), `nom` (VARCHAR), `prenom` (VARCHAR), `telephone` (VARCHAR, UNIQUE), `email` (VARCHAR, NULL), `ville` (VARCHAR), `date_permis` (DATE) | `id` |
| `vehicule` | `id` (INT), `immatriculation` (VARCHAR, UNIQUE), `marque` (VARCHAR), `modele` (VARCHAR), `annee` (INT), `carburant` (VARCHAR), `couleur` (VARCHAR), `prix_jour` (INT), `kilometrage` (INT) | `id` |
| `reservation` | `id` (INT), `client_id` (INT, FK), `vehicule_id` (INT, FK), `date_debut` (DATE), `date_fin` (DATE), `prix_jour_applique` (INT), `caution` (INT), `statut` (VARCHAR), `date_creation` (DATE) | `id` |
| `paiement` | `id` (INT), `reservation_id` (INT, FK), `date_paiement` (DATE), `montant` (INT), `mode` (VARCHAR) | `id` |
| `entretien` | `id` (INT), `vehicule_id` (INT, FK), `type_entretien` (VARCHAR), `date_prevue` (DATE), `date_realisee` (DATE, NULL), `cout` (INT) | `id` |

### Relations et cardinalités

| Relation | Cardinalité | Clé étrangère | Suppression |
|---|---|---|---|
| `client` -> `reservation` | 1:N | `reservation.client_id` -> `client.id` | RESTRICT |
| `vehicule` -> `reservation` | 1:N | `reservation.vehicule_id` -> `vehicule.id` | RESTRICT |
| `reservation` -> `paiement` | 1:N | `paiement.reservation_id` -> `reservation.id` | CASCADE |
| `vehicule` -> `entretien` | 1:N | `entretien.vehicule_id` -> `vehicule.id` | RESTRICT |

La table `reservation` joue le rôle de table d'association (table pivot) entre `client` et `vehicule` et porte les attributs spécifiques à chaque location (`date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation`).

**Types :** les types ci-dessus sont les types logiques du modèle. Dans SQLite (`schema.sql`), `INT` devient `INTEGER`, et `VARCHAR` et `DATE` deviennent `TEXT` (les dates sont stockées au format `AAAA-MM-JJ` et contrôlées par `CHECK`).

### Correspondance des colonnes CSV vers le modèle (US-01)

Chaque colonne des cinq fichiers CSV est soit rattachée à un attribut du modèle, soit écartée avec sa raison : aucune n'est ignorée. Les décisions sur les lignes (doublons, valeurs invalides) sont détaillées dans la section 5.

| Fichier | Colonne CSV | Devient | Décision |
|---|---|---|---|
| `clients_brut.csv` | `ref_carnet` | `client.id` | Remplacée par une clé technique ; la référence du cahier papier n'est pas conservée. |
| `clients_brut.csv` | `nom` | `client.nom` | Conservée. |
| `clients_brut.csv` | `prenom` | `client.prenom` | Conservée. |
| `clients_brut.csv` | `telephone` | `client.telephone` | Conservée (UNIQUE, format `06XXXXXXXX`). |
| `clients_brut.csv` | `email` | `client.email` | Conservée (facultative, NULL autorisé). |
| `clients_brut.csv` | `ville` | `client.ville` | Conservée. |
| `clients_brut.csv` | `date_permis` | `client.date_permis` | Conservée (format `AAAA-MM-JJ`). |
| `clients_brut.csv` | `source` | aucun | Écartée : provenance de la fiche dans le cahier, sans entité associée. |
| `clients_brut.csv` | `remarque` | aucun | Écartée : texte libre, hors modèle. |
| `vehicules_brut.csv` | `immatriculation` | `vehicule.immatriculation` | Conservée (UNIQUE, format `12345-A-6`). |
| `vehicules_brut.csv` | `marque` | `vehicule.marque` | Conservée. |
| `vehicules_brut.csv` | `modele` | `vehicule.modele` | Conservée. |
| `vehicules_brut.csv` | `annee` | `vehicule.annee` | Conservée. |
| `vehicules_brut.csv` | `carburant` | `vehicule.carburant` | Conservée. |
| `vehicules_brut.csv` | `couleur` | `vehicule.couleur` | Conservée. |
| `vehicules_brut.csv` | `prix_jour_centimes` | `vehicule.prix_jour` | Renommée ; déjà en centimes. |
| `vehicules_brut.csv` | `kilometrage` | `vehicule.kilometrage` | Conservée. |
| `reservations_brut.csv` | `ref` | `reservation.id` | Remplacée par une clé technique. |
| `reservations_brut.csv` | `telephone_client` | `reservation.client_id` | Sert à retrouver le client à l'import, puis écartée : redondante avec la clé étrangère. |
| `reservations_brut.csv` | `immatriculation` | `reservation.vehicule_id` | Sert à retrouver le véhicule à l'import, puis écartée : redondante avec la clé étrangère. |
| `reservations_brut.csv` | `date_debut` | `reservation.date_debut` | Conservée (format `AAAA-MM-JJ`). |
| `reservations_brut.csv` | `date_fin` | `reservation.date_fin` | Conservée (format `AAAA-MM-JJ`). |
| `reservations_brut.csv` | `prix_jour_centimes` | `reservation.prix_jour_applique` | Renommée ; prix figé au moment de la réservation. |
| `reservations_brut.csv` | `caution_centimes` | `reservation.caution` | Renommée ; déjà en centimes. |
| `reservations_brut.csv` | `statut` | `reservation.statut` | Conservée (valeurs contrôlées par `CHECK`). |
| `reservations_brut.csv` | `note` | aucun | Écartée : texte libre, hors modèle. |
| `paiements_brut.csv` | `ref` | `paiement.id` | Remplacée par une clé technique. |
| `paiements_brut.csv` | `ref_reservation` | `paiement.reservation_id` | Devient la clé étrangère vers `reservation`. |
| `paiements_brut.csv` | `date_paiement` | `paiement.date_paiement` | Conservée (format `AAAA-MM-JJ`). |
| `paiements_brut.csv` | `montant` | `paiement.montant` | Conservée, en centimes entiers. |
| `paiements_brut.csv` | `mode` | `paiement.mode` | Conservée (valeurs contrôlées par `CHECK`). |
| `entretiens_brut.csv` | `ref` | `entretien.id` | Remplacée par une clé technique. |
| `entretiens_brut.csv` | `immatriculation` | `entretien.vehicule_id` | Sert à retrouver le véhicule à l'import, puis écartée : redondante avec la clé étrangère. |
| `entretiens_brut.csv` | `type` | `entretien.type_entretien` | Renommée. |
| `entretiens_brut.csv` | `date_prevue` | `entretien.date_prevue` | Conservée (format `AAAA-MM-JJ`). |
| `entretiens_brut.csv` | `date_realisee` | `entretien.date_realisee` | Conservée (NULL tant que l'entretien n'est pas fait). |
| `entretiens_brut.csv` | `cout_centimes` | `entretien.cout` | Renommée ; déjà en centimes. |
| `entretiens_brut.csv` | `detail` | aucun | Écartée : texte libre, hors modèle. |

---

## 3. Choix de modélisation et règles de gestion

Les trois choix demandés par l'US-01 sont les points 1 (table pivot), 2 (clé étrangère) et 3 (contrainte `CHECK`) ; les points 4 à 6 les complètent.

1. **Table pivot `reservation` (relation N:N entre `client` et `vehicule`) :**
   * *Choix :* un client peut louer plusieurs véhicules et un véhicule est loué par plusieurs clients au fil du temps (relation N:N). Elle est résolue par la table `reservation`, qui contient `client_id` et `vehicule_id` et porte les attributs propres à chaque location (`date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation`).
   * *Pourquoi :* une relation N:N ne peut pas être stockée directement entre deux tables. La table pivot évite de dupliquer les informations du client ou du véhicule dans chaque location, et sert de point d'attache aux paiements (une réservation peut être payée en plusieurs fois).

2. **Clés techniques et clés étrangères (RG-01, RG-02, RG-03, RG-06, RG-13, RG-17) :**
   * Chaque table possède une clé primaire technique `id` ; les jointures utilisent `client_id`, `vehicule_id` et `reservation_id` plutôt que les références du cahier papier (`ref_carnet`, `ref`), le téléphone ou l'immatriculation.
   * Cela protège l'intégrité référentielle et évite de dupliquer des informations modifiables.

3. **Contraintes `CHECK` et contrôles multi-lignes (RG-04, RG-07 à RG-12, RG-14, RG-16, RG-18) :**
   * Les contraintes `CHECK` encadrent les règles sur une ligne : `prix_jour` et `prix_jour_applique` entre `20000` et `80000`, `caution` entre `0` et `500000`, `montant > 0`, `cout >= 0`, `date_fin > date_debut`, `statut` par défaut `'en_attente'` parmi les valeurs autorisées, et `mode` parmi `'especes'`, `'carte'`, `'virement'`.
   * Les règles impliquant plusieurs lignes, comme l'absence de chevauchement des réservations d'un même véhicule hors `annulee` (RG-12) ou l'interdiction pour un client d'avoir deux réservations commençant le même jour (RG-11), ne s'expriment pas en `CHECK` : elles sont vérifiées par les requêtes de contrôle de la section 7.

4. **Suppression et conservation de l'historique (RG-05, RG-15) :**
   * `RESTRICT` sur `client` et `vehicule` empêche de perdre l'historique des locations et entretiens si un enregistrement est référencé (RG-05).
   * `ON DELETE CASCADE` sur `paiement.reservation_id` supprime les paiements liés lorsqu'une réservation est supprimée (RG-15). En pratique, privilégier le statut `annulee` évite de perdre la trace financière.

5. **Montants en centimes et dates `AAAA-MM-JJ` :**
   * Les montants sont stockés en centimes entiers (`35000` pour `350,00 DH`) et les dates en `AAAA-MM-JJ` pour éviter les erreurs d'arrondi et faciliter les calculs.

6. **Définitions retenues pour les requêtes :**
   * **Disponibilité (Q1) :** une réservation `en_attente`, `confirmee` ou `en_cours` bloque le véhicule ; `annulee` et `terminee` ne le bloquent pas.
   * **Chiffre d'affaires (Q3) :** calculé sur le montant des réservations validées (`confirmee`, `en_cours`, `terminee`), soit le nombre de jours (`date_fin - date_debut`) multiplié par `prix_jour_applique`. Chaque réservation est attribuée au mois de sa `date_debut`. Le montant réellement encaissé est traité séparément en Q8.
   * **Nombre de réservations par client (Q7) :** toutes les réservations comptent, même annulées.
   * **Locations d'un véhicule (Q10) :** les réservations annulées ne comptent pas ; en cas d'égalité, le véhicule au plus petit `id` passe en premier.

---

## 4. Contraintes d'intégrité

| Table | Contrainte | Type | Règle de gestion |
|---|---|---|---|
| `client` | `id` | PK | RG-02 |
| `client` | `nom`, `prenom`, `telephone`, `ville`, `date_permis` | NOT NULL | RG-01, RG-02 |
| `client` | `email` | NULL autorisé | RG-01 |
| `client` | `telephone` | UNIQUE + CHECK (`06XXXXXXXX`) | RG-01 |
| `vehicule` | `id` | PK | RG-03 |
| `vehicule` | `immatriculation`, `marque`, `modele`, `annee`, `carburant`, `couleur`, `prix_jour`, `kilometrage` | NOT NULL | RG-03, RG-04 |
| `vehicule` | `immatriculation` | UNIQUE + CHECK (`12345-A-6`) | RG-03 |
| `vehicule` | `prix_jour` | CHECK (`prix_jour BETWEEN 20000 AND 80000`) | RG-04 |
| `vehicule` | `kilometrage` | CHECK (`kilometrage >= 0`) | RG-04 |
| `vehicule` | `annee` | CHECK (`annee BETWEEN 1990 AND 2026`) | RG-03 |
| `reservation` | `id` | PK | RG-06 |
| `reservation` | `client_id`, `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-05, RG-06 |
| `reservation` | `date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation` | NOT NULL | RG-06 à RG-10 |
| `reservation` | `date_fin` | CHECK (`date_fin > date_debut`) | RG-07 |
| `reservation` | `prix_jour_applique` | CHECK (`prix_jour_applique BETWEEN 20000 AND 80000`) | RG-08 |
| `reservation` | `caution` | CHECK (`caution BETWEEN 0 AND 500000`) | RG-09 |
| `reservation` | `statut` | DEFAULT `'en_attente'`, CHECK (`statut IN ('en_attente','confirmee','en_cours','terminee','annulee')`) | RG-10 |
| `reservation` | Pas de chevauchement par véhicule, pas deux réservations le même jour pour un client | Requêtes de contrôle (section 7) | RG-11, RG-12 |
| `paiement` | `id` | PK | RG-13 |
| `paiement` | `reservation_id` | FK, NOT NULL (`ON DELETE CASCADE`) | RG-13, RG-15 |
| `paiement` | `date_paiement`, `montant`, `mode` | NOT NULL | RG-13, RG-14, RG-16 |
| `paiement` | `montant` | CHECK (`montant > 0`) | RG-14 |
| `paiement` | `mode` | CHECK (`mode IN ('especes','carte','virement')`) | RG-16 |
| `entretien` | `id` | PK | RG-17 |
| `entretien` | `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-05, RG-17 |
| `entretien` | `type_entretien`, `date_prevue`, `cout` | NOT NULL | RG-17, RG-18 |
| `entretien` | `date_realisee` | NULL autorisé (vide tant que l'entretien n'est pas fait) | RG-18 |
| `entretien` | `cout` | CHECK (`cout >= 0`) | RG-18 |

Les dates sont validées par `CHECK (date(x) IS x)`, qui refuse les dates mal écrites ou impossibles (par exemple `2026-02-30`).

---

## 5. Nettoyage des données brutes

| Fichier | Anomalie repérée | Décision | Justification |
|---|---|---|---|
| `clients_brut.csv` | Colonnes `ref_carnet`, `source`, `remarque` | Écartée | Hors entité `client` ; l'absence de location se déduit par `LEFT JOIN`. |
| `clients_brut.csv` | Ligne `C03b` (Mehdi Ouazzani) : doublon de `C03` et téléphone `#########` | Écartée | Doublon et numéro invalide violant format et unicité (RG-01). |
| `vehicules_brut.csv` | Colonne `prix_jour_centimes` | Renommée `prix_jour` | Alignement sur l'entité `vehicule` ; valeurs déjà en centimes. |
| `vehicules_brut.csv` | Aucune autre anomalie (6 lignes vérifiées) | Aucune action | Immatriculations uniques au format `12345-A-6`, prix entre 25000 et 60000 (dans `[20000, 80000]`), années et kilométrages cohérents. |
| `reservations_brut.csv` | Colonne `telephone_client` | Écartée | Redondante avec `client_id` ; évite les incohérences si le numéro change. |
| `reservations_brut.csv` | Colonne `note` | Écartée | Texte libre hors modélisation. |
| `reservations_brut.csv` | `R023` : doublon de `R014` | Écartée | Évite la duplication d'une même réservation. |
| `reservations_brut.csv` | `R025` : `date_debut` (12/11/2026) postérieure à `date_fin` (09/11/2026) | Écartée | Rejetée par cohérence des dates (RG-07) ; aucune date inventée. |
| `reservations_brut.csv` | `R005` : caution absente | Corrigée (`caution = 0`) | `caution` est `NOT NULL` et `0` respecte RG-09 ; point à signaler au gérant. |
| `reservations_brut.csv` | Dates au format `JJ/MM/AAAA` | Corrigée | Converties en `AAAA-MM-JJ`. |
| `paiements_brut.csv` | Ligne `P18` : montant `400 DH` | Corrigée | Converti en `40000` centimes (`INT`). |
| `paiements_brut.csv` | Dates au format `JJ/MM/AAAA` | Corrigée | Converties en `AAAA-MM-JJ`. |
| `entretiens_brut.csv` | Colonne `detail` | Écartée | Texte libre hors entité `entretien`. |
| `entretiens_brut.csv` | Ligne `E10` (`assurance`, coût `0`) | Écartée | Ne correspond pas à un entretien mécanique (RG-17). |

---

## 6. Requêtes implémentées — US-05 et US-06 (`sql/queries.sql`)

* **Q1 — Véhicules disponibles aujourd'hui :** sous-requête dans `reservation` sur les statuts actifs (`en_attente`, `confirmee`, `en_cours`) avec `date('now') BETWEEN date_debut AND date_fin`, exclue via `WHERE id NOT IN (...)` sur `vehicule`.

  Résultat observé le 2026-12-17 : les véhicules 2, 4, 5 et 6 sont disponibles (les véhicules 1 et 3 sont réservés).

  ![Résultat Q1](docs/captures/q1.png)

* **Q2 — Réservations d'un client (ex. `client_id = 1`) :** jointures `JOIN` entre `reservation`, `client` et `vehicule` avec `WHERE c.id = 1` et tri par `date_debut`.

  Résultat : 3 réservations de Karim El Amrani (réservations 1, 7 et 14).

  ![Résultat Q2](docs/captures/q2.png)

* **Q3 — Chiffre d'affaires et volume par mois :** regroupement par mois (`strftime('%Y-%m', date_debut)`) via `GROUP BY mois` sur les statuts `confirmee`, `en_cours` et `terminee`, avec `COUNT(*)` et somme des jours loués multipliés par `prix_jour_applique` (en centimes et en DH).

  Résultat : 2026-09 : 1 134 000 ; 2026-10 : 815 000 ; 2026-11 : 500 000 ; 2026-12 : 1 300 000 ; 2027-01 : 180 000 centimes. Le total correspond aux 19 réservations `confirmee`, `en_cours` et `terminee`.

  ![Résultat Q3](docs/captures/q3.png)

* **Q4 — Clients sans réservation :** `LEFT JOIN` de `client` vers `reservation` filtré par `WHERE r.id IS NULL`.

  Résultat : un seul client, Anas Bouzid (`id = 10`).

  ![Résultat Q4](docs/captures/q4.png)

* **Q5 — Véhicules au-dessus du prix moyen :** comparaison `prix_jour > (SELECT AVG(prix_jour) FROM vehicule)` triée par `prix_jour DESC`.

  Résultat : la Corolla Hybride (60000) et le Duster (45000), la moyenne étant d'environ 37167.

  ![Résultat Q5](docs/captures/q5.png)

* **Q6 — Nombre de réservations par statut :** regroupement par `statut` avec `COUNT(*)` trié par volume décroissant (`ORDER BY nb_reservations DESC`).

  Résultat : `terminee` 13, `en_cours` 3, `confirmee` 3, `en_attente` 2, `annulee` 2, soit 23 réservations.

  ![Résultat Q6](docs/captures/q6.png)

* **Q7 — Clients avec plus de 2 réservations :** jointure `JOIN` entre `client` et `reservation`, regroupement par client avec `HAVING COUNT(r.id) > 2` et tri décroissant.

  Résultat : Omar Tahiri (4), Karim El Amrani (3), Sara Benali (3) et Youssra Ait Brahim (3).

  ![Résultat Q7](docs/captures/q7.png)

* **Q8 — Montant encaissé par véhicule (en centimes et en DH) :** `LEFT JOIN` de `vehicule` vers `reservation` et `paiement`, somme sécurisée par `COALESCE(SUM(p.montant), 0)` en centimes et division par `100.0` pour le montant en DH.

  Résultat : la Corolla Hybride a encaissé le plus (12 200 DH). La somme des six véhicules vaut 2 889 000 centimes, soit le total exact de la table `paiement`.

  ![Résultat Q8](docs/captures/q8.png)

* **Q9 — Entretiens prévus dans les 30 prochains jours (non réalisés) :** jointure `entretien` et `vehicule` filtrée sur `date_realisee IS NULL` et `date_prevue BETWEEN date('now') AND date('now', '+30 days')`, triée par `date_prevue`.

  Résultat observé le 2026-12-17 : contrôle technique de la 208 (2026-12-28), vidange de la Logan (2027-01-02) et courroie de distribution de l'Accent (2027-01-08).

  ![Résultat Q9](docs/captures/q9.png)

* **Q10 — Top 3 des véhicules les plus loués (hors annulées) :** jointure `vehicule` et `reservation` avec `WHERE r.statut <> 'annulee'`, comptage `COUNT(r.id)` trié par `nb_locations DESC` (puis `v.id`) et limité à `3` (`LIMIT 3`).

  ![Résultat Q10](docs/captures/q10.png)

---

## 7. Contrôles des règles RG-11 et RG-12

Ces deux règles portent sur plusieurs lignes et ne peuvent pas s'écrire en `CHECK`. Elles sont vérifiées par deux requêtes de contrôle, placées à la fin de `sql/queries.sql`. **Un résultat vide signifie que la règle est respectée.**

* **RG-12 — Pas de chevauchement sur un même véhicule :** auto-jointure de `reservation` sur le même `vehicule_id`, hors réservations `annulee`, avec `a.date_debut < b.date_fin AND b.date_debut < a.date_fin`.
* **RG-11 — Pas deux réservations le même jour pour un client :** regroupement par `client_id` et `date_debut` avec `HAVING COUNT(*) > 1`.

![Contrôles RG-11 et RG-12](docs/captures/controles.png)

### Vérifications de la base

![Les 5 tables](docs/captures/tables.png)

![Nombre de lignes par table](docs/captures/comptage.png)

![Insertion refusée par un CHECK](docs/captures/contrainte.png)

---

## 8. Comment exécuter le projet

Depuis Windows PowerShell, à la racine du dépôt :

```powershell
Remove-Item kraya.db -ErrorAction SilentlyContinue
sqlite3 kraya.db ".read sql/schema.sql"
sqlite3 kraya.db ".read sql/seed.sql"
sqlite3 -header -column kraya.db ".read sql/queries.sql"
```

1. La première commande supprime l'ancienne base pour repartir de zéro.
2. `schema.sql` crée les 5 tables avec leurs contraintes.
3. `seed.sql` insère les données nettoyées.
4. `queries.sql` exécute les 10 requêtes et les contrôles, dans l'ordre.

Les clés étrangères sont activées dans `schema.sql` par `PRAGMA foreign_keys = ON;`. Pour vérifier qu'aucune n'est cassée : `sqlite3 kraya.db "PRAGMA foreign_key_check;"` (aucune ligne attendue).

---

## 9. Structure du dépôt

```text
kraya-starter/
├── README.md                      <- documentation complète du projet
├── .gitignore                     <- ignore kraya.db
├── data/                          <- fichiers CSV bruts d'origine
│   ├── clients_brut.csv
│   ├── vehicules_brut.csv
│   ├── reservations_brut.csv
│   ├── paiements_brut.csv
│   └── entretiens_brut.csv
├── docs/
│   ├── erd.png                    <- schéma entité-association
│   └── captures/                  <- captures des résultats (q1.png à q10.png, etc.)
└── sql/
    ├── schema.sql                 <- création des tables et contraintes d'intégrité
    ├── seed.sql                   <- insertion des données nettoyées
    └── queries.sql                <- requêtes d'analyse et de contrôle
```

`kraya.db` (base SQLite locale) est générée par les scripts et n'est pas versionnée.
