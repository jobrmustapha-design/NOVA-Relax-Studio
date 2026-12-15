import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/nova_theme.dart';
import '../core/widgets.dart';

/// Public legal pages, to fill in before store submission.
///
/// Leave empty to keep the corresponding link disabled on the paywall.
/// NOTE: the project has no URL-launcher dependency yet; once these are
/// set, tapping a link shows the address in a dialog (copyable) until
/// the integrator wires a real browser launch.
const String kPaywallPrivacyUrl = '';
const String kPaywallTermsUrl = '';

/// Fallback prices shown only when the store did not provide a price
/// for a plan. Always paired with the `paywall.indicative` notice.
const Map<String, String> _kIndicativePrices = <String, String>{
  'monthly': '4,99 €',
  'annual': '29,99 €',
  'lifetime': '49,99 €',
};

/// Premium paywall for NOVA Relax Studio.
///
/// Honest by design: the Free/Premium comparison only lists features
/// that really exist (5 free + 7 Premium experiences, daily pause,
/// no ads, extra themes, premium ambiences, guided programmes), prices come from [storePrices] when
/// the store provides them and are otherwise clearly labelled
/// indicative, and restoring a purchase is always visible.
///
/// Language follows the app locale (set from settings in `main.dart`),
/// so no settings object is needed here. Layout is fully directional:
/// RTL (Arabic) mirrors without any hard-coded left/right.
class PaywallPage extends StatelessWidget {
  const PaywallPage({
    super.key,
    this.storePrices,
    this.onPurchase,
    this.onRestore,
    this.isPremium = false,
  });

  /// Localized store prices by plan id ('monthly' / 'annual' /
  /// 'lifetime'), e.g. from Google Play. Missing entries fall back to
  /// indicative prices with an explicit notice.
  final Map<String, String>? storePrices;

  /// Called with the selected plan id: 'monthly', 'annual' or
  /// 'lifetime'. Null disables the purchase button.
  final void Function(String plan)? onPurchase;

  /// Called when the user taps "restore purchases". Null disables it.
  final VoidCallback? onRestore;

  /// True when Premium is already active: plans are shown for
  /// reference, purchase is disabled and a "current plan" banner shows.
  final bool isPremium;

  String _priceFor(String plan) =>
      storePrices?[plan] ?? _kIndicativePrices[plan]!;

