## 3. Modélisation

### Entités et attributs

| Entité | Attributs et types | Clé primaire |
|---|---|---|
| client | `id` (INT), `nom` (VARCHAR), `prenom` (VARCHAR), `telephone` (VARCHAR, UNIQUE), `email` (VARCHAR, NULL), `ville` (VARCHAR), `date_permis` (DATE) | `id` |
| vehicule | `id` (INT), `immatriculation` (VARCHAR, UNIQUE), `marque` (VARCHAR), `modele` (VARCHAR), `annee` (INT), `carburant` (VARCHAR), `couleur` (VARCHAR), `prix_jour` (INT), `kilometrage` (INT) | `id` |
| reservation

 | `id` (INT), `client_id` (INT, FK), `vehicule_id` (INT, FK), `date_debut` (DATE), `date_fin` (DATE), `prix_jour_applique` (INT), `caution` (INT), `statut` (VARCHAR), `date_creation` (DATE) | `id` |
| paiement | `id` (INT), `reservation_id` (INT, FK), `date_paiement` (DATE), `montant` (INT), `mode` (VARCHAR) | `id` |
| entretien | `id` (INT), `vehicule_id` (INT, FK), `type_entretien` (VARCHAR), `date_prevue` (DATE), `date_realisee` (DATE, NULL), `cout` (INT) | `id` |

### Relations et cardinalités

| Relation | Cardinalité | Clé étrangère | Suppression |
|---|---|---|---|
| client → reservation | 1:N | `reservation.client_id` → `client.id` | RESTRICT |
| vehicule → reservation | 1:N | `reservation.vehicule_id` → `vehicule.id` | RESTRICT |
| reservation → paiement | 1:N | `paiement.reservation_id` → `reservation.id` | CASCADE |
| vehicule → entretien | 1:N | `entretien.vehicule_id` → `vehicule.id` | RESTRICT |

Le lien entre `client` et `vehicule` (relation N:N) est porté par la table `reservation`, qui sert de table d'association : elle contient en plus les dates, la caution et le statut.

## 4. Choix de modélisation

1. **Clés techniques et clés étrangères.**
   - *Choix :* chaque table a une clé primaire technique `id`. Les tables liées utilisent `client_id`, `vehicule_id` et `reservation_id`, et non les références papier (`ref_carnet`, `ref`), le téléphone ou l'immatriculation.
   - *Pourquoi :* cela garantit l'intégrité référentielle et évite de dupliquer le téléphone dans `reservation` (une seule valeur à modifier si le client change de numéro).

2. **Contraintes `CHECK` pour les règles métier.**
   - *Choix :* les montants, les statuts, les modes de paiement, les formats (téléphone, immatriculation) et `date_fin > date_debut` sont contrôlés par des `CHECK`. Le chevauchement de deux réservations du même véhicule (RG-12) est vérifié par une requête dédiée.
   - *Pourquoi :* un `CHECK` ne voit qu'une seule ligne. Il bloque donc les valeurs invalides dès l'insertion (`prix_jour` entre 20000 et 80000, `caution` entre 0 et 500000, `montant > 0`, `cout >= 0`). Le chevauchement concerne deux lignes, donc il exige une requête.

3. **Suppressions : historique conservé, paiements nettoyés.**
   - *Choix :* la suppression d'un véhicule ou d'un client référencé est refusée (RG-05, `RESTRICT`). La suppression d'une réservation supprime ses paiements (RG-15, `ON DELETE CASCADE`).
   - *Pourquoi :* on garde l'historique des locations et des entretiens, et on évite les paiements orphelins. Le brief impose le `CASCADE` (RG-15). En pratique, on préférerait passer la réservation au statut `annulee` plutôt que la supprimer, afin de ne pas perdre l'historique financier.

4. **Montants en centimes entiers, dates en `AAAA-MM-JJ`.**
   - *Choix :* les montants sont stockés en `INT` (350,00 DH = 35000) et les dates en `DATE`.
   - *Pourquoi :* cela évite les erreurs d'arrondi et rend fiables les calculs (chiffre d'affaires mensuel, disponibilités, entretiens à venir).

## 5. Contraintes d'intégrité

