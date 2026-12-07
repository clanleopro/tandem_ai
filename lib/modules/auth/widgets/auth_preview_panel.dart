import 'package:flutter/material.dart';

import '../../../core/widgets/tandem_logo.dart';

class AuthPreviewPanel extends StatelessWidget {
  final VoidCallback onLogoTap;
  final String? imagePath;

  const AuthPreviewPanel({super.key, required this.onLogoTap, this.imagePath});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color.fromARGB(255, 235, 234, 234),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(48, 32, 36, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TandemLogo(isDarkBadge: false, onTap: onLogoTap),
                SizedBox(height: constraints.maxHeight * 0.12),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: AspectRatio(
                      aspectRatio: 1.48,
                      child: (imagePath != null && imagePath!.isNotEmpty)
                          ? Image.asset(
                              imagePath!,
                              errorBuilder: (context, error, stackTrace) =>
                                  const SizedBox.shrink(),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
