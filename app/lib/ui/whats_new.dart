import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'strings.dart';
import 'widgets.dart';

/// The version in pubspec.yaml. A test keeps them the same, so that a new version can't come out
/// without somebody looking at what [WhatsNewScreen] says about it.
const currentVersion = '0.6.0';
const currentBuild = 17;

/// What changed since the version somebody last read about. It takes the place of the first screen after an update, until
/// [onDone]. Nothing here is fetched.
class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({
    required this.strings,
    required this.alerts,
    required this.since,
    required this.onDone,
    super.key,
  });
  final Strings strings;

  /// Whether this phone can read payment alerts.
  final bool alerts;

  /// The build whose news was read last, 0 for none.
  final int since;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Speech(
      s,
      child: Scaffold(
        body: SafeArea(
          child: ActionPage(
            action: [FilledButton(onPressed: onDone, child: Text(s.gotIt))],
            children: [
              const Align(alignment: Alignment.centerLeft, child: BrandMark(size: 40)),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: Text(
                  s.newIn(currentVersion),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
              for (final (icon, text) in [
                (Icons.store_outlined, s.newShops),
                (Icons.replay_outlined, s.newRefunds),
                (Icons.manage_search_outlined, s.newMissing),
                // From earlier versions, for those who went past them.
                if (since < 16) ...[
                  (Icons.storefront_outlined, s.newPlace),
                  (Icons.restaurant_outlined, s.newFood),
                ],
                if (since < 15) (Icons.privacy_tip_outlined, s.newPrivacy),
                if (since < 14) (Icons.explore_outlined, s.newOpening),
                if (alerts && since < 13) ...[
                  (Icons.campaign_outlined, s.newAdverts),
                  (Icons.playlist_remove, s.newDiscard),
                ],
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconTile(icon),
                      const SizedBox(width: 14),
                      Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
