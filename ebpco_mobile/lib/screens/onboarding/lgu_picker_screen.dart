import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../../core/config/tenant_store.dart';
import '../../theme/app_colors.dart';

/// Which municipality is this person applying to?
///
/// ## Why the app has to ask
///
/// One build, one store listing, every LGU. There is no subdomain to read the
/// answer from the way the web portals can, and baking it in would mean a
/// separate app submission — and a separate review wait — for every
/// municipality that signs up.
///
/// ## Shown once, and only when it is needed
///
/// A single-tenant deployment never sees this screen: if the API lists one
/// municipality, it is chosen silently and the person goes straight on. Making
/// someone pick from a list of one is a question with no information in it.
///
/// ## What happens when the list cannot be fetched
///
/// The screen says so and offers to retry, rather than showing an empty list
/// that reads as "no municipalities use this". It does not fall back to a
/// guess: picking the wrong LGU would send someone's building permit
/// application to another town's building official.
class LguPickerScreen extends StatefulWidget {
  const LguPickerScreen({super.key, required this.onChosen});

  /// Where to go once a municipality is settled on.
  final VoidCallback onChosen;

  @override
  State<LguPickerScreen> createState() => _LguPickerScreenState();
}

class _Municipality {
  const _Municipality(this.slug, this.name);
  final String slug;
  final String name;
}

class _LguPickerScreenState extends State<LguPickerScreen> {
  List<_Municipality> _all = const [];
  String _filter = '';
  String? _selected;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await http
          .get(Uri.parse('${AppConfig.apiBaseUrl}/municipalities'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw http.ClientException('status ${response.statusCode}');
      }
      final body = jsonDecode(response.body);
      if (body is! List) throw const FormatException('expected a list');

      final parsed = <_Municipality>[];
      for (final entry in body) {
        if (entry is! Map) continue;
        final slug = entry['slug'];
        final name = entry['name'];
        if (slug is String && name is String && slug.isNotEmpty && name.isNotEmpty) {
          parsed.add(_Municipality(slug, name));
        }
      }
      parsed.sort((a, b) => a.name.compareTo(b.name));

      if (!mounted) return;

      // A list of one is not a choice. Take it and move on.
      if (parsed.length == 1) {
        await TenantStore.instance.choose(slug: parsed.first.slug, name: parsed.first.name);
        if (!mounted) return;
        widget.onChosen();
        return;
      }

      setState(() {
        _all = parsed;
        _loading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'The list of municipalities could not be loaded.';
      });
    }
  }

  Future<void> _confirm() async {
    final slug = _selected;
    if (slug == null) return;
    final chosen = _all.firstWhere((m) => m.slug == slug);
    await TenantStore.instance.choose(slug: chosen.slug, name: chosen.name);
    if (!mounted) return;
    widget.onChosen();
  }

  List<_Municipality> get _visible {
    if (_filter.trim().isEmpty) return _all;
    final needle = _filter.trim().toLowerCase();
    return _all.where((m) => m.name.toLowerCase().contains(needle)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gray50,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select your LGU',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Choose the municipality you are applying to. You can change this '
                'later in Profile.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.gray600,
                    ),
              ),
              const SizedBox(height: 18),
              if (!_loading && _error == null && _all.isNotEmpty)
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search municipality',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _filter = value),
                ),
              const SizedBox(height: 12),
              Expanded(child: _body(context)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _selected == null ? null : _confirm,
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.gray600),
            ),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }

    final visible = _visible;
    if (visible.isEmpty) {
      return Center(
        child: Text(
          _all.isEmpty
              ? 'No municipality is using eBPCO yet.'
              : 'No municipality matches "$_filter".',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.gray600),
        ),
      );
    }

    return ListView.separated(
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final municipality = visible[index];
        final chosen = municipality.slug == _selected;
        return InkWell(
          onTap: () => setState(() => _selected = municipality.slug),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: chosen ? AppColors.primary50 : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: chosen ? AppColors.primary500 : AppColors.gray200,
                width: chosen ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    municipality.name,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ),
                if (chosen) const Icon(Icons.check, size: 20),
              ],
            ),
          ),
        );
      },
    );
  }
}
