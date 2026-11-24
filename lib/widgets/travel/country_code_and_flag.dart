import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/travel/foreign_stock_in.dart';

class CountryCodeAndFlag extends StatelessWidget {
  final ForeignStock stock;
  final bool dense;

  const CountryCodeAndFlag({required this.stock, this.dense = false});

  @override
  Widget build(BuildContext context) {
    // Hidden stocks only keep the API code
    final country = stock.country ?? CountryHelper.fromCode(stock.countryCode);
    final flag = country?.flagAsset;
    if (flag == null) return const SizedBox.shrink();

    return Column(
      children: [
        Text(country!.code, style: TextStyle(fontSize: dense ? 12 : 14)),
        Image.asset(flag, width: dense ? 20 : 30),
      ],
    );
  }
}
