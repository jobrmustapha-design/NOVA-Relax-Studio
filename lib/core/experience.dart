import 'package:flutter/material.dart';

/// The twelve NOVA Relax Studio experiences (V3 Pro).
enum ExperienceId {
  liquidFlow,
  zenGarden,
  softBubbles,
  lightCanvas,
  orbit,
  pebbleStack,
  breathingGlow,
  starDrift,
  rippleTouch,
  colorMatch,
  slowSpin,
  quietPatterns,
}

class ExperienceInfo {
  const ExperienceInfo({
    required this.id,
    required this.icon,
    required this.color,
    required this.category,
  });

  final ExperienceId id;
  final IconData icon;
  final Color color;

  /// One of: flow, create, play, breathe.
  final String category;
}

const List<ExperienceInfo> kExperiences = <ExperienceInfo>[
  ExperienceInfo(
    id: ExperienceId.liquidFlow,
    icon: Icons.water_drop_rounded,
    color: Color(0xFF69DCE4),
    category: 'flow',
  ),
  ExperienceInfo(
    id: ExperienceId.zenGarden,
    icon: Icons.spa_rounded,
    color: Color(0xFF9DCEA4),
    category: 'create',
  ),
  ExperienceInfo(
    id: ExperienceId.softBubbles,
    icon: Icons.bubble_chart_rounded,
    color: Color(0xFF9DAEF5),
    category: 'play',
  ),
  ExperienceInfo(
    id: ExperienceId.lightCanvas,
    icon: Icons.gesture_rounded,
    color: Color(0xFFE6B5D7),
    category: 'create',
  ),
  ExperienceInfo(
    id: ExperienceId.orbit,
    icon: Icons.public_rounded,
    color: Color(0xFF8FC8F0),
    category: 'flow',
  ),
  ExperienceInfo(
    id: ExperienceId.pebbleStack,
    icon: Icons.layers_rounded,
    color: Color(0xFFE2BE91),
    category: 'play',
  ),
  ExperienceInfo(
    id: ExperienceId.breathingGlow,
    icon: Icons.air_rounded,
    color: Color(0xFF77D8C2),
    category: 'breathe',
  ),
  ExperienceInfo(
    id: ExperienceId.starDrift,
    icon: Icons.auto_awesome_rounded,
    color: Color(0xFFD4B9F5),
    category: 'flow',
  ),
  ExperienceInfo(
    id: ExperienceId.rippleTouch,
    icon: Icons.waves_rounded,
    color: Color(0xFF76BDEB),
    category: 'flow',
  ),
  ExperienceInfo(
    id: ExperienceId.colorMatch,
    icon: Icons.palette_rounded,
    color: Color(0xFFE8A9A1),
    category: 'play',
  ),
  ExperienceInfo(
    id: ExperienceId.slowSpin,
    icon: Icons.toys_rounded,
    color: Color(0xFFEBCB83),
    category: 'flow',
  ),
  ExperienceInfo(
    id: ExperienceId.quietPatterns,
    icon: Icons.grid_4x4_rounded,
    color: Color(0xFFB4C4D8),
    category: 'play',
  ),
];

ExperienceInfo experienceById(ExperienceId id) =>
    kExperiences.firstWhere((e) => e.id == id);
