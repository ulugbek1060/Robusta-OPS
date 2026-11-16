import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import 'branch_marker.dart';
import 'branch_screen.dart';

/// Opens the map of every branch (home header button, profile row).
void openBranchesMap(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const BranchesMapScreen()));

/// Every branch with a location as a pin on a Google map — its logo in a
/// ring with an arrow pointing at the spot. Tapping a pin shows the branch's
/// card: hours, address, "Open branch" and "Directions".
/// See docs/mobile-map-section.md.
class BranchesMapScreen extends ConsumerStatefulWidget {
  const BranchesMapScreen({super.key});

  @override
  ConsumerState<BranchesMapScreen> createState() => _BranchesMapScreenState();
}

class _BranchesMapScreenState extends ConsumerState<BranchesMapScreen> {
  /// Tashkent, while branches load or when none has a location.
  static const _fallback = LatLng(41.3111, 69.2797);

  /// Mutes other businesses' pins so ours stand out. Styling is free; a
  /// cloud Map ID would be billed per load, so we never set one.
  static const _style = '''
[
  {"featureType":"poi.business","stylers":[{"visibility":"off"}]},
  {"featureType":"poi","elementType":"labels.icon","stylers":[{"saturation":-80},{"lightness":20}]},
  {"featureType":"transit","elementType":"labels.icon","stylers":[{"visibility":"off"}]}
]''';

