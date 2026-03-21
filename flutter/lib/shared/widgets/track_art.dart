import 'package:flutter/material.dart';

/// Loads album art from [artUrl]. Falls back to a deterministic colored tile
/// with the first letter of [title] — no broken-image icons anywhere in the app.
class TrackArt extends StatelessWidget {
  final String artUrl;
  final String trackId;
  final String title;
  final double size;
  final double borderRadius;

  const TrackArt({
    super.key,
    required this.artUrl,
    required this.trackId,
    required this.title,
    this.size = 48,
    this.borderRadius = 6,
  });

  Color get _placeholderColor {
    // Deterministic, visually distinct color from the track ID
    final hue = (trackId.hashCode.abs() % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.45, 0.28).toColor();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.network(
        artUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _Placeholder(
          size: size,
          color: _placeholderColor,
          letter: title.isNotEmpty ? title[0].toUpperCase() : '?',
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final double size;
  final Color color;
  final String letter;

  const _Placeholder({
    required this.size,
    required this.color,
    required this.letter,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: color,
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            color: Colors.white.withAlpha(220),
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
