import 'country.dart';

class AppUser {
  static const _unset = Object();

  const AppUser({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.email,
    this.telephone,
    this.adresse,
    this.country = Country.morocco,
  });

  final int id;
  final String nom;
  final String prenom;
  final String email;
  final String? telephone;
  final String? adresse;
  final Country country;

  String get fullName => '$prenom $nom'.trim();

  AppUser copyWith({
    String? nom,
    String? prenom,
    String? email,
    Object? telephone = _unset,
    Object? adresse = _unset,
    Country? country,
  }) {
    return AppUser(
      id: id,
      nom: nom ?? this.nom,
      prenom: prenom ?? this.prenom,
      email: email ?? this.email,
      telephone: telephone == _unset ? this.telephone : telephone as String?,
      adresse: adresse == _unset ? this.adresse : adresse as String?,
      country: country ?? this.country,
    );
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: int.tryParse('${json['id_exploitant']}') ?? 0,
      nom: '${json['nom'] ?? ''}',
      prenom: '${json['prenom'] ?? ''}',
      email: '${json['email'] ?? ''}',
      telephone: _stringOrNull(json['telephone']),
      adresse: _stringOrNull(json['adresse']),
      country: Country.fromCode(json['pays']),
    );
  }

  static String? _stringOrNull(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }
}
