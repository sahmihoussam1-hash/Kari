
SELECT id, immatriculation, marque, modele, prix_jour
FROM vehicule
WHERE id NOT IN (
SELECT vehicule_id
FROM reservation
WHERE statut IN ('en_attente', 'confirmee', 'en_cours')
  AND date('now') BETWEEN date_debut AND date_fin
);

SELECT c.nom, c.prenom, r.id AS reservation, v.modele, v.immatriculation,
       r.date_debut, r.date_fin, r.statut
FROM reservation r
JOIN client c   ON r.client_id = c.id
JOIN vehicule v ON r.vehicule_id = v.id
WHERE c.id = 1
ORDER BY r.date_debut;

SELECT strftime('%Y-%m', date_debut) AS mois,
COUNT(*) AS nb_reservations,
   CAST(SUM((julianday(date_fin) - julianday(date_debut)) * prix_jour_applique) AS INTEGER) AS chiffre_affaires_centimes,
       CAST(SUM((julianday(date_fin) - julianday(date_debut)) * prix_jour_applique) AS INTEGER) / 100.0 AS chiffre_affaires_dh 
FROM reservation 
WHERE statut IN ('confirmee', 'en_cours', 'terminee')
GROUP BY mois
ORDER BY mois;

SELECT c.id, c.nom, c.prenom, c.telephone
FROM client c
LEFT JOIN reservation r ON r.client_id = c.id
WHERE r.id IS NULL;

SELECT id, immatriculation, marque, modele, prix_jour
FROM vehicule
WHERE prix_jour > (SELECT AVG(prix_jour) FROM vehicule)
ORDER BY prix_jour DESC;

SELECT statut, COUNT(*) AS nb_reservations
FROM reservation
GROUP BY statut
ORDER BY nb_reservations DESC;

SELECT c.id, c.nom, c.prenom, COUNT(r.id) AS nb_reservations
FROM client c
JOIN reservation r ON r.client_id = c.id
GROUP BY c.id, c.nom, c.prenom
HAVING COUNT(r.id) > 2
ORDER BY nb_reservations DESC;

SELECT v.id, v.immatriculation, v.marque, v.modele,
       COALESCE(SUM(p.montant), 0) AS encaisse_centimes,
       COALESCE(SUM(p.montant), 0) / 100.0 AS encaisse_dh
FROM vehicule v
LEFT JOIN reservation r ON r.vehicule_id = v.id
LEFT JOIN paiement p    ON p.reservation_id = r.id
GROUP BY v.id, v.immatriculation, v.marque, v.modele
ORDER BY encaisse_centimes DESC;

SELECT e.id, v.immatriculation, v.modele, e.type_entretien, e.date_prevue
FROM entretien e
JOIN vehicule v ON v.id = e.vehicule_id
WHERE e.date_realisee IS NULL
  AND e.date_prevue BETWEEN date('now') AND date('now', '+30 days')
ORDER BY e.date_prevue;

SELECT v.id, v.immatriculation, v.marque, v.modele, COUNT(r.id) AS nb_locations
FROM vehicule v
JOIN reservation r ON r.vehicule_id = v.id
WHERE r.statut <> 'annulee'
GROUP BY v.id, v.immatriculation, v.marque, v.modele
ORDER BY nb_locations DESC, v.id
LIMIT 3;
