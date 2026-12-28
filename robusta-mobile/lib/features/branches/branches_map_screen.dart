import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart';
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
import 'my_location_marker.dart';

/// Opens the map of every branch (home header button, profile row).
void openBranchesMap(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const BranchesMapScreen()));

/// Every branch with a location as a pin on a Yandex map — its logo in a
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
  static const _fallback = Point(latitude: 41.3111, longitude: 69.2797);

  final _controller = Completer<YandexMapController>();
  BranchMarkerFactory? _factory;
  List<MapObject> _markers = const [];
  String? _selectedId;
  List<Branch> _branches = const [];
  bool _fitted = false;

  /// The customer's own position, once they allowed it. It stays on the phone.
  Position? _me;
  Uint8List? _meIcon;
  StreamSubscription<Position>? _meUpdates;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _showMeIfAllowed();
  }

  @override
  void dispose() {
    _meUpdates?.cancel();
    super.dispose();
  }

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

  static Point _pos(Branch b) => Point(latitude: b.lat!, longitude: b.lng!);

  static const _move = MapAnimation(duration: 0.4);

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
    final markers = <MapObject>[];
    // The pin bitmaps are drawn at the screen's pixel density, and the map
    // shows them pixel for pixel on both platforms: no scaling needed.
    for (final b in branches) {
      final selected = b.id == _selectedId;
      markers.add(
        PlacemarkMapObject(
          mapId: MapObjectId('branch-${b.id}'),
          point: _pos(b),
          opacity: 1,
          zIndex: selected ? 2 : 1,
          consumeTapEvents: true,
          onTap: (_, _) => _select(b),
          icon: PlacemarkIcon.single(
            PlacemarkIconStyle(
              image: BitmapDescriptor.fromBytes(
                await factory.forBranch(b, selected: selected),
              ),
              anchor: BranchMarkerFactory.anchor,
              scale: selected ? 1.2 : 1.0,
            ),
          ),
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
    final at = await map.getCameraPosition();
    await map.moveCamera(
      CameraUpdate.newCameraPosition(at.copyWith(target: _pos(b))),
      animation: _move,
    );
  }

  static bool _allowed(LocationPermission p) =>
      p == LocationPermission.whileInUse || p == LocationPermission.always;

  /// Shows the dot straight away for someone who allowed it before. Never
  /// asks: that only happens on the "my location" button.
  Future<void> _showMeIfAllowed() async {
    try {
      if (_allowed(await Geolocator.checkPermission())) await _followMe();
    } on Exception {
      // No dot; the button says why when tapped.
    }
  }

  /// Draws the dot and keeps it up to date while the map is open.
  Future<void> _followMe() async {
    if (!mounted) return;
    final icon = _meIcon ??= await paintMyLocationMarker(
      MediaQuery.devicePixelRatioOf(context),
    );
    if (!mounted || _meUpdates != null) return;
    _meIcon = icon;
    _meUpdates =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(distanceFilter: 5),
        ).listen(
          (p) => setState(() => _me = p),
          // Keeps the last known spot; the next tap starts again.
          onError: (Object _) => _meUpdates = null,
          cancelOnError: true,
        );
  }

  /// The "my location" button: asks for permission if needed, then centres the
  /// map on the customer.
  Future<void> _goToMe() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          showMessage(
            context,
            context.s.locationOff,
            actionLabel: context.s.openSettings,
            onAction: Geolocator.openLocationSettings,
          );
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!_allowed(permission)) {
        if (mounted) {
          showMessage(
            context,
            context.s.allowLocation,
            actionLabel: context.s.openSettings,
            onAction: Geolocator.openAppSettings,
          );
        }
        return;
      }
      await _followMe();
      final me =
          _me ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              timeLimit: Duration(seconds: 12),
            ),
          );
      if (!mounted) return;
      setState(() => _me = me);
      final map = await _controller.future;
      await map.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: Point(latitude: me.latitude, longitude: me.longitude),
            // Further out when the phone only shares a rough area.
            zoom: me.accuracy > 1000 ? 12 : 15,
          ),
        ),
        animation: _move,
      );
    } on Exception {
      if (mounted) {
        showMessage(context, context.s.locationNotFound, kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// The dot and, round it, the area the phone may be off by.
  List<MapObject> _meObjects() {
    final me = _me, icon = _meIcon;
    if (me == null || icon == null) return const [];
    final at = Point(latitude: me.latitude, longitude: me.longitude);
    return [
      CircleMapObject(
        mapId: const MapObjectId('me-accuracy'),
        circle: Circle(center: at, radius: me.accuracy),
        strokeWidth: 1,
        strokeColor: myLocationColor.withValues(alpha: 0.35),
        fillColor: myLocationColor.withValues(alpha: 0.12),
      ),
      PlacemarkMapObject(
        mapId: const MapObjectId('me'),
        point: at,
        opacity: 1,
        zIndex: 3,
        icon: PlacemarkIcon.single(
          PlacemarkIconStyle(image: BitmapDescriptor.fromBytes(icon)),
        ),
      ),
    ];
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
      await map.moveCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: _pos(_branches.first), zoom: 15),
        ),
        animation: _move,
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
    // A margin around the pins so none sits under the top bar or the card.
    final padLat = (north - south) * 0.3 + 0.002;
    final padLng = (east - west) * 0.2 + 0.002;
    await map.moveCamera(
      CameraUpdate.newGeometry(
        Geometry.fromBoundingBox(
          BoundingBox(
            southWest: Point(
              latitude: south - padLat,
              longitude: west - padLng,
            ),
            northEast: Point(
              latitude: north + padLat,
              longitude: east + padLng,
            ),
          ),
        ),
      ),
      animation: _move,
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
      // Scaffold lets its body shrink: without this the stack is only as tall
      // as the top bar, and the map with it.
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: YandexMap(
                mapObjects: [..._markers, ..._meObjects()],
                // Yandex's own dark map, matching the app's dark theme.
                nightModeEnabled: AppColors.isDark,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                // Keeps the Yandex logo above the branch card.
                logoAlignment: const MapAlignment(
                  horizontal: HorizontalAlignment.left,
                  vertical: VerticalAlignment.bottom,
                ),
                logoPadding: MapPadding(
                  horizontal: AppSpace.page.round(),
                  vertical: (selected == null ? bottomInset : 190 + bottomInset)
                      .round(),
                ),
                onMapCreated: (c) async {
                  if (!_controller.isCompleted) _controller.complete(c);
                  // YandexMap has no initial camera: start over Tashkent (or
                  // the first branch) until the pins are fitted.
                  await c.moveCamera(
                    CameraUpdate.newCameraPosition(
                      CameraPosition(
                        target: located.isEmpty
                            ? _fallback
                            : _pos(located.first),
                        zoom: 12,
                      ),
                    ),
                  );
                },
                onMapTap: (_) {
                  if (_selectedId == null) return;
                  setState(() => _selectedId = null);
                  _rebuildMarkers();
                },
              ),
            ),
            // Top bar: back, title, fit-all; "my location" under it.
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.page,
                  vertical: AppSpace.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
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
                                  color: AppColors.shadow.withValues(
                                    alpha: 0.08,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              context.s.branchesOnMap,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: display(
                                AppFont.titleMd,
                                color: AppColors.ink,
                              ),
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
                    const SizedBox(height: AppSpace.md),
                    Semantics(
                      label: context.s.myLocation,
                      button: true,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          RoundIconButton(
                            icon: AppIcons.myLocation,
                            onTap: _goToMe,
                            color: myLocationColor,
                            size: AppSize.roundButton,
                          ),
                          if (_locating)
                            const IgnorePointer(
                              child: SizedBox.square(
                                dimension: AppSize.roundButton - 4,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: myLocationColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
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
                    style: sans(
                      fontSize: AppFont.bodyLg,
                      color: AppColors.muted,
                    ),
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
