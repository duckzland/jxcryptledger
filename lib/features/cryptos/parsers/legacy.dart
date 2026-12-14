import 'dart:convert';

List<Map<String, dynamic>> cryptosParsersLegacy(Map args) {
  final String body = args['body'];

  const chineseToPinyin = {
    '币安人生': 'bianrensheng',
    '我踏马来了': 'wotamalaile',
    '黑马': 'heima',
    '赵长娥': 'zhaozhange',
    '分红狗头': 'fenhonggoutou',
    '星星': 'xingxing',
    '恭喜发财': 'gongxifacai',
    '你可以在一天内改变人生': 'nikeyizaiyitianneigaibianrensheng',
  };

  final decoded = jsonDecode(body);
  final List values = decoded["values"];

  final List<Map<String, dynamic>> result = [];

  for (final item in values) {
    try {
      final id = item[0] as int;
      final symbol = item[2] as String;
      final isActive = item[4] as int;
      final status = item[5] as int;

      String name = item[1] as String;

      if (id == 0 || isActive != 1) {
        continue;
      }

      final hasChinese = RegExp(r'[\u4e00-\u9fff]').hasMatch(name);

      if (hasChinese) {
        final slug = (item.length > 3 ? item[3] as String? : null)?.trim() ?? '';
        final cleanSlug = slug.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');

        if (cleanSlug.isNotEmpty) {
          name = cleanSlug.toLowerCase();
        } else {
          final cleanedName = name.trim().replaceAll(RegExp(r'[^a-zA-Z0-9\u4e00-\u9fff]'), "");
          final mapped = chineseToPinyin[cleanedName];
          if (mapped != null) {
            name = mapped.toLowerCase();
          }
        }
      }

      result.add({"id": id, "name": name.trim(), "symbol": symbol.trim().toUpperCase(), "status": status, "active": isActive});
    } catch (_) {
      // skip invalid entry
    }
  }

  return result;
}
