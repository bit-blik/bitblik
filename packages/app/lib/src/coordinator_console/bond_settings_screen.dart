part of 'dispute_queue_screen.dart';

/// Lets the operator change the taker deposit of the logged-in coordinator.
class _BondSettingsScreen extends StatefulWidget {
  const _BondSettingsScreen({required this.repository});

  final DisputeCaseRepository repository;

  @override
  State<_BondSettingsScreen> createState() => _BondSettingsScreenState();
}

class _BondSettingsScreenState extends State<_BondSettingsScreen> {
  static const _maxPercent = 20.0;
  static const _step = 0.5;
  static const _exampleSats = 100000;

  bool _loading = true;
  bool _saving = false;
  String? _error;
  BondSettings? _settings;
  double _percent = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final settings = await widget.repository.fetchBondSettings();
      if (mounted) _show(settings);
    } catch (error) {
      if (mounted) setState(() => _error = _text(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(BondSettings? settings) => setState(() {
    _settings = settings;
    _percent = settings?.percent ?? 0;
  });

  static String _text(Object error) =>
      error is StateError ? error.message : error.toString();

  Future<void> _save(double? percent) async {
    final settings = _settings!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.repository.setBondPercent(settings, percent);
      if (!mounted) return;
      _show(saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved. The deposit is now ${_label(saved.percent)}.'),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _text(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _label(double percent) =>
      percent > 0 ? '${formatBondPercent(percent)}%' : 'off';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Taker deposit'),
      actions: [
        IconButton(
          tooltip: 'Reload',
          onPressed: _loading || _saving ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_settings case final settings?)
                ..._form(context, settings)
              else if (_error == null)
                const Text(
                  'This coordinator does not support taker deposits yet. '
                  'Update it first.',
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _form(BuildContext context, BondSettings settings) {
    // The environment allows more than the slider usually offers.
    final max = math.max(
      _maxPercent,
      math.max(settings.percent, settings.defaultPercent).ceilToDouble(),
    );
    final note = _percent <= 0
        ? 'Off: anyone can reserve offers for free, including scripts.'
        : _percent > kMaxAutomaticBondPercent
        ? 'Apps pay at most ${_label(kMaxAutomaticBondPercent)} '
              'automatically. Takers will have to confirm every deposit.'
        : null;
    return [
      const Text(
        'Asked of takers without a track record before a reservation counts.',
      ),
      const SizedBox(height: 24),
      Text(
        _percent > 0 ? _label(_percent) : 'Off',
        key: const Key('bond_percent'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.displaySmall,
      ),
      Slider(
        value: _percent,
        max: max,
        divisions: (max / _step).round(),
        label: _label(_percent),
        onChanged: _saving ? null : (value) => setState(() => _percent = value),
      ),
      Text(
        'For an offer of $_exampleSats sats: '
        '${_percent > 0 ? takerBondSats(_exampleSats, _percent) : 0} sats',
        textAlign: TextAlign.center,
      ),
      if (note != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(
            note,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _saving || _percent == settings.percent
            ? null
            : () => _save(_percent),
        child: _saving
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Save'),
      ),
      if (!settings.usesDefault)
        TextButton(
          onPressed: _saving ? null : () => _save(null),
          child: Text('Use default (${_label(settings.defaultPercent)})'),
        ),
      const SizedBox(height: 16),
      const Text(
        'Applies to the next reservation, without a restart. Deposits already '
        'asked for keep their amount.',
        textAlign: TextAlign.center,
      ),
    ];
  }
}