| Table | Contrainte | Type | Règle de gestion |
|---|---|---|---|
| client | `id` | PK | RG-02 |
| client | `nom`, `prenom`, `telephone`, `ville`, `date_permis` | NOT NULL | RG-02 |
| client | `email` | NULL autorisé (facultatif) | RG-02 |
| client | `telephone` | UNIQUE + CHECK (10 chiffres, commence par `06`) | RG-01 |
| vehicule | `id` | PK | RG-03 |
| vehicule | `immatriculation`, `marque`, `modele`, `annee`, `carburant`, `couleur`, `prix_jour`, `kilometrage` | NOT NULL | RG-03, RG-04 |
| vehicule | `immatriculation` | UNIQUE + CHECK (format `12345-A-6`) | RG-03 |
| vehicule | `prix_jour` | CHECK (`prix_jour BETWEEN 20000 AND 80000`) | RG-04 |
| vehicule | `kilometrage` | CHECK (`kilometrage >= 0`) | RG-04 |
| vehicule | `annee` | CHECK (année plausible, par exemple `BETWEEN 1990 AND 2026`) | RG-03 |
| reservation | `id` | PK | RG-06 |
| reservation | `client_id`, `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-06, RG-05 |
| reservation | `date_debut`, `date_fin`, `prix_jour_applique`, `caution`, `statut`, `date_creation` | NOT NULL | RG-06, RG-08, RG-09, RG-10 |
| reservation | `date_fin` | CHECK (`date_fin > date_debut`) | RG-07 |
| reservation | `prix_jour_applique` | CHECK (`prix_jour_applique BETWEEN 20000 AND 80000`) | RG-08 |
| reservation | `caution` | CHECK (`caution BETWEEN 0 AND 500000`) | RG-09 |
| reservation | `statut` | DEFAULT `'en_attente'`, CHECK (`statut IN ('en_attente','confirmee','en_cours','terminee','annulee')`) | RG-10 |
| reservation | pas de chevauchement sur un même véhicule | Requête de vérification avant insertion (non exprimable en `CHECK`) | RG-12 |
| paiement | `id` | PK | RG-13 |
| paiement | `reservation_id` | FK, NOT NULL (`ON DELETE CASCADE`) | RG-15 |
| paiement | `date_paiement`, `montant`, `mode` | NOT NULL | RG-13, RG-14, RG-16 |
| paiement | `montant` | CHECK (`montant > 0`) | RG-14 |
| paiement | `mode` | CHECK (`mode IN ('especes','carte','virement')`) | RG-16 |
| entretien | `id` | PK | RG-17 |
| entretien | `vehicule_id` | FK, NOT NULL (`RESTRICT`) | RG-05, RG-17 |
| entretien | `type_entretien`, `date_prevue`, `cout` | NOT NULL | RG-17, RG-18 |
| entretien | `date_realisee` | NULL autorisé (vide tant que l'entretien n'est pas fait) | RG-17 |
| entretien | `cout` | CHECK (`cout >= 0`) | RG-18 |

**Suppression d'un véhicule ou d'un client référencé :** refusée (`RESTRICT`) pour conserver l'historique des réservations et des entretiens (RG-05).

## 6. Nettoyage des données brutes

Chaque anomalie a sa propre ligne et une décision tranchée.

| Fichier | Anomalie repérée | Décision | Justification |
|---|---|---|---|
| `clients_brut.csv` | Colonnes `ref_carnet`, `source`, `remarque` | Écartée | Hors entité `client`. Le cas « jamais loué » se déduit par un `LEFT JOIN`. |
| `clients_brut.csv` | Ligne `C03b` (Mehdi Ouazzani) : doublon de `C03`, téléphone `#########` | Écartée | Doublon, et téléphone invalide qui violerait le format et l'unicité (RG-01). |
 | `vehicules_brut.csv` | Aucune anomalie de données : 6 véhicules, immatriculations toutes au format `12345-A-6` et uniques, prix entre 25000 et 60000 (dans l'intervalle 20000 à 80000), années et kilométrages cohérents | Aucune action | Les valeurs respectent déjà les contraintes de la section 5. |
| `vehicules_brut.csv` | Colonne `prix_jour_centimes` | Renommée `prix_jour` | Même donnée, déjà en centimes ; le nom est aligné sur l'entité `vehicule`. | : indiquer les anomalies trouvées (immatriculation mal formatée, prix hors de 20000–80000, doublon), ou écrire « aucune anomalie » | À préciser | Vérifier chaque ligne avant de conclure. |
| `reservations_brut.csv` | Colonne `telephone_client` | Écartée | Redondante avec `client_id` ; évite les incohérences si le numéro change. |
| `reservations_brut.csv` | Colonne `note` (texte libre) | Écartée | Non modélisée dans les entités du cahier des charges. |
| `reservations_brut.csv` | `R023` : doublon de `R014` | Écartée | Même réservation saisie deux fois ; la garder créerait un doublon. |
| `reservations_brut.csv` | `R025` : date de début (12/11/2026) postérieure à la date de fin (09/11/2026) | Écartée | La bonne date est inconnue et le `CHECK` (RG-07) rejetterait la ligne. On ne devine pas une date. |
| `reservations_brut.csv` | `R005` : caution absente | Corrigée (`caution = 0`) | `caution` est `NOT NULL` et `0` est autorisé (RG-09). À signaler à Hassan. |
| `reservations_brut.csv` | Dates en `JJ/MM/AAAA` (si présentes) | Corrigée | Converties en `AAAA-MM-JJ`. |
| `paiements_brut.csv` | Ligne `P18` : montant `400 DH` | Corrigée | Converti en `40000` centimes. |
| `paiements_brut.csv` | Dates en `JJ/MM/AAAA` | Corrigée | Converties en `AAAA-MM-JJ`. |
| `entretiens_brut.csv` | Colonne `detail` | Écartée | Texte libre, non modélisé. |
| `entretiens_brut.csv` | Ligne `E10` (`assurance`, coût `0`) | Écartée | Une assurance n'est pas un entretien mécanique (RG-17). |