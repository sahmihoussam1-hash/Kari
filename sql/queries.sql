-- Q1 : vehicules disponibles aujourd'hui
SELECT id, immatriculation, marque, modele, prix_jour
FROM vehicule
WHERE id NOT IN (
SELECT vehicule_id
FROM reservation
WHERE statut IN ('en_attente', 'confirmee', 'en_cours')
  AND date('now') BETWEEN date_debut AND date_fin
);
