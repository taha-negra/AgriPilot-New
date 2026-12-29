import '../utils/french_text.dart';

/// Catégories de main-d'œuvre permanente.
const workerCategories = {
  'ingenieurs_cadres': 'Ingénieurs et cadres',
  'techniciens': 'Techniciens',
  'ouvriers_qualifies': 'Ouvriers qualifiés',
  'ouvriers_non_qualifies_saisonniers': 'Ouvriers non qualifiés, saisonniers',
  'autre': 'Autre',
};

const _roles = <String, List<String>>{
  'ingenieurs_cadres': [
    'Ingenieur agronome (production vegetale)',
    'Ingenieur agroeconomiste',
    "Directeur d'exploitation agricole",
    'Responsable technique de production',
    'Responsable de cultures (chef de culture)',
    'Responsable irrigation',
    'Responsable fertilisation et nutrition des plantes',
    'Responsable protection des cultures (phytosanitaire)',
    'Responsable qualite et certification agricole',
    'Responsable planification et suivi des campagnes agricoles',
    'Responsable logistique agricole',
    'Responsable maintenance et parc materiel',
    'Responsable serre / production sous abri',
    'Responsable recherche et innovation agricole',
    'Autre',
  ],
  'techniciens': [
    'Technicien de production vegetale',
    'Technicien agronomique terrain',
    'Technicien irrigation et fertigation',
    'Technicien analyse des sols',
    'Technicien fertilisation',
    'Technicien phytosanitaire (traitements)',
    'Technicien lutte integree (IPM)',
    'Technicien semences et pepinieres',
    'Technicien arboriculture',
    'Technicien maraichage',
    'Technicien grandes cultures',
    'Technicien cultures sous serre',
    'Technicien mecanisation agricole',
    'Technicien maintenance des équipements agricoles',
    'Technicien GPS / agriculture de precision',
    'Technicien météorologie agricole',
    'Technicien post-recolte et stockage',
    'Technicien qualité et traçabilité',
    'Technicien conditionnement',
    'Technicien planification agricole',
    'Autre',
  ],
  'ouvriers_qualifies': [
    'Tractoriste',
    'Conducteur de moissonneuse',
    "Conducteur d'atomiseur / pulverisateur",
    'Ouvrier labour et travail du sol',
    'Ouvrier preparation des parcelles',
    'Ouvrier semis',
    'Ouvrier plantation',
    'Ouvrier irrigation (goutte-a-goutte, pivot, manuel)',
    'Ouvrier fertilisation',
    'Ouvrier desherbage manuel',
    'Ouvrier desherbage mecanique',
    'Ouvrier taille (arboriculture)',
    'Ouvrier greffage',
    'Ouvrier recolte mecanisee',
    'Ouvrier recolte manuelle specialisee',
    'Ouvrier traitement phytosanitaire',
    'Ouvrier serre agricole',
    'Ouvrier conditionnement primaire',
    'Ouvrier stockage et manutention',
    'Ouvrier entretien des cultures',
    'Autre',
  ],
  'ouvriers_non_qualifies_saisonniers': [
    'Ouvrier agricole polyvalent',
    'Ouvrier saisonnier plantation',
    'Ouvrier saisonnier recolte',
    'Manoeuvre agricole',
    'Ouvrier arrosage manuel',
    'Ouvrier desherbage simple',
    'Ouvrier nettoyage des parcelles',
    'Ouvrier collecte des produits',
    'Ouvrier transport interne',
    'Ouvrier aide agricole (support general)',
    'Autre',
  ],
  'autre': ['Autre'],
};

/// Métiers d'une catégorie, écrits avec leurs accents.
Map<String, String> workerRoles(String category) => {
  for (final role in _roles[category] ?? const ['Autre'])
    role: withAccents(role),
};

/// Catégorie d'un métier déjà enregistré.
String? categoryOfRole(String? role) => _roles.entries
    .where((entry) => entry.value.contains(role))
    .firstOrNull
    ?.key;
