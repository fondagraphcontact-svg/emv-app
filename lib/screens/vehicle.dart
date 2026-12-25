import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../lights/lights_screen.dart';
import '../maintenance/maintenance_screen.dart';
import '../models.dart';
import '../plate/identify_card.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import 'model_sheet.dart';

class VehicleScreen extends StatefulWidget {
  const VehicleScreen({super.key});

  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  String _query = '';
  VehicleKind? _kind;
  final _search = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _prefill(String query, VehicleKind? kind) {
    _search.text = query;
    if (kind != null) _kind = kind;
    _onQuery(query);
  }

  void _onQuery(String value) {
    // Le haut de l'écran s'efface pendant la recherche : on repart du haut
    // pour garder le champ et les premiers résultats visibles.
    if (_query.isEmpty && value.isNotEmpty && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
    setState(() => _query = value);
  }

  /// Enregistre le véhicule puis revient en haut, où il s'affiche.
  Future<void> _choose(Vehicle v) async {
    final state = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    FocusScope.of(context).unfocus();
    await state.setVehicle(v);
    if (!mounted) return;
    _prefill('', null);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    messenger.showSnackBar(SnackBar(
      content: Text('${v.title} enregistré'),
      action: SnackBarAction(
        label: 'Voir les vues',
        onPressed: () => state.selectTab(AppTab.views),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.data.searchVehicles(_query, kind: _kind);
    final current = state.current;
    final searching = _query.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Véhicule')),
      body: CustomScrollView(controller: _scroll, slivers: [
        if (!searching)
          SliverToBoxAdapter(
            key: const ValueKey('vehicle-home'),
            child: Column(children: [
              if (current != null)
                _CurrentVehicleCard(vehicle: current)
              else
                const _NoVehicleCard(),
              const _Shortcuts(),
              if (current != null) ModelSheetCard(vehicle: current),
            ]),
          ),
        // Clé stable : le champ garde le focus et la carte VIN son message
        // quand le bloc du dessus apparaît ou disparaît.
        SliverToBoxAdapter(
          key: const ValueKey('vehicle-chooser'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                    current == null
                        ? 'Choisir mon véhicule'
                        : 'Changer de véhicule',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              IdentifyVehicleCard(onSearch: _prefill),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: TextField(
                  key: const Key('vehicle-search'),
                  controller: _search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Marque, modèle, année, moteur…',
                    suffixIcon: searching
                        ? IconButton(
                            tooltip: 'Effacer la recherche',
                            icon: const Icon(Icons.clear),
                            onPressed: () => _prefill('', null),
                          )
                        : null,
                  ),
                  onChanged: _onQuery,
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: SegmentedButton<VehicleKind?>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: null, label: Text('Tous')),
                    ButtonSegment(
                        value: VehicleKind.car,
                        icon: Icon(Icons.directions_car),
                        label: Text('Voiture')),
                    ButtonSegment(
                        value: VehicleKind.moto,
                        icon: Icon(Icons.two_wheeler),
                        label: Text('Moto')),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
              ),
            ],
          ),
        ),
        results.isEmpty
            ? const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.search_off,
                  title: 'Aucun véhicule trouvé',
                  message: 'Essayez la marque seule, ou vérifiez le filtre '
                      'Voiture / Moto.',
                ),
              )
            : SliverList.builder(
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final v = results[i];
                  final isCurrent = v.id == current?.id;
                  return ListTile(
                    leading: Icon(
                        v.kind == VehicleKind.moto
                            ? Icons.two_wheeler
                            : Icons.directions_car,
                        color: isCurrent ? EmvColors.accent : null),
                    title: Text(v.title),
                    subtitle: Text(v.subtitle),
                    trailing: isCurrent
                        ? const Icon(Icons.check_circle,
                            color: EmvColors.accent)
                        : null,
                    onTap: () => _choose(v),
                  );
                },
              ),
      ]),
    );
  }
}

class _CurrentVehicleCard extends StatelessWidget {
  final Vehicle vehicle;

  const _CurrentVehicleCard({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final theme = Theme.of(context);
    final family = state.data.family(vehicle.family);
    return Card(
      color: EmvColors.surfaceHigh,
      child: InkWell(
        onTap: () => state.selectTab(AppTab.views),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: EmvColors.accent,
                borderRadius: BorderRadius.circular(EmvShape.control),
              ),
              child: Icon(
                  vehicle.kind == VehicleKind.moto
                      ? Icons.two_wheeler
                      : Icons.directions_car,
                  color: Colors.black),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vehicle.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    [
                      vehicle.subtitle,
                      family?.name ?? vehicle.family,
                    ].where((s) => s.isNotEmpty).join('\n'),
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Retirer le véhicule courant',
              icon: const Icon(Icons.close),
              onPressed: () => state.setVehicle(null),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NoVehicleCard extends StatelessWidget {
  const _NoVehicleCard();

  @override
  Widget build(BuildContext context) => const Card(
        color: EmvColors.surfaceHigh,
        child: ListTile(
          leading: Icon(Icons.garage_outlined, color: EmvColors.accent),
          title: Text('Aucun véhicule choisi',
              style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('Choisissez-le plus bas pour adapter les vues, les '
              'codes et les voyants.'),
        ),
      );
}

/// Accès direct aux actions les plus utiles, avec ou sans véhicule choisi.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final state = context.read<AppState>();
    final tiles = [
      _ShortcutTile(
        key: const Key('home-codes'),
        icon: Icons.warning_amber_outlined,
        label: 'Codes défaut',
        onTap: () => state.selectTab(AppTab.faults),
      ),
      _ShortcutTile(
        key: const Key('home-lights'),
        icon: Icons.dashboard_outlined,
        label: 'Voyants',
        onTap: () => Navigator.of(context).push(LightsScreen.route()),
      ),
      _ShortcutTile(
        key: const Key('home-views'),
        icon: Icons.view_in_ar_outlined,
        label: 'Vues éclatées',
        onTap: () => state.selectTab(AppTab.views),
      ),
      _ShortcutTile(
        key: const Key('vehicle-maintenance'),
        icon: Icons.menu_book_outlined,
        label: 'Carnet d\'entretien',
        onTap: () => openMaintenance(context),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? 4 : 2;
        return Column(children: [
          for (var i = 0; i < tiles.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + columns; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(child: tiles[j]),
                  ],
                ],
              ),
            ),
          ],
        ]);
      }),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Icon(icon, color: EmvColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      );
}
