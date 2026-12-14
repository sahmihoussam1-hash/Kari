## 3. Modélisation

### Entités et attributs

| Entité | Attributs et types | Clé primaire |
|---|---|---|
| client | `id` (INT), `nom` (VARCHAR), `prenom` (VARCHAR), `telephone` (VARCHAR, UNIQUE), `email` (VARCHAR, NULL), `ville` (VARCHAR), `date_permis` (DATE) | `id` |
| vehicule | `id` (INT), `immatriculation` (VARCHAR, UNIQUE), `marque` (VARCHAR), `modele` (VARCHAR), `annee` (INT), `carburant` (VARCHAR), `couleur` (VARCHAR), `prix_jour` (INT), `kilometrage` (INT) | `id` |
| reservation | `id` (INT), `client_id` (INT, FK), `vehicule_id` (INT, FK), `date_debut` (DATE), `date_fin` (DATE), `prix_jour_applique` (INT), `caution` (INT), `statut` (VARCHAR), `date_creation` (DATE) | `id` |
| paiement | `id` (INT), `reservation_id` (INT, FK), `date_paiement` (DATE), `montant` (INT), `mode` (VARCHAR) | `id` |
| entretien | `id` (INT), `vehicule_id` (INT, FK), `type_entretien` (VARCHAR), `date_prevue` (DATE), `date_realisee` (DATE, NULL), `cout` (INT) | `id` |

### Relations et cardinalités

| Relation | Cardinalité | Clé étrangère |
|---|---|---|
| client → reservation | 1:N | `reservation.client_id` → `client.id` |
| vehicule → reservation | 1:N | `reservation.vehicule_id` → `vehicule.id` |
| reservation → paiement | 1:N | `paiement.reservation_id` → `reservation.id` (`ON DELETE CASCADE`) |
| vehicule → entretien | 1:N | `entretien.vehicule_id` → `vehicule.id` |

*Note sur la relation client ↔ véhicule et table pivot :* le lien entre `client` et `vehicule` est porté par la table `reservation` (qui contient les dates, la caution et le statut). Si une relation plusieurs-à-plusieurs (`N:N`) pure devait s'ajouter (par exemple rattacher plusieurs options/équipements à plusieurs véhicules), elle passerait par une table pivot dédiée.

## 4. Choix de modélisation (au moins 3, justifiés)

1. **Choix :** Utiliser des clés primaires techniques (`id`) et des clés étrangères (`client_id`, `vehicule_id`, `reservation_id`) à la place des références papier (`ref_carnet`, `ref`), du téléphone ou de l'immatriculation dans les tables liées. **Pourquoi :** Cela garantit l'intégrité référentielle et évite de dupliquer le numéro de téléphone dans `reservation`.
2. **Choix :** Ajouter des contraintes `CHECK` sur les montants en centimes, les statuts/modes et `date_fin > date_debut`, et vérifier les chevauchements de dates (`RG-12`) via une requête dédiée. **Pourquoi :** Les règles métier (`prix_jour` entre `20000` et `80000`, `caution` entre `0` et `500000`, `montant > 0`, `cout >= 0`, statuts et modes autorisés) sont contrôlées dès l'insertion, tandis qu'une requête contrôle les chevauchements entre deux lignes de réservation.
3. **Choix :** Refuser la suppression d'un véhicule référencé (`RG-05`) mais supprimer les paiements liés si une réservation est supprimée (`RG-15`, `ON DELETE CASCADE`). **Pourquoi :** On préserve l'historique des locations d'un véhicule tout en évitant des paiements orphelins sans réservation.
4. **Choix :** Stocker les montants en centimes entiers (`INT`) et les dates au format `AAAA-MM-JJ` (`DATE`). **Pourquoi :** Cela évite les erreurs d'arrondi et permet des calculs fiables (chiffre d'affaires mensuel, disponibilités, entretiens à venir).

## 5. Contraintes d'intégrité

