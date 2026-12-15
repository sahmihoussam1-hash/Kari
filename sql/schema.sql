
PRAGMA foreign_keys = ON;
 
DROP TABLE IF EXISTS paiement;
DROP TABLE IF EXISTS entretien;
DROP TABLE IF EXISTS reservation;
DROP TABLE IF EXISTS vehicule;
DROP TABLE IF EXISTS client;
 
CREATE TABLE client (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    nom         TEXT NOT NULL,
    prenom      TEXT NOT NULL,
    telephone   TEXT NOT NULL UNIQUE
                CHECK (telephone GLOB '06[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    email       TEXT,
    ville       TEXT NOT NULL,
    date_permis TEXT NOT NULL
                CHECK (date(date_permis) IS date_permis)
);
 
CREATE TABLE vehicule (
    id              INTEGER PRIMARY KEY AUTOINCREMENT,
    immatriculation TEXT NOT NULL UNIQUE
                    CHECK (immatriculation GLOB '[0-9][0-9][0-9][0-9][0-9]-[A-Z]-[0-9]'),
    marque          TEXT NOT NULL,
    modele          TEXT NOT NULL,
    annee           INTEGER NOT NULL CHECK (annee BETWEEN 1990 AND 2026),
    carburant       TEXT NOT NULL,
    couleur         TEXT NOT NULL,
    prix_jour       INTEGER NOT NULL CHECK (prix_jour BETWEEN 20000 AND 80000),
    kilometrage     INTEGER NOT NULL CHECK (kilometrage >= 0)
);
 
CREATE TABLE reservation (
    id                 INTEGER PRIMARY KEY AUTOINCREMENT,
    client_id          INTEGER NOT NULL,
    vehicule_id        INTEGER NOT NULL,
    date_debut         TEXT NOT NULL CHECK (date(date_debut) IS date_debut),
    date_fin           TEXT NOT NULL CHECK (date(date_fin) IS date_fin),
    prix_jour_applique INTEGER NOT NULL
                       CHECK (prix_jour_applique BETWEEN 20000 AND 80000),
    caution            INTEGER NOT NULL CHECK (caution BETWEEN 0 AND 500000),
    statut             TEXT NOT NULL DEFAULT 'en_attente'
                       CHECK (statut IN ('en_attente','confirmee','en_cours','terminee','annulee')),
    date_creation      TEXT NOT NULL CHECK (date(date_creation) IS date_creation),
    CHECK (date_fin > date_debut),
    FOREIGN KEY (client_id)   REFERENCES client(id)   ON DELETE RESTRICT,
    FOREIGN KEY (vehicule_id) REFERENCES vehicule(id) ON DELETE RESTRICT
);
 
CREATE TABLE paiement (
    id             INTEGER PRIMARY KEY AUTOINCREMENT,
    reservation_id INTEGER NOT NULL,
    date_paiement  TEXT NOT NULL CHECK (date(date_paiement) IS date_paiement),
    montant        INTEGER NOT NULL CHECK (montant > 0),
    mode           TEXT NOT NULL CHECK (mode IN ('especes','carte','virement')),
    FOREIGN KEY (reservation_id) REFERENCES reservation(id) ON DELETE CASCADE
);
 
CREATE TABLE entretien (
    id             INTEGER PRIMARY KEY AUTOINCREMENT,
    vehicule_id    INTEGER NOT NULL,
    type_entretien TEXT NOT NULL,
    date_prevue    TEXT NOT NULL CHECK (date(date_prevue) IS date_prevue),
    date_realisee  TEXT CHECK (date_realisee IS NULL OR date(date_realisee) IS date_realisee),
    cout           INTEGER NOT NULL CHECK (cout >= 0),
    FOREIGN KEY (vehicule_id) REFERENCES vehicule(id) ON DELETE RESTRICT
);