# Kraya — Modélisation, Nettoyage et Requêtes SQL

## 1. Environnement et méthode de travail

* **Base et outils :** base `kraya.db` construite à partir de `sql/schema.sql` et `sql/seed.sql`, interrogée via `sqlite3` depuis Windows PowerShell 5.1.
* **Formats normalisés :** dates en `AAAA-MM-JJ`, montants en centimes entiers (`INT`), immatriculations au format `12345-A-6` et téléphones au format `06XXXXXXXX`.
* **Volume de données (`seed.sql`) :** respect des minimums demandés (8 clients, 6 véhicules, 20 réservations, 12 paiements et 8 entretiens cohérents).
* **Organisation des requêtes :** requêtes numérotées et commentées dans `sql/queries.sql` (`-- Q1` à `-- Q5`), exécutées en lot avec `.read sql/queries.sql`.
* **Versioning Git :** commits progressifs et atomiques (`feat(queries): ...`, `docs(readme): ...`) pour garder un historique clair et traçable.

---

## 2. Modélisation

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

La table `reservation` joue le rôle de table d'association entre `client` et `vehicule` et porte les attributs spécifiques à chaque location (`date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation`).

---

## 3. Choix de modélisation et règles de gestion

1. **Clés techniques et clés étrangères (RG-01, RG-02, RG-03, RG-06, RG-13, RG-17) :**
   * Chaque table possède une clé primaire technique `id` ; les jointures utilisent `client_id`, `vehicule_id` et `reservation_id` plutôt que les références du cahier papier (`ref_carnet`, `ref`), le téléphone ou l'immatriculation.
   * Cela protège l'intégrité référentielle et évite de dupliquer des informations modifiables.

2. **Contraintes `CHECK` et contrôles multi-lignes (RG-04, RG-07 à RG-12, RG-14, RG-16, RG-18) :**
   * Les contraintes `CHECK` encadrent les règles sur une ligne : `prix_jour` et `prix_jour_applique` entre `20000` et `80000`, `caution` entre `0` et `500000`, `montant > 0`, `cout >= 0`, `date_fin > date_debut`, `statut` par défaut `'en_attente'` parmi les valeurs autorisées, et `mode` parmi `'especes'`, `'carte'`, `'virement'`.
   * Les règles impliquant plusieurs lignes — comme l'absence de chevauchement des réservations d'un même véhicule hors `annulee` (RG-12) ou l'interdiction pour un client d'avoir deux réservations commençant le même jour (RG-11) — sont vérifiées par requêtes de contrôle.

3. **Suppression et conservation de l'historique (RG-05, RG-15) :**
   * `RESTRICT` sur `client` et `vehicule` empêche de perdre l'historique des locations et entretiens si un enregistrement est référencé (RG-05).
   * `ON DELETE CASCADE` sur `paiement.reservation_id` supprime les paiements liés lorsqu'une réservation est supprimée (RG-15). En pratique, privilégier le statut `annulee` évite de perdre la trace financière.

4. **Montants en centimes, dates et définition du chiffre d'affaires :**
   * Les montants sont stockés en centimes entiers (`35000` pour `350,00 DH`) et les dates en `AAAA-MM-JJ` pour éviter les erreurs d'arrondi et faciliter les calculs.
   * Le cahier des charges définit le chiffre d'affaires mensuel à partir des paiements encaissés selon `date_paiement` ; dans **Q3**, le calcul mensuel a été établi sur le montant théorique des réservations validées (`confirmee`, `en_cours`, `terminee`) selon `date_debut`, choix documenté ici pour transparence.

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
| `vehicule` | `annee` | CHECK (année plausible, ex. `BETWEEN 1990 AND 2026`) | RG-03 |
| `reservation` | `id` | PK | RG-06 |
| `reservation` | `client_id`, `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-05, RG-06 |
| `reservation` | `date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation` | NOT NULL | RG-06 à RG-10 |
| `reservation` | `date_fin` | CHECK (`date_fin > date_debut`) | RG-07 |
| `reservation` | `prix_jour_applique` | CHECK (`prix_jour_applique BETWEEN 20000 AND 80000`) | RG-08 |
| `reservation` | `caution` | CHECK (`caution BETWEEN 0 AND 500000`) | RG-09 |
| `reservation` | `statut` | DEFAULT `'en_attente'`, CHECK (`statut IN ('en_attente','confirmee','en_cours','terminee','annulee')`) | RG-10 |
| `reservation` | Pas de chevauchement par véhicule / même jour par client | Requêtes de contrôle | RG-11, RG-12 |
| `paiement` | `id` | PK | RG-13 |
| `paiement` | `reservation_id` | FK, NOT NULL (`ON DELETE CASCADE`) | RG-13, RG-15 |
| `paiement` | `date_paiement`, `montant`, `mode` | NOT NULL | RG-13, RG-14, RG-16 |
| `paiement` | `montant` | CHECK (`montant > 0`) | RG-14 |
| `paiement` | `mode` | CHECK (`mode IN ('especes','carte','virement')`) | RG-16 |
| `entretien` | `id` | PK | RG-17 |
| `entretien` | `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-05, RG-17 |
| `entretien` | `type_entretien`, `date_prevue`, `cout` | NOT NULL | RG-17, RG-18 |
| `entretien` | `date_realisee` | NULL autorisé | RG-18 |
| `entretien` | `cout` | CHECK (`cout >= 0`) | RG-18 |

