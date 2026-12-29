import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/sensor_api_source_api.dart';
import '../utils/form_input.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_form_page.dart';
import '../widgets/agri_notice.dart';
import '../widgets/auth_text_field.dart';

/// Relier les capteurs de l'exploitation. Pour VisioGreen, le numéro de ferme
/// et la clé suffisent ; les autres fournisseurs demandent leurs adresses.
///
/// Renvoie la source enregistrée.
class SensorSourceFormScreen extends StatefulWidget {
  const SensorSourceFormScreen({
    super.key,
    required this.api,
    required this.user,
    required this.exploitation,
    this.source,
  });

  final SensorApiSourceApi api;
  final AppUser user;
  final CreatedExploitation exploitation;
  final SensorApiSource? source;

  @override
  State<SensorSourceFormScreen> createState() => _SensorSourceFormScreenState();
}

class _SensorSourceFormScreenState extends State<SensorSourceFormScreen> {
  static const _visioGreen = 'VisioGreen';
  static const _visioGreenUrl =
      'https://api.visiogreenafrica.com/api/clients/pdg';
  static const _headerKey = 'api_key_header';

  final _formKey = GlobalKey<FormState>();
  late final SensorApiSource? _source = widget.source;
  late bool _isVisioGreen =
      _source == null || _source.baseUrl.trim() == _visioGreenUrl;
  bool _showsAdvanced = false;

  late final _name = TextEditingController(
    text: _source?.sourceName ?? _visioGreen,
  );
  late final _provider = TextEditingController(
    text: _source?.providerName ?? _visioGreen,
  );
  late final _baseUrl = TextEditingController(
    text: _source?.baseUrl ?? _visioGreenUrl,
  );
  late final _farmId = TextEditingController(text: _source?.farmExternalId);
  late final _farmParam = TextEditingController(
    text: _source?.farmParamName ?? 'farm_id',
  );
  late final _authHeader = TextEditingController(
    text: _source?.authHeaderName ?? 'x-api-key',
  );
  late final _latest = TextEditingController(
    text: _source?.latestEndpoint ?? '/latest',
  );
  late final _sensors = TextEditingController(
    text: _source?.sensorsEndpoint ?? '/sensors',
  );
  late final _readings = TextEditingController(
    text: _source?.readingsEndpoint ?? '/readings',
  );
  late final _values = TextEditingController(
    text: _source?.readingValuesEndpoint ?? '/reading-values',
  );
  final _apiKey = TextEditingController();
  late String _authType = _source?.authType ?? _headerKey;

  bool _isTesting = false;
  bool _isSaving = false;
  AgriNotice? _result;

  bool get _isBusy => _isTesting || _isSaving;

