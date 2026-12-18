import 'package:flutter/material.dart';
import '../services/afdeling_lock_service.dart';
import 'afdeling_access_card.dart';

class MasterTabGuardWrapper extends StatelessWidget {
  final String tabTitle;
  final AfdelingCode activeAfdeling;
  final bool isUnlocked;
  final int visibleCount;
  final VoidCallback onAccessChanged;
  final Widget child;

  const MasterTabGuardWrapper({
    super.key,
    required this.tabTitle,
    required this.activeAfdeling,
    required this.isUnlocked,
    required this.visibleCount,
    required this.onAccessChanged,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: AfdelingAccessCard(
            afdeling: activeAfdeling,
            isUnlocked: isUnlocked,
            masterCount: visibleCount,
            inputCount: 0,
            onStateChanged: onAccessChanged,
          ),
        ),
        Expanded(
          child: isUnlocked
              ? child
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      '$tabTitle untuk ${activeAfdeling.label} sedang dikunci Host Utama.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
