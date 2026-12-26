import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const contactEmail = 'fondagraph.contact@gmail.com';

/// Page d'aide et politique de confidentialité en ligne (dépôt public `apps`).
const supportUrl = 'https://fondagraphcontact-svg.github.io/apps/emv/';
const privacyUrl = 'https://fondagraphcontact-svg.github.io/apps/emv/confidentialite.html';

const metaAsset = 'assets/data/meta.json';

String? _dataVersion;
bool _dataVersionLoaded = false;

/// `data_version` de assets/data/meta.json, null si le fichier est absent.
Future<String?> loadDataVersion([AssetBundle? bundle]) async {
  if (_dataVersionLoaded) return _dataVersion;
  try {
    final meta = jsonDecode(await (bundle ?? rootBundle).loadString(metaAsset));
    final v = meta is Map ? meta['data_version'] : null;
    _dataVersion = v?.toString();
  } on FlutterError {
    // Asset absent : meta.json est optionnel tant que la QA ne l'a pas livré.
    _dataVersion = null;
  } on FormatException {
    _dataVersion = null;
  }
  _dataVersionLoaded = true;
  return _dataVersion;
}

// URL du Worker plaque (backend/plate-worker), ex. https://emv-plate.<compte>.workers.dev.
// Vide : l'identification par plaque n'est pas proposée, seul le VIN l'est.
const plateBackendUrl = '';