  bool get _usesIndicativePrice =>
      _kIndicativePrices.keys.any((plan) => storePrices?[plan] == null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = S(Localizations.localeOf(context).languageCode);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: strings.t('back'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 32),
              children: <Widget>[
                _buildHero(context, strings),
                if (isPremium) ...<Widget>[
                  const SizedBox(height: 16),
                  _buildCurrentBanner(context, strings),
                ],
                const SizedBox(height: 24),
                _buildComparison(context, strings),
                const SizedBox(height: 24),
                _PlanSelector(
                  strings: strings,
                  priceFor: _priceFor,
                  isPremium: isPremium,
                  onPurchase: onPurchase,
                ),
                if (_usesIndicativePrice) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.t('paywall.indicative'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: onRestore,
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(strings.t('paywall.restore')),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  strings.t('paywall.autoRenew'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: <Widget>[
                    TextButton(
                      onPressed: kPaywallPrivacyUrl.isEmpty
                          ? null
                          : () => _showLink(
                                context,
                                strings,
                                strings.t('paywall.privacy'),
                                kPaywallPrivacyUrl,
                              ),
                      child: Text(strings.t('paywall.privacy')),
                    ),
                    TextButton(
                      onPressed: kPaywallTermsUrl.isEmpty
                          ? null
                          : () => _showLink(
                                context,
                                strings,
                                strings.t('paywall.terms'),
                                kPaywallTermsUrl,
                              ),
                      child: Text(strings.t('paywall.terms')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero(BuildContext context, S strings) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        children: <Widget>[
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    NovaColors.deepNavy,
                    NovaColors.navy,
                    NovaColors.cyan,
                  ],
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                ),
              ),
            ),
          ),
          // Decorative orb behind the text, mostly outside the card,
          // with end-side padding reserved below so nothing overlaps.
          const PositionedDirectional(
            end: -40,
            top: -40,
            child: IgnorePointer(
              child: GradientOrb(color: NovaColors.gold, size: 120),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(24, 28, 96, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: NovaColors.gold,
                  ),
                  child: const Icon(
                    Icons.workspace_premium_rounded,
                    color: NovaColors.deepNavy,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    strings.t('paywall.title'),
                    softWrap: true,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  strings.t('paywall.subtitle'),
                  softWrap: true,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentBanner(BuildContext context, S strings) {
    final theme = Theme.of(context);
    return GlassCard(
      borderColor: NovaColors.gold.withValues(alpha: 0.65),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.check_circle_rounded,
            color: NovaColors.gold,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.t('paywall.current'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparison(BuildContext context, S strings) {
    final theme = Theme.of(context);
    // (feature key, included in Free, included in Premium) — modèle
    // 5 gratuites / 7 Premium du 15/12/2026, fonctions réelles
    // uniquement. Le déblocage unique préparé n'est pas vendu ici :
    // aucun produit, aucun prix, aucune ligne.
    const rows = <(String, bool, bool)>[
      ('paywall.feature.freeExperiences', true, true),
      ('paywall.feature.premiumExperiences', false, true),
      ('paywall.feature.dailyPause', true, true),
      ('paywall.feature.favorites', true, true),
      ('paywall.feature.noAds', false, true),
      ('paywall.feature.themes', false, true),
      ('paywall.feature.ambiences', false, true),
      ('paywall.feature.guided', false, true),
    ];

    Widget headerCell(String label, {required bool premium}) {
      return SizedBox(
        width: 72,
        child: Text(
          label,
          textAlign: TextAlign.center,
          softWrap: true,
          style: theme.textTheme.labelLarge?.copyWith(
            color: premium ? NovaColors.gold : null,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    Widget mark(bool included, {required bool premium}) {
      return SizedBox(
        width: 72,
        child: Icon(
          included ? Icons.check_rounded : Icons.remove_rounded,
          size: 22,
          color: included
              ? (premium ? NovaColors.gold : theme.colorScheme.primary)
              : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
          semanticLabel: strings.t(
            included ? 'paywall.included' : 'paywall.notIncluded',
          ),
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 12, 10),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Expanded(child: SizedBox.shrink()),
              headerCell(strings.t('paywall.free'), premium: false),
              headerCell(strings.t('paywall.premium'), premium: true),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      strings.t(rows[i].$1),
                      softWrap: true,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        height: 1.35,
                      ),
                    ),
                  ),
                  mark(rows[i].$2, premium: false),
                  mark(rows[i].$3, premium: true),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showLink(
    BuildContext context,
    S strings,
    String title,
    String url,
  ) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SelectableText(url),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(strings.t('done')),
          ),
        ],
      ),
    );
  }
}

/// Selectable plan cards + purchase button. Kept stateful privately so
/// [PaywallPage] itself stays a [StatelessWidget] with the imposed API.
class _PlanSelector extends StatefulWidget {
  const _PlanSelector({
    required this.strings,
    required this.priceFor,
    required this.isPremium,
    required this.onPurchase,
  });

  final S strings;
  final String Function(String plan) priceFor;
  final bool isPremium;
  final void Function(String plan)? onPurchase;

  @override
  State<_PlanSelector> createState() => _PlanSelectorState();
}

class _PlanSelectorState extends State<_PlanSelector> {
  String _selected = 'annual';

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    // (plan id, label key, period key, highlighted as best value)
    const plans = <(String, String, String, bool)>[
      ('monthly', 'paywall.monthly', 'paywall.perMonth', false),
      ('annual', 'paywall.annual', 'paywall.perYear', true),
      ('lifetime', 'paywall.lifetime', 'paywall.once', false),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < plans.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 12),
          _buildPlanCard(
            context,
            plan: plans[i].$1,
            label: strings.t(plans[i].$2),
            period: strings.t(plans[i].$3),
            bestValue: plans[i].$4,
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: widget.isPremium || widget.onPurchase == null
              ? null
              : () => widget.onPurchase!(_selected),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          child: Text(
            widget.isPremium
                ? strings.t('paywall.current')
                : strings.t('paywall.cta'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _buildPlanCard(
    BuildContext context, {
    required String plan,
    required String label,
    required String period,
    required bool bestValue,
  }) {
    final theme = Theme.of(context);
    final strings = widget.strings;
    final selected = _selected == plan;
    final enabled = !widget.isPremium;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '$label — ${widget.priceFor(plan)} $period',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: selected
              ? NovaColors.gold.withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.14 : 0.18,
                )
              : theme.colorScheme.surfaceContainerLow,
          border: Border.all(
            color:
                selected ? NovaColors.gold : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: enabled ? () => setState(() => _selected = plan) : null,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 20, 16),
              child: Row(
                children: <Widget>[
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected
                        ? NovaColors.gold
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              label,
                              softWrap: true,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (bestValue)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: NovaColors.gold,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  strings.t('paywall.bestValue'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: NovaColors.deepNavy,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          period,
                          softWrap: true,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Price scales down rather than truncating on very
                  // narrow screens or long localized store prices.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        widget.priceFor(plan),
                        maxLines: 1,
                        softWrap: false,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