---

## 5. Nettoyage des données brutes

| Fichier | Anomalie repérée | Décision | Justification |
|---|---|---|---|
| `clients_brut.csv` | Colonnes `ref_carnet`, `source`, `remarque` | Écartée | Hors entité `client` ; l'absence de location se déduit par `LEFT JOIN`. |
| `clients_brut.csv` | Ligne `C03b` (Mehdi Ouazzani) : doublon de `C03` et téléphone `#########` | Écartée | Doublon et numéro invalide violant format et unicité (RG-01). |
| `vehicules_brut.csv` | Colonne `prix_jour_centimes` | Renommée `prix_jour` | Alignement sur `vehicule` (valeurs déjà en centimes dans `[20000, 80000]`, immatriculations uniques au format `12345-A-6`). |
| `reservations_brut.csv` | Colonne `telephone_client` | Écartée | Redondante avec `client_id` ; évite les incohérences. |
| `reservations_brut.csv` | Colonne `note` | Écartée | Texte libre hors modélisation. |
| `reservations_brut.csv` | `R023` : doublon de `R014` | Écartée | Évite la duplication d'une même réservation. |
| `reservations_brut.csv` | `R025` : `date_debut` (12/11/2026) postérieure à `date_fin` (09/11/2026) | Écartée | Rejetée par cohérence des dates (RG-07) ; aucune date inventée. |
| `reservations_brut.csv` | `R005` : caution absente | Corrigée (`caution = 0`) | `caution` est `NOT NULL` et `0` respecte RG-09 ; point signalé. |
| `reservations_brut.csv` | Dates au format `JJ/MM/AAAA` (si présentes) | Corrigée | Converties en `AAAA-MM-JJ`. |
| `paiements_brut.csv` | Ligne `P18` : montant `400 DH` | Corrigée | Converti en `40000` centimes (`INT`). |
| `paiements_brut.csv` | Dates au format `JJ/MM/AAAA` | Corrigée | Converties en `AAAA-MM-JJ`. |
| `entretiens_brut.csv` | Colonne `detail` | Écartée | Texte libre hors entité `entretien`. |
| `entretiens_brut.csv` | Ligne `E10` (`assurance`, coût `0`) | Écartée | Ne correspond pas à un entretien mécanique (RG-17). |

---

## 6. Requêtes implémentées — US-05 (`sql/queries.sql`)

* **Q1 — Véhicules disponibles aujourd'hui :** sous-requête dans `reservation` sur les statuts actifs (`en_attente`, `confirmee`, `en_cours`) avec `date('now') BETWEEN date_debut AND date_fin`, exclue via `WHERE id NOT IN (...)` sur `vehicule`.
* **Q2 — Réservations d'un client (ex. `client_id = 1`) :** jointures `JOIN` entre `reservation`, `client` et `vehicule` avec `WHERE c.id = 1` et tri par `date_debut`.
* **Q3 — Chiffre d'affaires et volume par mois :** regroupement par mois (`strftime('%Y-%m', date_debut)`) via `GROUP BY mois` sur les statuts `confirmee`, `en_cours` et `terminee`, avec `COUNT(*)` et somme des jours loués multipliés par `prix_jour_applique` (en centimes et en DH).
* **Q4 — Clients sans réservation :** `LEFT JOIN` de `client` vers `reservation` filtré par `WHERE r.id IS NULL`.
* **Q5 — Véhicules au-dessus du prix moyen :** comparaison `prix_jour > (SELECT AVG(prix_jour) FROM vehicule)` triée par `prix_jour DESC`.
- **Q6 — Nombre de réservations par statut :** regroupement par `statut` avec `COUNT(*)` trié par volume décroissant (`ORDER BY nb_reservations DESC`).
- **Q7 — Clients avec plus de 2 réservations :** jointure `JOIN` entre `client` et `reservation`, regroupement par client avec `HAVING COUNT(r.id) > 2` et tri décroissant.
- **Q8 — Montant encaissé par véhicule (en centimes et en DH) :** `LEFT JOIN` de `vehicule` vers `reservation` et `paiement`, somme sécurisée par `COALESCE(SUM(p.montant), 0)` en centimes et division par `100.0` pour le montant en DH.
- **Q9 — Entretiens prévus dans les 30 prochains jours (non réalisés) :** jointure `entretien` et `vehicule` filtrée sur `date_realisee IS NULL` et `date_prevue BETWEEN date('now') AND date('now', '+30 days')`, triée par `date_prevue`.
- **Q10 — Top 3 des véhicules les plus loués (hors annulées) :** jointure `vehicule` et `reservation` avec `WHERE r.statut <> 'annulee'`, comptage `COUNT(r.id)` trié par `nb_locations DESC` (puis `v.id`) et limité à `3` (`LIMIT 3`).

---

## 7. Structure du dépôt

```text
kraya-starter/
├── README.md                      ← documentation complète du projet
├── data/                          ← fichiers CSV bruts d'origine
│   ├── clients_brut.csv
│   ├── vehicules_brut.csv
│   ├── reservations_brut.csv
│   ├── paiements_brut.csv
│   └── entretiens_brut.csv
├── sql/
│   ├── schema.sql                 ← création des tables et contraintes d'intégrité
│   ├── seed.sql                   ← insertion des données nettoyées
│   └── queries.sql                ← requêtes d'analyse et de vérification
└── kraya.db                       ← base de données SQLite locale (fichier binaire)