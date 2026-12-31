import 'package:daejin_app/widgets/word_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('띄어쓰기가 있는 글만 낱말 안의 한글을 묶는다', () {
    expect(keepWords('성적 이의신청'), '성\u2060적 이\u2060의\u2060신\u2060청');
    expect(keepWords('자료구조'), '자료구조');
  });

  testWidgets('칸이 좁으면 낱말째 다음 줄로 넘긴다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 65,
            child: WordText('성적 이의신청', style: TextStyle(fontSize: 10)),
          ),
        ),
      ),
    );
    // 시험용 글꼴은 한 글자가 10이라, 묶지 않으면 "성적 이의신"에서 줄이 바뀐다.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.byType(RichText),
    );
    final text = keepWords('성적 이의신청');
    double top(int offset) =>
        paragraph.getOffsetForCaret(TextPosition(offset: offset), Rect.zero).dy;
    expect(top(text.indexOf('이') + 1), top(text.indexOf('청')));
    expect(top(0), lessThan(top(text.indexOf('청'))));
  });
}
