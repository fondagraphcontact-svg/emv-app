import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../plate/vin_decoder.dart';
import '../state.dart';
import '../theme.dart';

/// Recherche web de la pièce. Le VIN n'y figure jamais : il ne quitte pas
/// l'appareil sans que l'utilisateur le copie lui-même.
Uri partSearchUri(String part, Vehicle? v) => Uri.https('www.google.com', '/search', {
      'q': ['référence', part, if (v != null) ...[v.title, v.engine, if (v.code.isNotEmpty) v.code]].join(' '),
    });

/// Demande prête à envoyer ou à montrer au magasin de pièces.
String partRequestText(String part, Vehicle? v, {String? vin, String? reference}) => [
      'Pièce : $part',
      if (v != null) 'Véhicule : ${v.title} ${v.engine}${v.years.isEmpty ? '' : ' (${v.years})'}',
      if (v != null && v.code.isNotEmpty) 'Code moteur : ${v.code}',
      if (vin != null) 'VIN : $vin',
      if (reference != null) 'Référence relevée : $reference',
    ].join('\n');

/// Référence d'une pièce : celle que l'utilisateur a relevée, et de quoi
/// obtenir la bonne auprès d'un vendeur. EMV n'en invente aucune.
class ReferenceBlock extends StatelessWidget {
  final String slug;
  final String name;

  const ReferenceBlock({super.key, required this.slug, required this.name});

  Future<void> _editReference(BuildContext context, AppState state) async {
    final v = await _ask(context,
        title: 'Référence de la pièce',
        hint: 'Lue sur la pièce, sa boîte ou la facture',
        initial: state.partReference(slug) ?? '');
    if (v != null) await state.setPartReference(slug, v);
  }

  Future<void> _editVin(BuildContext context, AppState state, Vehicle v) async {
    final vin = await _ask(context,
        title: 'VIN de votre véhicule',
        hint: '17 caractères, carte grise case E',
        initial: state.vinOf(v) ?? state.lastVin ?? '',
        check: (s) => s.trim().isEmpty ? null : vinError(s));
    if (vin != null) await state.setVin(v, normalizeVin(vin));
  }

  Future<String?> _ask(BuildContext context,
          {required String title,
          required String hint,
          required String initial,
          String? Function(String)? check}) =>
      showDialog<String>(
        context: context,
        builder: (_) => _InputDialog(title: title, hint: hint, initial: initial, check: check),
      );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final v = state.current;
    final ref = state.partReference(slug);
    final vin = v == null ? null : state.vinOf(v);
    const soft = TextStyle(color: Colors.white70, fontSize: 13);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Container(
        key: const Key('reference-block'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: EmvColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: EmvColors.grid),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Référence', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: ref == null
                  ? const Text('Aucune référence enregistrée', style: soft)
                  : SelectableText(ref,
                      key: const Key('reference-value'),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: EmvColors.accent)),
            ),
            TextButton(
              key: const Key('reference-edit'),
              onPressed: () => _editReference(context, state),
              child: Text(ref == null ? 'Ajouter' : 'Modifier'),
            ),
          ]),
          if (v == null)
            const Text('Choisissez votre véhicule pour préparer la demande au magasin.', style: soft)
          else
            Row(children: [
              Expanded(
                child: Text(
                    [
                      '${v.title} · ${v.engine}',
                      if (v.code.isNotEmpty) 'Code moteur : ${v.code}',
                      'VIN : ${vin ?? 'non enregistré'}',
                    ].join('\n'),
                    style: soft),
              ),
              TextButton(
                key: const Key('vin-edit'),
                onPressed: () => _editVin(context, state, v),
                child: Text(vin == null ? 'Ajouter le VIN' : 'Modifier'),
              ),
            ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              key: const Key('reference-copy'),
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copier pour le magasin'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: partRequestText(name, v, vin: vin, reference: ref)));
                messenger.showSnackBar(const SnackBar(content: Text('Demande copiée : collez-la dans un message au magasin.')));
              },
            ),
            OutlinedButton.icon(
              key: const Key('reference-search'),
              icon: const Icon(Icons.search, size: 18),
              label: const Text('Chercher sur Internet'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                var ok = false;
                try {
                  ok = await launchUrl(partSearchUri(name, v), mode: LaunchMode.externalApplication);
                } catch (_) {}
                if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Impossible d\'ouvrir le navigateur.')));
              },
            ),
          ]),
          const SizedBox(height: 8),
          const Text(
              'Un même modèle peut avoir plusieurs références. Faites confirmer la bonne avec le VIN avant d\'acheter.',
              style: soft),
        ]),
      ),
    );
  }
}

class _InputDialog extends StatefulWidget {
  final String title, hint, initial;
  final String? Function(String)? check;

  const _InputDialog({required this.title, required this.hint, required this.initial, this.check});

  @override
  State<_InputDialog> createState() => _InputDialogState();
}

class _InputDialogState extends State<_InputDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final error = widget.check?.call(_controller.text);
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          key: const Key('reference-input'),
          controller: _controller,
          autofocus: true,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(helperText: widget.hint, helperMaxLines: 2, errorText: _error, errorMaxLines: 3),
          onSubmitted: (_) => _save(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(key: const Key('reference-save'), onPressed: _save, child: const Text('Enregistrer')),
        ],
      );
}