  @override
  void initState() {
    super.initState();
    _apiKey.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _provider,
      _baseUrl,
      _farmId,
      _farmParam,
      _authHeader,
      _latest,
      _sensors,
      _readings,
      _values,
      _apiKey,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _chooseProvider(bool isVisioGreen) {
    if (isVisioGreen == _isVisioGreen) return;
    setState(() {
      _isVisioGreen = isVisioGreen;
      _provider.text = isVisioGreen ? _visioGreen : '';
      _baseUrl.text = isVisioGreen ? _visioGreenUrl : '';
      if (isVisioGreen) {
        _farmParam.text = 'farm_id';
        _authType = _headerKey;
        _authHeader.text = 'x-api-key';
        _latest.text = '/latest';
        _sensors.text = '/sensors';
        _readings.text = '/readings';
        _values.text = '/reading-values';
      }
    });
  }

  Map<String, dynamic> get _payload => {
    'user_id': widget.user.id,
    'exploitation_id': widget.exploitation.id,
    'source_name': _name.text.trim(),
    'provider_name': _provider.text.trim(),
    'base_url': _baseUrl.text.trim(),
    'farm_external_id': _farmId.text.trim(),
    'farm_param_name': _farmParam.text.trim(),
    'auth_type': _authType,
    'auth_header_name': _authHeader.text.trim(),
    'latest_endpoint': _latest.text.trim(),
    'sensors_endpoint': _sensors.text.trim(),
    'readings_endpoint': _readings.text.trim(),
    'reading_values_endpoint': _values.text.trim(),
    'parameter_names': const [
      'farm_id',
      'sensor_id',
      'reading_id',
      'date_start',
      'date_end',
    ],
    'is_active': true,
    if (_apiKey.text.trim().isNotEmpty) 'api_key': _apiKey.text.trim(),
  };

  Future<void> _test() async {
    if (!validateForm(_formKey)) return;
    setState(() {
      _isTesting = true;
      _result = null;
    });
    AgriNotice result;
    try {
      final test = await widget.api.testConnection({
        ..._payload,
        if (_source != null) 'source_id': _source.id,
      });
      result = AgriNotice(
        test.message.isNotEmpty
            ? test.message
            : test.success
            ? 'La connexion fonctionne.'
            : 'La connexion a échoué.',
        tone: test.success ? AgriNoticeTone.success : AgriNoticeTone.error,
      );
    } on SensorApiSourceApiException catch (error) {
      result = AgriNotice(error.message, tone: AgriNoticeTone.error);
    }
    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _result = result;
    });
  }

  Future<void> _save() async {
    if (!validateForm(_formKey)) return;
    setState(() => _isSaving = true);
    try {
      final saved = _source == null
          ? await widget.api.create(_payload)
          : await widget.api.update(_source.id, _payload);
      if (mounted) Navigator.of(context).pop(saved);
    } on SensorApiSourceApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _result = AgriNotice(error.message, tone: AgriNoticeTone.error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AgriFormPage(
      title: _source == null
          ? 'Connecter des capteurs'
          : 'Modifier la connexion',
      subtitle: widget.exploitation.name,
      formKey: _formKey,
      hasChanges: _apiKey.text.isNotEmpty,
      action: FilledButton(
        onPressed: _isBusy ? null : _save,
        child: Text(_isSaving ? 'Enregistrement…' : 'Enregistrer'),
      ),
      children: [
        AgriFormSection(
          title: 'Fournisseur',
          children: [
            AgriChoices<bool>(
              label: 'Vos capteurs viennent de',
              value: _isVisioGreen,
              options: const {true: _visioGreen, false: 'Un autre fournisseur'},
              onChanged: _chooseProvider,
            ),
            if (!_isVisioGreen) ...[
              AgriTextField(
                controller: _provider,
                label: 'Nom du fournisseur',
                validator: checkRequired,
              ),
              AgriTextField(
                controller: _baseUrl,
                label: 'Adresse du service',
                hint: 'https://',
                helper: 'Elle figure dans la documentation du fournisseur.',
                keyboardType: TextInputType.url,
                validator: checkRequired,
              ),
            ],
            AgriTextField(
              controller: _name,
              label: 'Nom dans AgriPilot',
              helper: 'Utile si vous connectez plusieurs installations.',
              validator: checkRequired,
            ),
          ],
        ),
        AgriFormSection(
          title: 'Vos identifiants',
          text: 'Le fournisseur des capteurs vous les donne.',
          children: [
            AgriTextField(
              controller: _farmId,
              label: 'Numéro de la ferme',
              keyboardType: TextInputType.text,
              validator: checkRequired,
            ),
            AgriCheckedField(
              check: () => _source == null && _apiKey.text.trim().isEmpty
                  ? 'Collez la clé d’accès'
                  : null,
              builder: (error) => AuthPasswordField(
                controller: _apiKey,
                label: 'Clé d’accès',
                helper: _source == null
                    ? 'Elle est chiffrée et ne sera plus jamais affichée.'
                    : 'Laissez vide pour garder la clé actuelle.',
                error: error,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: _isBusy ? null : _test,
                child: Text(
                  _isTesting ? 'Test en cours…' : 'Tester la connexion',
                ),
              ),
            ),
            ?_result,
          ],
        ),
        if (!_isVisioGreen && !_showsAdvanced)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _showsAdvanced = true),
              child: const Text('Afficher les réglages techniques'),
            ),
          ),
        if (!_isVisioGreen && _showsAdvanced)
          AgriFormSection(
            title: 'Réglages techniques',
            text:
                'À changer seulement si la documentation du fournisseur l’indique.',
            children: [
              AgriSelect<String>(
                label: 'Envoi de la clé',
                value: _authType,
                options: const {
                  _headerKey: 'Dans un en-tête',
                  'api_key_query': 'Dans l’adresse',
                  'bearer': 'Jeton Bearer',
                },
                onChanged: (type) => setState(() => _authType = type!),
              ),
              AgriFieldRow([
                _technical(_authHeader, 'Nom du paramètre de clé'),
                _technical(_farmParam, 'Nom du paramètre de ferme'),
              ]),
              AgriFieldRow([
                _technical(_sensors, 'Liste des capteurs'),
                _technical(_latest, 'Dernières valeurs'),
              ]),
              AgriFieldRow([
                _technical(_readings, 'Mesures'),
                _technical(_values, 'Historique'),
              ]),
            ],
          ),
      ],
    );
  }

  Widget _technical(TextEditingController controller, String label) =>
      AgriTextField(
        controller: controller,
        label: label,
        keyboardType: TextInputType.text,
        validator: checkRequired,
      );
}
