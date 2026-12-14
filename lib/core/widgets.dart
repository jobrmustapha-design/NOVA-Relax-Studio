import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'nova_theme.dart';

/// Carte « verre dépoli » premium : flou d'arrière-plan, dégradé translucide
/// et liseré fin. S'adapte aux thèmes clair et sombre via le [ColorScheme].
///
/// Aucune taille fixe : la carte épouse son [child] et reste utilisable sur
/// petit écran. Si [onTap] est fourni, toute la carte est tappable avec un
/// retour visuel (splash) et une sémantique de bouton.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Couleur du liseré. Par défaut, un voile clair (sombre) ou bleu nuit
  /// translucide (clair) dérivé du thème.
  final Color? borderColor;

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(24));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final gradientColors = isDark
        ? <Color>[
            Colors.white.withValues(alpha: 0.09),
            Colors.white.withValues(alpha: 0.03),
          ]
        : <Color>[
            Colors.white.withValues(alpha: 0.78),
            Colors.white.withValues(alpha: 0.48),
          ];
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : NovaColors.navy.withValues(alpha: 0.10));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.shadow.withValues(alpha: isDark ? 0.32 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: _radius,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: _radius,
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: gradientColors,
                  ),
                  border: Border.all(color: border),
                ),
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastille de sélection (catégories, filtres, durées…).
///
/// Hauteur tactile d'au moins 48 dp, libellé tronqué proprement si l'écran
/// est étroit, état [selected] annoncé aux lecteurs d'écran. Le libellé est
/// fourni par l'appelant (localisation) : aucun texte codé en dur ici.
class PillChip extends StatelessWidget {
  const PillChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final foreground = selected ? scheme.onPrimary : scheme.onSurface;
    final background = selected
        ? scheme.primary
        : (isDark
            ? Colors.white.withValues(alpha: 0.06)
            : scheme.surfaceContainerLow);
    final border = selected
        ? Colors.transparent
        : scheme.outlineVariant.withValues(alpha: isDark ? 0.9 : 1);

    return Semantics(
      button: onTap != null,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: border),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                // Flexible seulement si la largeur est bornée : dans une
                // rangée défilante (largeur infinie), le libellé garde sa
                // taille naturelle au lieu de provoquer une erreur de layout.
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final text = Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: foreground,
                      ),
                    );
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          Icon(icon, size: 18, color: foreground),
                          const SizedBox(width: 8),
                        ],
                        if (constraints.hasBoundedWidth)
                          Flexible(child: text)
                        else
                          text,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Orbe décoratif en dégradé radial avec halo et reflet, pour les en-têtes
/// et les fonds premium. Purement décoratif : exclu de la sémantique.
class GradientOrb extends StatelessWidget {
  const GradientOrb({super.key, required this.color, this.size = 140});

  final Color color;

  /// Empreinte totale de l'orbe, halo compris (le cœur en occupe ~76 %).
  final double size;

  @override
  Widget build(BuildContext context) {
    final highlight = Color.lerp(color, Colors.white, 0.55) ?? color;
    final shade = Color.lerp(color, NovaColors.deepNavy, 0.28) ?? color;
    final core = size * 0.76;

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              // Halo diffus autour de l'orbe.
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      color.withValues(alpha: 0.38),
                      color.withValues(alpha: 0),
                    ],
                    stops: const <double>[0.35, 1],
                  ),
                ),
              ),
              // Cœur en dégradé, liseré lumineux.
              Container(
                width: core,
                height: core,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.35, -0.4),
                    radius: 1.05,
                    colors: <Color>[highlight, color, shade],
                    stops: const <double>[0, 0.55, 1],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: color.withValues(alpha: 0.40),
                      blurRadius: core * 0.28,
                      offset: Offset(0, core * 0.08),
                    ),
                  ],
                ),
              ),
              // Reflet spéculaire en haut à gauche (physique, décoratif).
              Align(
                alignment: const Alignment(-0.30, -0.38),
                child: Container(
                  width: core * 0.38,
                  height: core * 0.26,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(core),
                    gradient: RadialGradient(
                      colors: <Color>[
                        Colors.white.withValues(alpha: 0.75),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En-tête de section : titre, sous-titre optionnel et action optionnelle
/// alignée en fin de ligne (compatible RTL). Les textes sont fournis par
/// l'appelant (localisation) ; le titre est annoncé comme en-tête.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(title, style: theme.textTheme.titleLarge),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: 12),
          trailing!,
        ],
      ],
    );
  }
}