  /// The same simplifications on a dark, green-tinted map.
  static const _darkStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#1b2016"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#9ba391"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#11140e"}]},
  {"featureType":"administrative","elementType":"geometry","stylers":[{"color":"#3a4231"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#20271a"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#1f2c17"}]},
  {"featureType":"poi.business","stylers":[{"visibility":"off"}]},
  {"featureType":"poi","elementType":"labels.icon","stylers":[{"saturation":-80},{"lightness":-30}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#2d3426"}]},
  {"featureType":"road","elementType":"geometry.stroke","stylers":[{"color":"#1a1e16"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#3b4430"}]},
  {"featureType":"transit","elementType":"geometry","stylers":[{"color":"#232a1d"}]},
  {"featureType":"transit","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#0c1310"}]},
  {"featureType":"water","elementType":"labels.text.fill","stylers":[{"color":"#4e5a48"}]}
]''';

  final _controller = Completer<GoogleMapController>();
  BranchMarkerFactory? _factory;
  Set<Marker> _markers = {};
  String? _selectedId;
  List<Branch> _branches = const [];
  bool _fitted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _factory ??= BranchMarkerFactory(MediaQuery.devicePixelRatioOf(context));
  }

  /// Only branches the owner placed on the map.
  static List<Branch> _located(List<Branch> all) => [
    for (final b in all)
      if (b.lat != null && b.lng != null) b,
  ];

  static LatLng _pos(Branch b) => LatLng(b.lat!, b.lng!);

  Branch? get _selected {
    for (final b in _branches) {
      if (b.id == _selectedId) return b;
    }
    return null;
  }

  Future<void> _rebuildMarkers() async {
    final factory = _factory;
    if (factory == null) return;
    final branches = _branches;
    final markers = <Marker>{};
    for (final b in branches) {
      final selected = b.id == _selectedId;
      markers.add(
        Marker(
          markerId: MarkerId(b.id),
          position: _pos(b),
          icon: await factory.forBranch(b, selected: selected),
          anchor: BranchMarkerFactory.anchor,
          zIndexInt: selected ? 2 : 1,
          consumeTapEvents: true,
          onTap: () => _select(b),
        ),
      );
    }
    if (!mounted || !identical(branches, _branches)) return;
    setState(() => _markers = markers);
  }

  void _setBranches(List<Branch> all) {
    final located = _located(all);
    if (_sameIds(located, _branches)) return;
    _branches = located;
    // Start on the cart's branch when it is on the map.
    final current = ref.read(currentBranchProvider);
    if (_selectedId == null && current != null) {
      if (located.any((b) => b.id == current.id)) _selectedId = current.id;
    }
    _rebuildMarkers();
    _fitAll();
  }

  static bool _sameIds(List<Branch> a, List<Branch> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i].id == b[i].id].every((x) => x);

  Future<void> _select(Branch b) async {
    setState(() => _selectedId = b.id);
    _rebuildMarkers();
    final map = await _controller.future;
    await map.animateCamera(CameraUpdate.newLatLng(_pos(b)));
  }

  /// Zooms to show every pin (or close in on the only one).
  Future<void> _fitAll({bool force = false}) async {
    if (_branches.isEmpty) return;
    if (_fitted && !force) return;
    final map = await _controller.future;
    // The map needs a size before it can fit bounds.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    _fitted = true;
    if (_branches.length == 1) {
      await map.animateCamera(
        CameraUpdate.newLatLngZoom(_pos(_branches.first), 15),
      );
      return;
    }
    var south = _branches.first.lat!, north = south;
    var west = _branches.first.lng!, east = west;
    for (final b in _branches) {
      if (b.lat! < south) south = b.lat!;
      if (b.lat! > north) north = b.lat!;
      if (b.lng! < west) west = b.lng!;
      if (b.lng! > east) east = b.lng!;
    }
    await map.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        64,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(branchesProvider);
    final all = async.value;
    if (all != null) {
      // After this frame: it sets state.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setBranches(all);
      });
    }
    final located = all == null ? const <Branch>[] : _located(all);
    final selected = _selected;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: located.isEmpty ? _fallback : _pos(located.first),
                zoom: 12,
              ),
              style: AppColors.isDark ? _darkStyle : _style,
              markers: _markers,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: false,
              // Keeps the Google logo above the branch card.
              padding: EdgeInsets.only(
                bottom: selected == null ? bottomInset : 190 + bottomInset,
              ),
              onMapCreated: (c) {
                if (!_controller.isCompleted) _controller.complete(c);
              },
              onTap: (_) {
                if (_selectedId == null) return;
                setState(() => _selectedId = null);
                _rebuildMarkers();
              },
            ),
          ),
          // Top bar: back, title, fit-all.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.page,
                vertical: AppSpace.md,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: AppIcons.back,
                    onTap: () => Navigator.of(context).maybePop(),
                    color: AppColors.ink,
                    size: AppSize.roundButton,
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Container(
                      height: AppSize.roundButton,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.x3l,
                      ),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.line),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.shadow.withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        context.s.branchesOnMap,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: display(AppFont.titleMd, color: AppColors.ink),
                      ),
                    ),
                  ),
                  if (located.length > 1) ...[
                    const SizedBox(width: AppSpace.md),
                    Semantics(
                      label: context.s.showAllBranches,
                      child: RoundIconButton(
                        icon: AppIcons.fitAll,
                        onTap: () => _fitAll(force: true),
                        color: AppColors.green,
                        size: AppSize.roundButton,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (async.isLoading && all == null)
            const Center(
              child: CircularProgressIndicator(strokeCap: StrokeCap.round),
            )
          else if (async.hasError && all == null)
            Center(
              child: ErrorRetry(
                error: async.error!,
                onRetry: () => ref.invalidate(branchesProvider),
              ),
            )
          else if (located.isEmpty)
            Positioned(
              left: AppSpace.page,
              right: AppSpace.page,
              bottom: AppSpace.page + bottomInset,
              child: _Card(
                child: Text(
                  context.s.mapNoBranches,
                  textAlign: TextAlign.center,
                  style: sans(fontSize: AppFont.bodyLg, color: AppColors.muted),
                ),
              ),
            ),
          // The chosen branch's card.
          Positioned(
            left: AppSpace.page,
            right: AppSpace.page,
            bottom: AppSpace.page + bottomInset,
            child: AnimatedSwitcher(
              duration: Motion.medium,
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(a),
                  child: c,
                ),
              ),
              child: selected == null
                  ? const SizedBox.shrink()
                  : _BranchCard(key: ValueKey(selected.id), branch: selected),
            ),
          ),
        ],
      ),
    );
  }
}

/// The white rounded panel the map's bottom content sits in.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.x3l),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: AppColors.shadow.withValues(alpha: 0.16),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: child,
  );
}

/// One branch under the map: logo, name, open state, address, and the
/// "Open branch" / "Directions" buttons.
class _BranchCard extends StatelessWidget {
  const _BranchCard({super.key, required this.branch});

  final Branch branch;

  /// Yandex Maps (popular here) when installed, otherwise Google Maps.
  Future<void> _directions() async {
    final lat = branch.lat, lng = branch.lng;
    if (lat == null || lng == null) return;
    final yandex = Uri.parse(
      'yandexmaps://maps.yandex.ru/?rtext=~$lat,$lng&rtt=auto',
    );
    if (await canLaunchUrl(yandex)) {
      await launchUrl(yandex, mode: LaunchMode.externalApplication);
      return;
    }
    await launchUrl(
      Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final b = branch;
    return _Card(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BranchLogo(branch: b, size: 48),
              const SizedBox(width: AppSpace.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(AppFont.titleLg, color: AppColors.ink),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: b.isOpen
                                ? AppColors.green
                                : AppColors.terracotta,
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Text(
                            b.isOpen
                                ? s.openUntil(b.closesAt)
                                : s.closedOpensAt(b.opensAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: sans(
                              fontSize: AppFont.bodyMd,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (b.address.isNotEmpty) ...[
            const SizedBox(height: AppSpace.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  AppIcons.location,
                  size: AppIcon.sm,
                  color: AppColors.muted,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    b.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sans(fontSize: AppFont.bodyMd, color: AppColors.ink),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.x3l),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: s.directions,
                  style: PillStyle.outline,
                  height: AppSize.buttonSm + 4,
                  fontSize: AppFont.title,
                  onPressed: _directions,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: PillButton(
                  label: s.openBranchPage,
                  height: AppSize.buttonSm + 4,
                  fontSize: AppFont.title,
                  onPressed: () => openBranch(context, b),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