| Table | Contrainte | Type (PK, FK, NOT NULL, UNIQUE, DEFAULT, CHECK) | Règle de gestion |
|---|---|---|---|
| client | `id`, `nom`, `prenom`, `telephone`, `ville`, `date_permis` | PK, NOT NULL | RG-02 |
| client | `telephone` | UNIQUE (format `06XXXXXXXX`) | RG-01 |
| vehicule | `id`, `immatriculation`, `marque`, `modele`, `annee`, `carburant`, `couleur`, `prix_jour`, `kilometrage` | PK, NOT NULL | RG-03, RG-04 |
| vehicule | `immatriculation` | UNIQUE (format `12345-A-6`) | RG-03 |
| vehicule | `prix_jour` | CHECK (`prix_jour BETWEEN 20000 AND 80000`) | RG-04 |
| reservation | `id`, `client_id`, `vehicule_id`, `date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation` | PK, FK, NOT NULL | RG-06, RG-08, RG-09, RG-10 |
| reservation | `date_fin` | CHECK (`date_fin > date_debut`) | RG-07 |
| reservation | `prix_jour_applique` | CHECK (`prix_jour_applique BETWEEN 20000 AND 80000`) | RG-08 |
| reservation | `caution` | CHECK (`caution BETWEEN 0 AND 500000`) | RG-09 |
| reservation | `statut` | DEFAULT `'en_attente'`, CHECK (`statut IN ('en_attente','confirmee','en_cours','terminee','annulee')`) | RG-10 |
| paiement | `id`, `reservation_id`, `date_paiement`, `montant`, `mode` | PK, FK (`ON DELETE CASCADE`), NOT NULL | RG-13, RG-14, RG-15, RG-16 |
| paiement | `montant` | CHECK (`montant > 0`) | RG-14 |
| paiement | `mode` | CHECK (`mode IN ('especes','carte','virement')`) | RG-16 |
| entretien | `id`, `vehicule_id`, `type_entretien`, `date_prevue`, `date_realisee`, `cout` | PK, FK, NOT NULL (`date_realisee` NULL possible) | RG-17, RG-18 |
| entretien | `cout` | CHECK (`cout >= 0`) | RG-18 |

**Suppression d'un véhicule référencé :** Refusée (`RESTRICT` / `NO ACTION`) afin de conserver l'historique des réservations et entretiens liés au véhicule (RG-05).

## 6. Nettoyage des données brutes

| Fichier | Anomalie repérée | Décision (corrigée / écartée) | Justification |
|---|---|---|---|
| `clients_brut.csv` | Colonnes `ref_carnet`, `source`, `remarque` | Écartée | Colonnes hors entité `client` ; le cas `jamais loue` se déduit par requête `LEFT JOIN` |
| `clients_brut.csv` | Ligne `C03b` (`Mehdi Ouazzani`, doublon de `C03`, téléphone `#########`) | Écartée | Doublon probable et téléphone invalide bloquant l'unicité (`RG-01`) |
| `reservations_brut.csv` | Colonne `telephone_client` | Écartée | Redondante avec `client_id` ; évite les incohérences en cas de changement de numéro |
| `reservations_brut.csv` | Colonne `note` (`R023` doublon `R014`, `R025` `12/11/2026` > `09/11/2026`, `R005` sans caution) | Écartée de la table, anomalies documentées | Texte libre non modélisé ; anomalies (`R023`, `R025`) à vérifier/corriger |
| `paiements_brut.csv` | Ligne `P18` (`400 DH`) et dates en `JJ/MM/AAAA` | Corrigée | Converti en `40000` centimes et dates normalisées en `AAAA-MM-JJ` |
| `entretiens_brut.csv` | Colonne `detail` et ligne `E10` (`assurance`, coût `0`) | Écartée | `detail` est du texte libre ; une assurance n'est pas un entretien mécanique (`RG-17`) |