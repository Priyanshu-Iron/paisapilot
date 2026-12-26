import 'package:material_ui/material_ui.dart';

import '../ui/brand.dart';
import '../ui/strings.dart';
import '../ui/widgets.dart';
import 'pretend_phone.dart';
import 'pretending.dart';
import 'words.dart';

/// Where Android's notification access page would open. It changes only [phone].
class PretendAccessPage extends StatelessWidget {
  const PretendAccessPage({required this.phone, required this.strings, super.key});
  final PretendPhone phone;
  final Strings strings;

  Future<void> _change(BuildContext context, bool on) async {
    final words = DemoWords.of(strings);
    if (on) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => Speech(
          strings,
          child: AlertDialog(
            scrollable: true,
            title: Text(words.allowTitle),
            content: Text(words.allowDetail),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(words.deny),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(words.allow),
              ),
            ],
          ),
        ),
      );
      if (sure != true) return;
    }
    await phone.setAccess(on);
  }

  @override
  Widget build(BuildContext context) {
    final words = DemoWords.of(strings);
    return Speech(
      strings,
      child: Scaffold(
        appBar: AppBar(title: Text(words.accessTitle)),
        body: ListenableBuilder(
          listenable: phone,
          builder: (context, _) => ActionPage(
            action: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(words.backToApp),
              ),
            ],
            children: [
              DemoNote(strings, (w) => w.accessPretend),
              Panel(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const BrandMark(size: 36),
                  title: const Text('PaisaPilot'),
                  subtitle: Text(words.accessSwitch),
                  value: phone.access,
                  onChanged: (on) => _change(context, on),
                ),
              ),
              Text(words.allowDetail),
            ],
          ),
        ),
      ),
    );
  }
}
