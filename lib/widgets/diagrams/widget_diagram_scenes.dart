part of 'feature_diagrams.dart';

const _mainBars = [
  (Icons.bolt_rounded, "120/150", 0.8, 0xFF4CAF50),
  (Icons.whatshot_rounded, "35/60", 0.58, 0xFFEF5350),
  (Icons.mood_rounded, "4.9K/5K", 0.98, 0xFFFFB300),
  (Icons.favorite_rounded, "2.3K/2.3K", 1.0, 0xFF42A5F5),
];
const _mainCooldowns = [
  (Icons.medication_rounded, "3h 20m"),
  (Icons.medical_services_rounded, "45m"),
  (Icons.local_drink_rounded, "1h"),
];
const _mainStatuses = [
  (Icons.school_rounded, "2d"),
  (Icons.account_balance_rounded, "1d"),
  (Icons.groups_rounded, "6h"),
];

const _listRows = [("4m", true, 0.5), ("12m", true, 0.38), ("1h", false, 0.5), ("3h", false, 0.38)];

// Bonus progress null when ready
const _stockRows = [
  ("FHG", "\$4.1B", 310, 41, (4, 7)),
  ("TCT", "\$1.2B", -48, -6, (2, 5)),
  ("SYM", "\$820M", 95, 12, null),
];

const _restockRows = [
  ("Xanax", "1,240", 0xFF4CAF50, false),
  ("Plushie", "310", 0xFFEF5350, false),
  ("Flower", "Empty", 0xFF42A5F5, true),
  ("Drug pack", "88", 0xFFFFB300, false),
];

// Quantity 0 when not in basket
const _basketRows = [
  ("Xanax", "\$840", 3),
  ("Plushie", "\$610", 0),
  ("Flower", "\$1,900", 2),
  ("Drug pack", "\$720", 0),
];

