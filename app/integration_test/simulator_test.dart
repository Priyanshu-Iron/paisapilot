// Both flows in one launch, for the iPhone simulator. Flutter's tool can miss the start of a second
// launch there and wait forever. Start it from .github/workflows/ios.yml, never on someone's phone.
import 'ask_money_test.dart' as ask_money;
import 'save_test.dart' as save;

void main() {
  ask_money.main();
  save.main();
}
