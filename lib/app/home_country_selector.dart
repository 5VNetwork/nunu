part of 'home.dart';

class Selector extends StatelessWidget {
  const Selector({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: colorScheme.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (ctx) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.9,
            ),
            child: _LocationSheet(),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: colorScheme.brightness == Brightness.dark
              ? colorScheme.surfaceOverlayLight
              : colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colorScheme.borderLight),
        ),
        child: BlocBuilder<ChoiceCubit, Choice>(
          buildWhen: (previous, current) => previous.country != current.country,
          builder: (ctx, state) {
            return Row(
              children: [
                getCountryIcon(state.country, height: 28, width: 28),
                const SizedBox(width: 15),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.currentLocation,
                      style: TextStyle(
                        color: colorScheme.onSurface.withOpacity(0.70),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _getSelectionLabel(context, state),
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  color: colorScheme.onSurface.withOpacity(0.70),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _getSelectionLabel(BuildContext context, Choice state) {
    final l10n = AppLocalizations.of(context)!;
    if (state.country.isEmpty) {
      return l10n.auto;
    }
    return getLocalizedCountryName(context, state.country);
  }
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet();

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

enum _LocationSortMode { none, speed, ping }

class _LocationSheetState extends State<_LocationSheet> {
  static const _sortModeKey = 'locationSortMode';
  static const _sortBySpeedKey = 'locationSortBySpeed';

  List<String> _recentlyUsedCountries = [];
  SharedPreferences? _pref;
  bool _fetchOnce = false;
  bool _testingAllLatency = false;
  bool _testingAllSpeed = false;
  _LocationSortMode _sortMode = _LocationSortMode.none;
  final Set<String> _testingCountries = {};

  @override
  void initState() {
    super.initState();
    _loadPrefs(context.read<SharedPreferences>());
    HandlerResultsStore.instance.reload();
  }

  void _loadPrefs(SharedPreferences pref) {
    _pref = pref;
    _recentlyUsedCountries = pref.getStringList('recentlyUsedCountries') ?? [];
    final stored = pref.getString(_sortModeKey);
    if (stored != null) {
      _sortMode = _LocationSortMode.values.firstWhere(
        (m) => m.name == stored,
        orElse: () => _LocationSortMode.none,
      );
    } else if (pref.getBool(_sortBySpeedKey) ?? false) {
      _sortMode = _LocationSortMode.speed;
    }
  }

  Future<void> _toggleSortMode(_LocationSortMode mode) async {
    final next = _sortMode == mode ? _LocationSortMode.none : mode;
    setState(() => _sortMode = next);
    await _pref?.setString(_sortModeKey, next.name);
  }

  Future<void> _saveRecentlyUsedCountries() async {
    if (_pref != null) {
      await _pref!.setStringList(
        'recentlyUsedCountries',
        _recentlyUsedCountries,
      );
    }
  }

  void _rememberCountry(String country) {
    if (country.isEmpty) return;
    if (!_recentlyUsedCountries.contains(country)) {
      _recentlyUsedCountries.insert(0, country);
    } else {
      _recentlyUsedCountries.remove(country);
      _recentlyUsedCountries.insert(0, country);
    }
    if (_recentlyUsedCountries.length > 10) {
      _recentlyUsedCountries = _recentlyUsedCountries.take(10).toList();
    }
    _saveRecentlyUsedCountries();
  }

  Future<String?> _readFetchResultJson() async {
    return context.read<FetchResultProvider>().readFetchResultJson();
  }

  int _sortSpeedForCountry(String country) =>
      HandlerResultsStore.instance.forCountry(country).speed;

  int _sortPingForCountry(String country) =>
      HandlerResultsStore.instance.forCountry(country).ping;

  Future<void> _runLatencyTest() async {
    if (_testingAllLatency) return;
    final fetchResultJson = await _readFetchResultJson();
    if (fetchResultJson == null || fetchResultJson.isEmpty) return;
    setState(() => _testingAllLatency = true);
    try {
      final runner = HandlerTestRunner(api: context.read<XApiClient>());
      await runner.testUsableAll(fetchResultJson);
    } on StateError catch (e) {
      logger.w('latency test skipped', error: e);
      if (mounted) snack(e.message);
    } catch (e) {
      logger.e('latency test failed', error: e);
      if (mounted) snack(e.toString());
    } finally {
      if (mounted) setState(() => _testingAllLatency = false);
    }
  }

  Future<void> _runSpeedTest() async {
    if (_testingAllSpeed) return;
    final fetchResultJson = await _readFetchResultJson();
    if (fetchResultJson == null || fetchResultJson.isEmpty) return;
    setState(() => _testingAllSpeed = true);
    try {
      final runner = HandlerTestRunner(api: context.read<XApiClient>());
      await runner.testSpeedAll(fetchResultJson);
    } on StateError catch (e) {
      logger.w('speed test skipped', error: e);
      if (mounted) snack(e.message);
    } catch (e) {
      logger.e('speed test failed', error: e);
      if (mounted) snack(e.toString());
    } finally {
      if (mounted) setState(() => _testingAllSpeed = false);
    }
  }

  Future<void> _runCountryTest(String country) async {
    if (country.isEmpty || _testingCountries.contains(country)) return;
    final fetchResultJson = await _readFetchResultJson();
    if (fetchResultJson == null || fetchResultJson.isEmpty) return;
    setState(() => _testingCountries.add(country));
    try {
      final runner = HandlerTestRunner(api: context.read<XApiClient>());
      // Clear ping+speed once so the UI does not flash old values between phases.
      await HandlerResultsStore.instance.clearResults(country: country);
      await runner.testUsableAll(
        fetchResultJson,
        country: country,
        clear: false,
      );
      if (!mounted) return;
      await runner.testSpeedAll(
        fetchResultJson,
        country: country,
        clear: false,
      );
    } on StateError catch (e) {
      logger.w('country test skipped', error: e);
      if (mounted) snack(e.message);
    } catch (e) {
      logger.e('country test failed', error: e);
      if (mounted) snack(e.toString());
    } finally {
      if (mounted) setState(() => _testingCountries.remove(country));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final choice = context.read<ChoiceCubit>().state;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: l10n.statusTest,
                onPressed: _testingAllLatency ? null : _runLatencyTest,
                icon: _testingAllLatency
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : const Icon(Icons.timer_outlined),
              ),
              const SizedBox(width: 2),
              IconButton(
                tooltip: l10n.speedTest,
                onPressed: _testingAllSpeed ? null : _runSpeedTest,
                icon: _testingAllSpeed
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : const Icon(Icons.speed_rounded),
              ),
              const SizedBox(width: 4),
              _LocationSortButton(
                label: l10n.latency,
                active: _sortMode == _LocationSortMode.ping,
                onPressed: () => _toggleSortMode(_LocationSortMode.ping),
              ),
              const SizedBox(width: 12),
              _LocationSortButton(
                label: l10n.speed,
                active: _sortMode == _LocationSortMode.speed,
                onPressed: () => _toggleSortMode(_LocationSortMode.speed),
              ),
              const Spacer(),
              StatefulBuilder(
                builder: (ctx, setState) {
                  if (_fetchOnce) {
                    return const SizedBox.shrink();
                  }
                  return IconButton(
                    tooltip: l10n.dataRefresh,
                    onPressed: () {
                      setState(() {
                        _fetchOnce = true;
                      });
                      context.read<FetchResultProvider>().fetch(
                        reason: 'refresh',
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: ListenableBuilder(
              listenable: HandlerResultsStore.instance,
              builder: (context, _) {
                return Consumer<FetchResultProvider>(
                  builder: (ctx, p, child) {
                    if (p.fetching) {
                      return const SizedBox(
                        height: 100,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    } else if (p.fetchResult != null) {
                      return _CountryTab(
                        fetchResult: p.fetchResult!,
                        currentCountry: choice.country,
                        recentlyUsedCountries: _recentlyUsedCountries,
                        onRememberCountry: _rememberCountry,
                        sortMode: _sortMode,
                        testingCountries: _testingCountries,
                        sortSpeedFor: _sortSpeedForCountry,
                        sortPingFor: _sortPingForCountry,
                        onTest: _runCountryTest,
                      );
                    } else if (p.fetchError != null) {
                      return Center(
                        child: Column(
                          children: [
                            Text(
                              p.fetchError!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.error.withOpacity(0.70),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton(
                              onPressed: () async {
                                p.makeSureFetchResult();
                              },
                              child: Text(l10n.retry),
                            ),
                          ],
                        ),
                      );
                    } else {
                      logger.e('This should not happen');
                      return Center(
                        child: Column(
                          children: [
                            ElevatedButton(
                              onPressed: () async {
                                p.makeSureFetchResult();
                              },
                              child: const Text('Fetch'),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

int _comparePingAsc(int a, int b) {
  // Unknown (≤0) sorts last; otherwise lower ping first.
  final ra = a <= 0 ? 1 << 30 : a;
  final rb = b <= 0 ? 1 << 30 : b;
  return ra.compareTo(rb);
}

class _CountryTab extends StatelessWidget {
  const _CountryTab({
    required this.fetchResult,
    required this.currentCountry,
    required this.recentlyUsedCountries,
    required this.onRememberCountry,
    required this.sortMode,
    required this.testingCountries,
    required this.sortSpeedFor,
    required this.sortPingFor,
    required this.onTest,
  });

  final FetchResult fetchResult;
  final String currentCountry;
  final List<String> recentlyUsedCountries;
  final void Function(String country) onRememberCountry;
  final _LocationSortMode sortMode;
  final Set<String> testingCountries;
  final int Function(String country) sortSpeedFor;
  final int Function(String country) sortPingFor;
  final void Function(String country) onTest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final mainCountries = fetchResult.mains.map((e) => e.country);
    final fallbackCountries = fetchResult.fallbacks.map((e) => e.country);
    final allCountries = [...mainCountries, ...fallbackCountries];
    final allCountriesSet = allCountries.toSet();
    bool currentCountryIsUnselectable = false;
    if (currentCountry.isNotEmpty &&
        !allCountriesSet.contains(currentCountry)) {
      allCountriesSet.add(currentCountry);
      currentCountryIsUnselectable = true;
    }
    final sortedCountries = allCountriesSet.toList();
    if (sortMode == _LocationSortMode.speed) {
      sortedCountries.sort((a, b) {
        final speedA = sortSpeedFor(a);
        final speedB = sortSpeedFor(b);
        if (speedA != speedB) return speedB.compareTo(speedA);
        return getLocalizedCountryName(
          context,
          a,
        ).compareTo(getLocalizedCountryName(context, b));
      });
    } else if (sortMode == _LocationSortMode.ping) {
      sortedCountries.sort((a, b) {
        final cmp = _comparePingAsc(sortPingFor(a), sortPingFor(b));
        if (cmp != 0) return cmp;
        return getLocalizedCountryName(
          context,
          a,
        ).compareTo(getLocalizedCountryName(context, b));
      });
    } else {
      sortedCountries.sort((a, b) {
        if (recentlyUsedCountries.contains(a)) {
          return -1;
        }
        if (recentlyUsedCountries.contains(b)) {
          return 1;
        }
        return 0;
      });
    }

    return ListView.builder(
      shrinkWrap: true,
      itemCount: sortedCountries.length + 1,
      itemBuilder: (ctx, index) {
        String country = '';
        if (index != 0) {
          country = sortedCountries[index - 1];
        }
        final isCurrent = country == currentCountry;
        final title = index == 0
            ? AppLocalizations.of(context)!.auto
            : getLocalizedCountryName(context, country);

        late Widget icon;
        if (index == 0) {
          icon = Icon(Icons.language, size: 28, color: colorScheme.onSurface);
        } else {
          icon = getCountryIcon(country, height: 28, width: 28);
        }

        final currentUnavailable =
            index > 0 && isCurrent && currentCountryIsUnselectable;

        final countryMetrics = HandlerResultsStore.instance.forCountry(country);

        return _SelectionTile(
          isCurrent: isCurrent,
          currentUnavailable: currentUnavailable,
          icon: icon,
          title: title,
          metrics: index == 0
              ? AggregatedHandlerMetrics(
                  usable: countryMetrics.usable,
                  speed: 0,
                  ping: 0,
                )
              : countryMetrics,
          sortMode: sortMode,
          testing: index > 0 && testingCountries.contains(country),
          onTest: index == 0 ? null : () => onTest(country),
          onTap: currentUnavailable
              ? null
              : () async {
                  if (!isCurrent) {
                    onRememberCountry(country);
                    await context.read<ChoiceCubit>().changeCountry(country);
                  }
                  if (context.mounted) {
                    Navigator.pop(context);
                  }
                },
        );
      },
    );
  }
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    required this.isCurrent,
    required this.currentUnavailable,
    required this.icon,
    required this.title,
    required this.onTap,
    this.metrics,
    this.sortMode = _LocationSortMode.none,
    this.onTest,
    this.testing = false,
  });

  final bool isCurrent;
  final bool currentUnavailable;
  final Widget icon;
  final String title;
  final VoidCallback? onTap;
  final AggregatedHandlerMetrics? metrics;
  final _LocationSortMode sortMode;
  final VoidCallback? onTest;
  final bool testing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      decoration: BoxDecoration(
        color: isCurrent
            ? colorScheme.primary.withOpacity(0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Opacity(
        opacity: currentUnavailable ? 0.5 : 1.0,
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 16, right: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isCurrent
                  ? colorScheme.primary.withOpacity(0.2)
                  : colorScheme.surfaceOverlay,
              shape: BoxShape.circle,
            ),
            child: icon,
          ),
          subtitle: currentUnavailable
              ? Text(
                  l10n.currentLocationUnavailable,
                  style: TextStyle(
                    color: colorScheme.error.withOpacity(0.70),
                    fontSize: 12,
                  ),
                )
              : null,
          title: Text(
            title,
            style: TextStyle(
              color: isCurrent ? colorScheme.primary : colorScheme.onSurface,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (metrics != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: _HandlerMetricsTrailing(
                    metrics: metrics!,
                    sortMode: sortMode,
                  ),
                ),
              if (onTest != null)
                IconButton(
                  tooltip: '${l10n.statusTest} · ${l10n.speedTest}',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: testing ? null : onTest,
                  icon: testing
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.primary,
                          ),
                        )
                      : Icon(
                          Icons.speed_outlined,
                          color: colorScheme.onSurface.withOpacity(0.55),
                        ),
                ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _HandlerMetricsTrailing extends StatelessWidget {
  const _HandlerMetricsTrailing({
    required this.metrics,
    this.sortMode = _LocationSortMode.none,
  });

  final AggregatedHandlerMetrics metrics;
  final _LocationSortMode sortMode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final speedText = formatSpeedBytesPerSec(metrics.speed);
    final pingText = formatPingMs(metrics.ping);
    final IconData usableIcon;
    final Color usableColor;
    switch (metrics.usable) {
      case UsableStatus.ok:
        usableIcon = Icons.check_circle_outline;
        usableColor = Colors.green;
      case UsableStatus.down:
        usableIcon = Icons.cancel_outlined;
        usableColor = colorScheme.error;
      case UsableStatus.unknown:
        usableIcon = Icons.remove_circle_outline;
        usableColor = colorScheme.onSurface.withOpacity(0.35);
    }

    final normalStyle = TextStyle(
      fontSize: 12,
      color: colorScheme.onSurface.withOpacity(0.70),
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final highlightStyle = TextStyle(
      fontSize: 12,
      color: colorScheme.primary,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final metricsColumn = <Widget>[
      if (speedText.isNotEmpty)
        Text(
          speedText,
          style: sortMode == _LocationSortMode.speed
              ? highlightStyle
              : normalStyle,
        ),
      if (pingText.isNotEmpty)
        Text(
          pingText,
          style: sortMode == _LocationSortMode.ping
              ? highlightStyle
              : normalStyle,
        ),
    ];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (metrics.usable != UsableStatus.unknown) ...[
          Icon(usableIcon, size: 18, color: usableColor),
          if (metricsColumn.isNotEmpty) const SizedBox(width: 8),
        ],
        if (metricsColumn.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: metricsColumn,
          ),
      ],
    );
  }
}

class _LocationSortButton extends StatelessWidget {
  const _LocationSortButton({
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final color = active
        ? colorScheme.primary
        : colorScheme.onSurface.withOpacity(0.55);
    return Tooltip(
      message: '${l10n.sort}: $label',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sort_rounded, size: 20, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Countries {
  List<String> popular;
  List<String> others;

  Countries({required this.popular, required this.others});

  factory Countries.fromJson(Map<String, dynamic> json) {
    return Countries(
      popular: (json['popular'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      others: (json['others'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'popular': popular, 'others': others};
  }
}
