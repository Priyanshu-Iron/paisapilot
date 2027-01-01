import 'entry.dart';

/// Strong business wording in the extracted payee only. A word that suggests
/// a category (e.g. "petrol" or "tea") need not identify a merchant.
final _places = <Category, RegExp>{
  Category.travel: _suffix(
    r'garage|(?:bike|car|auto|motor|vehicle|scooter|two wheeler) (?:repair|service)s?(?: cent(?:re|er)| workshop)?|'
    r'fuels|(?:petrol|fuel|diesel) (?:pump|bunk|station)|'
    r'petroleums?(?: (?:products|corporation|company|dealers|agency|agencies))?',
  ),
  Category.groceries: _suffix(
    r'kirana|grocer(?:s|ies)|supermarket|(?:grocery|kirana|provision|vegetable|dairy) (?:mart|market|stores?|shop)|'
    r'bigbasket|blinkit|instamart|zepto',
  ),
  Category.utilities: _suffix(
    r'(?:electricity|water|power|gas) (?:board|supply|company|distribution|bill)|'
    r'(?:mobile|dth|prepaid|broadband) recharge|(?:internet|broadband|telecom) services',
  ),
  Category.shopping: _suffix(
    r'garments|electronics|footwear|fashion mall|department(?:al)? stores?|flipkart|myntra',
  ),
  Category.health: _suffix(
    r'pharmacy|chemist|medicals|hospital|clinic|diagnostics|(?:dental|medical|diagnostic) (?:stores?|lab|cent(?:re|er))',
  ),
  Category.education: _suffix(
    r'school|college|university|bookstore|book shop|(?:coaching|tuition) (?:classes|institute|cent(?:re|er))',
  ),
  Category.entertainment: _suffix(r'cinemas?|multiplex|theat(?:re|er)|netflix|gaming zone'),
  Category.food: _suffix(
    r'café|cafe|restaurant|canteen|bakery|sweets|bakers|'
    r'(?:juice|tea|chai|coffee|snacks?|food) (?:corner|point|centre|center|house|bar|junction)',
  ),
};

RegExp _suffix(String words) => RegExp('\\b(?:$words)\$', caseSensitive: false);

final _company = RegExp(r' (?:pvt |private )?(?:limited|ltd)$', caseSensitive: false);

Category? merchantCategory(String payee) {
  final name = payee.trim().replaceFirst(_company, '');
  for (final place in _places.entries) {
    if (place.value.hasMatch(name)) return place.key;
  }
  return null;
}