extension on _FeatureDiagramPainter {
  void _drawWidgetCard(Canvas canvas, Rect rect) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(u * 2.5));
    canvas.drawShadow(Path()..addRRect(shape), Colors.black, u, false);
    canvas.drawRRect(shape, Paint()..color = palette.panel);
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 0.3
        ..color = palette.ink.withValues(alpha: 0.18),
    );
  }

  void _drawHomeScreen(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(u * 3, u * 3, u * 94, u * 56), Radius.circular(u * 2.5)),
      Paint()..color = palette.ink.withValues(alpha: 0.05),
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(u * (32 + i * 12), u * 56),
        u * 1.6,
        Paint()..color = palette.ink.withValues(alpha: 0.12),
      );
    }
  }

  void _drawMeter(Canvas canvas, Rect rect, double fill, Color color) {
    final radius = Radius.circular(rect.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), Paint()..color = palette.ink.withValues(alpha: 0.12));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(rect.left, rect.top, rect.width * fill, rect.height), radius),
      Paint()..color = color,
    );
  }

  void _fade(Canvas canvas, Size size, double alpha, VoidCallback paint) {
    if (alpha <= 0) return;
    canvas.saveLayer(Offset.zero & size, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    paint();
    canvas.restore();
  }

  void _paintWidgetMain(Canvas canvas, double t) {
    _drawHomeScreen(canvas);
    final blue = _FeatureDiagramPainter._blue;
    final Color dim = palette.ink.withValues(alpha: 0.55);
    final bars = Rect.fromLTWH(u * 5, u * 6, u * 44, u * 46);
    final cards = [for (var i = 0; i < 3; i++) Rect.fromLTWH(u * 51, u * (6 + i * 16), u * 44, u * 14)];
    for (final card in [bars, ...cards]) {
      _drawWidgetCard(canvas, card);
    }

    _drawLabel(
      canvas,
      "Traveling",
      Offset(bars.left + u * 4, bars.top + u * 5),
      u * 3,
      blue,
      anchor: Alignment.centerLeft,
    );
    final double fill = _seg(t, 0.05, 0.35);
    for (final (i, (icon, label, level, color)) in _mainBars.indexed) {
      final double top = bars.top + u * (11 + i * 9);
      _drawIcon(canvas, icon, Offset(bars.left + u * 5, top + u * 1.8), u * 3.4, Color(color));
      _drawLabel(
        canvas,
        label,
        Offset(bars.right - u * 3, top + u * 1.8),
        u * 2.6,
        palette.ink.withValues(alpha: 0.8),
        anchor: Alignment.centerRight,
      );
      _drawMeter(
        canvas,
        Rect.fromLTWH(bars.left + u * 3, top + u * 4.4, bars.width - u * 6, u * 1.8),
        level * fill,
        Color(color),
      );
    }

    for (final (i, (icon, time)) in _mainCooldowns.indexed) {
      final double x = cards[0].left + cards[0].width * (i * 2 + 1) / 6;
      _drawIcon(canvas, icon, Offset(x, cards[0].top + u * 5), u * 5, palette.ink.withValues(alpha: 0.8));
      _drawLabel(canvas, time, Offset(x, cards[0].top + u * 10.5), u * 2.4, dim);
    }

    final Rect travel = cards[1];
    final double x0 = travel.left + u * 13;
    canvas.drawCircle(Offset(travel.left + u * 6.5, travel.center.dy), u * 4.2, Paint()..color = Colors.green[600]!);
    _drawIcon(
      canvas,
      Icons.flight_rounded,
      Offset(x0 + u * 1.8, travel.top + u * 3.8),
      u * 3.4,
      palette.ink.withValues(alpha: 0.8),
    );
    _drawLabel(
      canvas,
      "Mexico",
      Offset(x0 + u * 5, travel.top + u * 3.8),
      u * 3.2,
      palette.ink.withValues(alpha: 0.85),
      anchor: Alignment.centerLeft,
    );
    _drawLabel(canvas, "1:05:12", Offset(x0, travel.top + u * 8.2), u * 3.6, blue, anchor: Alignment.centerLeft);
    _drawMeter(canvas, Rect.fromLTWH(x0, travel.top + u * 11, u * 28, u * 1.2), 0.3 + 0.5 * _seg(t, 0.35, 0.95), blue);

    final Rect statuses = cards[2];
    _drawLabel(
      canvas,
      "Statuses",
      Offset(statuses.left + u * 3.5, statuses.top + u * 3),
      u * 2.4,
      dim,
      anchor: Alignment.centerLeft,
    );
    for (final (i, (icon, time)) in _mainStatuses.indexed) {
      final double x = statuses.left + statuses.width * (i * 2 + 1) / 6;
      _drawIcon(canvas, icon, Offset(x, statuses.top + u * 7.4), u * 4.2, palette.ink.withValues(alpha: 0.8));
      _drawLabel(canvas, time, Offset(x, statuses.top + u * 11.8), u * 2.1, dim);
    }
  }

  void _paintWidgetLists(Canvas canvas, Size size, double t) {
    _drawHomeScreen(canvas);
    final green = _FeatureDiagramPainter._link;
    final Color dim = palette.ink.withValues(alpha: 0.55);
    final card = Rect.fromLTWH(u * 14, u * 6, u * 72, u * 46);
    _drawWidgetCard(canvas, card);
    _drawLabel(
      canvas,
      "Events",
      Offset(card.left + u * 4, card.top + u * 5),
      u * 3.2,
      dim,
      anchor: Alignment.centerLeft,
    );
    _drawLabel(canvas, "2", Offset(card.left + u * 18, card.top + u * 5), u * 2.8, green, anchor: Alignment.centerLeft);

    final double tap = _seg(t, 0.4, 0.45);
    final double open = _seg(t, 0.52, 0.68);
    const int hit = 1;
    for (final (i, (age, unread, width)) in _listRows.indexed) {
      final row = Rect.fromLTWH(card.left + u * 3, card.top + u * (10 + i * 8.5), card.width - u * 6, u * 7);
      canvas.drawRRect(
        RRect.fromRectAndRadius(row, Radius.circular(u)),
        Paint()
          ..color = i == hit
              ? Color.lerp(palette.ink.withValues(alpha: 0.08), green.withValues(alpha: 0.45), tap)!
              : palette.ink.withValues(alpha: 0.08),
      );
      _drawLabel(canvas, age, Offset(row.left + u * 2, row.center.dy), u * 2.6, dim, anchor: Alignment.centerLeft);
      if (unread) canvas.drawCircle(Offset(row.left + u * 11.5, row.center.dy), u * 0.9, Paint()..color = green);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(row.left + u * 14, row.center.dy - u, row.width * width, u * 2),
          Radius.circular(u),
        ),
        Paint()..color = palette.ink.withValues(alpha: unread ? 0.4 : 0.22),
      );
    }

    if (open > 0) {
      final Rect app = Rect.lerp(card, Rect.fromLTWH(u * 27, u * 3, u * 46, u * 56), open)!;
      _drawApp(canvas, app, alpha: open, tapped: 1, shadow: true);
    }

    final Offset target = Offset(card.left + card.width * 0.6, card.top + u * (13.5 + hit * 8.5));
    _drawFinger(
      canvas,
      Offset.lerp(Offset(card.right, size.height + u * 4), target, _seg(t, 0.2, 0.4))!,
      alpha: _seg(t, 0.2, 0.26) * (1 - _seg(t, 0.5, 0.58)),
      ring: tap > 0 && tap < 1 ? tap : 0,
    );
  }

  void _paintWidgetStocks(Canvas canvas, Size size, double t) {
    _drawHomeScreen(canvas);
    final card = Rect.fromLTWH(u * 8, u * 10, u * 84, u * 42);
    final double swap = _seg(t, 0.5, 0.6);
    final double mode = _seg(t, 0.34, 0.38);
    final pill = Rect.fromLTWH(card.right - u * 21, card.top + u * 3, u * 17, u * 5);
    final double tap = _seg(t, 0.3, 0.35);

    _fade(canvas, size, 1 - swap, () => _paintStocksCard(canvas, card, pill, mode > 0.5));
    _fade(canvas, size, swap, () => _paintRestocksCard(canvas, card));
    _drawFinger(
      canvas,
      Offset.lerp(Offset(card.right, size.height + u * 4), pill.center, _seg(t, 0.12, 0.3))!,
      alpha: _seg(t, 0.12, 0.18) * (1 - _seg(t, 0.4, 0.48)),
      ring: tap > 0 && tap < 1 ? tap : 0,
    );
  }

  void _paintStocksCard(Canvas canvas, Rect card, Rect pill, bool day) {
    final green = _FeatureDiagramPainter._link;
    final red = Colors.red[400]!;
    final Color ink = palette.ink.withValues(alpha: 0.85);
    final Color dim = palette.ink.withValues(alpha: 0.55);
    const left = Alignment.centerLeft;
    const right = Alignment.centerRight;
    _drawWidgetCard(canvas, card);

    final double lx = card.left + u * 4;
    _drawIcon(canvas, Icons.show_chart_rounded, Offset(lx + u * 2, card.top + u * 5), u * 4, green);
    _drawLabel(canvas, "Stocks", Offset(lx + u * 6, card.top + u * 5), u * 3, dim, anchor: left);
    _drawLabel(canvas, "\$4.1B", Offset(lx, card.top + u * 15), u * 8.5, palette.ink, anchor: left);
    _drawLabel(canvas, "+\$310M  +2.1%", Offset(lx, card.top + u * 22.5), u * 3.2, green, anchor: left);
    _drawLabel(canvas, "24h", Offset(lx, card.top + u * 28), u * 2.6, dim, anchor: left);
    _drawLabel(canvas, "+\$41M", Offset(lx + u * 7, card.top + u * 28), u * 2.6, green, anchor: left);
    _drawIcon(canvas, Icons.verified_rounded, Offset(lx + u * 2, card.top + u * 36), u * 3.2, green);
    _drawLabel(canvas, "1 bonus ready", Offset(lx + u * 5, card.top + u * 36), u * 2.6, ink, anchor: left);

    canvas.drawRRect(
      RRect.fromRectAndRadius(pill, Radius.circular(pill.height / 2)),
      Paint()..color = palette.ink.withValues(alpha: 0.15),
    );
    _drawLabel(canvas, "Total", pill.center.translate(-u * 4.2, 0), u * 2.4, day ? dim : ink);
    _drawLabel(canvas, "/", pill.center, u * 2.4, dim);
    _drawLabel(canvas, "24h", pill.center.translate(u * 4.6, 0), u * 2.4, day ? ink : dim);

    final double rx = card.left + u * 42;
    for (final (i, (acronym, value, total, today, bonus)) in _stockRows.indexed) {
      final double y = card.top + u * (16 + i * 10.5);
      final int profit = day ? today : total;
      final String money = "${profit < 0 ? '-' : '+'}\$${profit.abs()}M";
      _drawLabel(canvas, acronym, Offset(rx, y), u * 3, ink, anchor: left);
      _drawLabel(canvas, value, Offset(rx + u * 17.5, y), u * 2.8, dim, anchor: right);
      _drawLabel(canvas, money, Offset(rx + u * 30.5, y), u * 2.8, profit < 0 ? red : green, anchor: right);
      final Offset slot = Offset(rx + u * 35, y);
      if (bonus == null) {
        _drawIcon(canvas, Icons.verified_rounded, slot, u * 3.4, green);
      } else {
        final (done, every) = bonus;
        _drawLabel(canvas, "$done/$every", slot.translate(0, -u * 1.2), u * 2, dim);
        _drawMeter(
          canvas,
          Rect.fromCenter(center: slot.translate(0, u * 1.4), width: u * 6, height: u * 0.8),
          done / every,
          dim,
        );
      }
    }
  }

  void _paintRestocksCard(Canvas canvas, Rect card) {
    final Color ink = palette.ink.withValues(alpha: 0.85);
    const left = Alignment.centerLeft;
    _drawWidgetCard(canvas, card);
    _drawLabel(
      canvas,
      "Foreign restocks",
      Offset(card.left + u * 4, card.top + u * 5),
      u * 3,
      palette.ink.withValues(alpha: 0.55),
      anchor: left,
    );
    _drawIcon(
      canvas,
      Icons.north_east_rounded,
      Offset(card.right - u * 5, card.top + u * 5),
      u * 3.6,
      palette.ink.withValues(alpha: 0.55),
    );
    for (final (i, (name, quantity, flag, empty)) in _restockRows.indexed) {
      final double y = card.top + u * (13 + i * 7.8);
      canvas.drawCircle(Offset(card.left + u * 6.5, y), u * 1.9, Paint()..color = Color(flag));
      _drawLabel(canvas, name, Offset(card.left + u * 11, y), u * 2.9, ink, anchor: left);
      if (empty) {
        _drawLabel(
          canvas,
          "~14:35",
          Offset(card.right - u * 15, y),
          u * 2.6,
          Colors.orange[700]!,
          anchor: Alignment.centerRight,
        );
      }
      _drawLabel(
        canvas,
        quantity,
        Offset(card.right - u * 4, y),
        u * 2.9,
        empty ? Colors.red[400]! : ink,
        anchor: Alignment.centerRight,
      );
    }
  }

  void _paintForeignBasket(Canvas canvas, Size size, double t) {
    final Rect app = _drawMapApp(canvas);
    final double swap = _seg(t, 0.5, 0.58);
    final picks = [
      for (final (i, row) in _basketRows.indexed)
        if (row.$3 > 0) i,
    ];
    final taps = [(0.15, 0.19), (0.35, 0.39)];
    final selected = [for (final (from, to) in taps) _seg(t, from, to)];
    final int count = selected.where((v) => v > 0.5).length;

    final Offset basket = Offset(app.right - u * 6, app.top - u * 4);
    _drawIcon(canvas, MdiIcons.basketOutline, basket, u * 5, Colors.white);
    if (count > 0) {
      final Offset badge = basket.translate(u * 2.6, -u * 2.4);
      canvas.drawCircle(badge, u * 1.9, Paint()..color = Colors.orange[800]!);
      _drawLabel(canvas, "$count", badge, u * 2.4, Colors.white);
    }

    canvas.save();
    _clipMap(canvas, app);
    _fade(canvas, size, 1 - swap, () {
      for (final (i, (name, price, _)) in _basketRows.indexed) {
        final row = Rect.fromLTWH(app.left + u * 3, app.top + u * (2 + i * 11.3), app.width - u * 6, u * 9.5);
        final double on = picks.contains(i) ? selected[picks.indexOf(i)] : 0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(row, Radius.circular(u)),
          Paint()..color = palette.ink.withValues(alpha: 0.08),
        );
        _drawLabel(
          canvas,
          name,
          Offset(row.left + u * 3, row.top + u * 3.3),
          u * 3,
          palette.ink.withValues(alpha: 0.85),
          anchor: Alignment.centerLeft,
        );
        _drawLabel(
          canvas,
          price,
          Offset(row.left + u * 3, row.top + u * 7),
          u * 2.4,
          palette.ink.withValues(alpha: 0.55),
          anchor: Alignment.centerLeft,
        );
        _drawIcon(
          canvas,
          on > 0.5 ? MdiIcons.basket : MdiIcons.basketPlusOutline,
          Offset(row.right - u * 5, row.center.dy),
          u * 5.2,
          Color.lerp(Colors.grey, Colors.green, on)!,
        );
      }
    });
    _fade(canvas, size, swap, () => _paintBasketShop(canvas, app, _seg(t, 0.62, 0.72), picks));
    canvas.restore();

    final List<Offset> stops = [for (final i in picks) Offset(app.right - u * 8, app.top + u * (2 + i * 11.3 + 4.75))];
    final double ring =
        [for (final (from, to) in taps) _seg(t, from - 0.02, to)].where((v) => v > 0 && v < 1).firstOrNull ?? 0;
    final Offset start = Offset(app.right - u * 4, size.height + u * 4);
    _drawFinger(
      canvas,
      Offset.lerp(Offset.lerp(start, stops[0], _seg(t, 0.04, 0.14)), stops[1], _seg(t, 0.24, 0.34))!,
      alpha: _seg(t, 0.04, 0.09) * (1 - _seg(t, 0.44, 0.5)),
      ring: ring,
    );
  }

  void _paintBasketShop(Canvas canvas, Rect app, double highlight, List<int> picks) {
    final banner = Rect.fromLTWH(app.left + u * 3, app.top + u * 2, app.width - u * 6, u * 6.4);
    canvas.drawRRect(RRect.fromRectAndRadius(banner, Radius.circular(u * 1.2)), Paint()..color = Colors.green[800]!);
    _drawLabel(
      canvas,
      "Basket 0/5",
      Offset(banner.left + u * 3, banner.center.dy),
      u * 3,
      Colors.white,
      anchor: Alignment.centerLeft,
    );

    final order = [
      ...picks,
      for (var i = 0; i < _basketRows.length; i++)
        if (!picks.contains(i)) i,
    ];
    for (final (slot, index) in order.indexed) {
      final (name, price, quantity) = _basketRows[index];
      final row = Rect.fromLTWH(app.left + u * 3, app.top + u * (10.2 + slot * 9.4), app.width - u * 6, u * 8);
      final shape = RRect.fromRectAndRadius(row, Radius.circular(u));
      canvas.drawRRect(shape, Paint()..color = palette.ink.withValues(alpha: 0.08));
      if (quantity > 0) {
        canvas.drawRRect(shape, Paint()..color = Colors.green[600]!.withValues(alpha: 0.18 * highlight));
        canvas.drawRRect(
          shape.deflate(u * 0.3),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = u * 0.6
            ..color = Colors.green[600]!.withValues(alpha: highlight),
        );
        _drawLabel(
          canvas,
          "×$quantity",
          Offset(row.left + u * (5 + name.length * 1.75), row.center.dy),
          u * 3,
          Color.lerp(palette.ink, Colors.green[400], highlight)!,
          anchor: Alignment.centerLeft,
        );
      }
      _drawLabel(
        canvas,
        name,
        Offset(row.left + u * 3, row.center.dy),
        u * 3,
        palette.ink.withValues(alpha: 0.85),
        anchor: Alignment.centerLeft,
      );
      _drawLabel(
        canvas,
        price,
        Offset(row.right - u * 3, row.center.dy),
        u * 2.6,
        palette.ink.withValues(alpha: 0.55),
        anchor: Alignment.centerRight,
      );
    }
  }
}
