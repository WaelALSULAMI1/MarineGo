import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/screens/home_screen.dart';
import 'package:marinego/widgets/booking_panel.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/marina_location_card.dart';
import 'package:marinego/widgets/trip_card.dart';
import 'package:marinego/widgets/trip_image.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Set<double> cardRowPositions(WidgetTester tester) {
  final cards = find.byType(TripCard);
  return {
    for (var index = 0; index < cards.evaluate().length; index++)
      tester.getTopLeft(cards.at(index)).dy,
  };
}

void main() {
  test('grid columns follow the breakpoints', () {
    expect(TripGrid.columnsFor(360), 1);
    expect(TripGrid.columnsFor(700), 2);
    expect(TripGrid.columnsFor(1200), 3);
  });

  for (final language in ['ar', 'en']) {
    testWidgets('phone width shows one trip per row without overflow ($language)', (tester) async {
      await pumpApp(tester, size: const Size(360, 3000));
      if (language == 'en') {
        await tester.tap(find.byType(LanguageButton));
        await tester.pumpAndSettle();
      }

      expect(cardRowPositions(tester), hasLength(sampleTrips.length));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('desktop width shows three trips per row', (tester) async {
    await pumpApp(tester, size: const Size(1280, 1400));

    expect(cardRowPositions(tester), hasLength(1));
    expect(tester.getSize(find.byType(TripCard).first).width, lessThan(400));
    expect(tester.takeException(), isNull);
  });

  for (final language in ['ar', 'en']) {
    testWidgets('trip details use two columns on desktop ($language)', (tester) async {
      await pumpApp(tester, size: const Size(1280, 1600));
      if (language == 'en') {
        await tester.tap(find.byType(LanguageButton));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(TripCard).first);
      await tester.pumpAndSettle();

      // The booking panel heads the side column, beside the photo.
      final image = tester.getRect(find.byType(TripImage));
      final booking = tester.getRect(find.byType(BookingPanel));
      expect(booking.top, lessThan(image.bottom));
      if (language == 'ar') {
        expect(booking.right, lessThan(image.left));
      } else {
        expect(booking.left, greaterThan(image.right));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('trip details stack vertically on phones', (tester) async {
    await pumpApp(tester, size: const Size(360, 3200));
    await tester.tap(find.byType(TripCard).first);
    await tester.pumpAndSettle();

    final image = tester.getRect(find.byType(TripImage));
    final location = tester.getRect(find.byType(MarinaLocationCard));
    expect(location.top, greaterThan(image.bottom));
    expect(tester.takeException(), isNull);
  });
}
