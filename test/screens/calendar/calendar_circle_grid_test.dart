// 월간 달력의 표시: 하루짜리는 점, 이어지는 일정은 막대이고, 겹치면 다음 줄에
// 놓이며, 방학처럼 긴 일정은 첫날과 끝날에만 나온다.

import 'package:daejin_app/screens/calendar/models/calendar_event.dart';
import 'package:daejin_app/screens/calendar/widgets/calendar_circle_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CalendarEvent event(DateTime from, DateTime to, Color color) => CalendarEvent(
    id: '$from$to',
    startDate: from,
    endDate: to,
    label: '',
    title: '일정',
    color: color,
  );

  const blue = Color(0xFF1463FF);
  const red = Color(0xFFD91E4A);

  Future<List<RenderCustomPaint>> lanes(
    WidgetTester tester,
    List<CalendarEvent> events,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarCircleGrid(
            focusedMonth: DateTime(2026, 12),
            events: events,
            selectedDay: null,
            today: DateTime(2026, 12, 30),
            onDaySelected: (_) {},
          ),
        ),
      ),
    );
    return tester
        .renderObjectList<RenderCustomPaint>(
          find.descendant(
            of: find.byType(CalendarCircleGrid),
            matching: find.byType(CustomPaint),
          ),
        )
        .toList();
  }

  testWidgets('이어지는 일정은 주마다 막대 하나, 겹친 일정은 아랫줄에 그린다', (tester) async {
    // 12월 11~17일(금~목)과 16일(수).
    final marks = await lanes(tester, [
      event(DateTime(2026, 12, 11), DateTime(2026, 12, 17), blue),
      event(DateTime(2026, 12, 16), DateTime(2026, 12, 16), red),
    ]);
    // 다섯 주에 두 줄씩.
    expect(marks, hasLength(10));
    expect(marks[2], paints..rrect(color: blue));
    expect(marks[4], paintsExactlyCountTimes(#drawRRect, 1));
    expect(marks[5], paints..rrect(color: red));
    expect(marks[6], paintsNothing);
  });

  testWidgets('방학처럼 긴 일정은 첫날에만 점을 찍는다', (tester) async {
    final marks = await lanes(tester, [
      event(DateTime(2026, 12, 21), DateTime(2027, 2, 28), blue),
    ]);
    // 21일이 있는 넷째 주 윗줄에만 있다.
    expect(marks[6], paints..rrect(color: blue));
    for (final i in [0, 1, 2, 3, 4, 5, 7, 8, 9]) {
      expect(marks[i], paintsNothing);
    }
  });
}
