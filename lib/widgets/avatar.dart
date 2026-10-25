import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Profile photo, falling back to the first letter of the name.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.url, required this.name, this.radius = 24});

  final String? url;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: radius * 0.9),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor: c.brand,
      foregroundImage: url == null || url!.isEmpty ? null : NetworkImage(url!),
      onForegroundImageError: url == null || url!.isEmpty ? null : (_, _) {},
      child: initial,
    );
  }
}
