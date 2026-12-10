import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:torn_pda/models/items/museum_sets.dart';
import 'package:torn_pda/models/travel/stock_sources.dart';
import 'package:torn_pda/models/travel/travel_window.dart';
import 'package:torn_pda/providers/travel_clocks_controller.dart';
import 'package:torn_pda/utils/travel/travel_times.dart';
import 'package:torn_pda/widgets/travel/leave_before_line.dart';

class StockWindowHeader extends StatelessWidget {
  final String countries;
  final String types;
  final ({String name, MuseumSetCount count})? museumSets;
  final VoidCallback? onShowAllTypes;
  final TravelLimit? limit;
  final String? limitTime;
  final TravelClocksController? leaveBefore;
  final int hiddenStocks;
  final int blacklistedItems;
  final TravelTicket? flightTicket;
  final ValueChanged<bool> onFlightTicketAnswer;
  final StockSource? source;
  final String lastUpdate;

  const StockWindowHeader({
    required this.countries,
    required this.types,
    required this.museumSets,
    required this.onShowAllTypes,
    required this.limit,
    required this.limitTime,
    required this.leaveBefore,
    required this.hiddenStocks,
    required this.blacklistedItems,
    required this.flightTicket,
    required this.onFlightTicketAnswer,
    required this.source,
    required this.lastUpdate,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 11);
    final sets = museumSets;
    final hidden = [
      if (hiddenStocks > 0) '$hiddenStocks hidden stock${hiddenStocks == 1 ? "" : "s"}',
      if (blacklistedItems > 0) '$blacklistedItems blacklisted item${blacklistedItems == 1 ? "" : "s"}',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 15, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(countries, style: small),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        ['Items: $types', if (sets != null) museumSetsText(sets.count)].join(' - '),
                        style: small,
                      ),
                    ),
                    if (onShowAllTypes != null)
                      GestureDetector(
                        onTap: onShowAllTypes,
                        child: Container(
                          margin: const EdgeInsets.only(left: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.orange[800]!),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'SHOW ALL',
                            style: TextStyle(fontSize: 10, color: Colors.orange[800], fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
                if (limit case final limit?)
                  Text('Trips: back by $limitTime - ${travelClockNames[limit.reason]}', style: small),
                if (leaveBefore case final clocks?) LeaveBeforeLine(clocks: clocks),
                if (hidden.isNotEmpty)
                  Text(hidden.join(', '), style: TextStyle(fontSize: 11, color: Colors.orange[800])),
                if (flightTicket case final flight?)
                  FlightTicketQuestion(flight: flight, onAnswer: onFlightTicketAnswer),
              ],
            ),
          ),
          Column(
            spacing: 2,
            children: [
              if (source != null) _providerLogo(source!),
              Text(lastUpdate, style: const TextStyle(fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _providerLogo(StockSource source) {
    return GestureDetector(
      onTap: () {
        BotToast.showText(
          text: "Data provided by ${source.label}",
          textStyle: const TextStyle(fontSize: 13, color: Colors.white),
          contentColor: Colors.blue,
          clickClose: true,
          duration: const Duration(seconds: 4),
          contentPadding: const EdgeInsets.all(10),
        );
      },
      child: Column(
        children: [
          const Text("PROVIDER", style: TextStyle(fontSize: 10)),
          const SizedBox(height: 4),
          if (source == StockSource.yata)
            Image.asset('images/icons/yata_logo.png', height: 36)
          else if (source == StockSource.tornPda)
            Image.asset('images/icons/torn_pda.png', height: 36)
          else
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[800]!, width: 2),
                shape: BoxShape.circle,
                image: const DecorationImage(fit: BoxFit.fill, image: AssetImage('images/icons/prometheus_logo.png')),
              ),
            ),
        ],
      ),
    );
  }
}

class FlightTicketQuestion extends StatelessWidget {
  final TravelTicket flight;
  final ValueChanged<bool> onAnswer;

  const FlightTicketQuestion({required this.flight, required this.onAnswer, super.key});

  @override
  Widget build(BuildContext context) {
    final color = Colors.orange[800]!;
    Widget answer(String text, bool keep) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => onAnswer(keep),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text, style: TextStyle(fontSize: 11, color: color)),
      ),
    );

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Flying ${travelTicketNames[flight]} - use as ticket?', style: TextStyle(fontSize: 11, color: color)),
        answer('Yes', true),
        answer('No', false),
      ],
    );
  }
}
