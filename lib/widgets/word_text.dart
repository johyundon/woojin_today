import 'package:flutter/widgets.dart';

final _insideWord = RegExp(r'(?<=[가-힣])(?=[가-힣\d])|(?<=\d)(?=[가-힣])');

/// 한글은 아무 글자 뒤에서나 줄이 바뀌므로, 낱말 안에 줄을 바꾸지 말라는 보이지
/// 않는 글자(U+2060)를 넣어 띄어쓰기에서만 바뀌게 한다. 띄어쓰기가 없으면 그대로 둔다.
String keepWords(String text) =>
    text.trim().contains(' ') ? text.replaceAll(_insideWord, '\u2060') : text;

/// 낱말 중간에서 줄이 바뀌지 않는 글. 화면 읽기에는 원래 글을 넘긴다.
class WordText extends StatelessWidget {
  const WordText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(text: keepWords(text), semanticsLabel: text),
    style: style,
    maxLines: maxLines,
    overflow: overflow,
    textAlign: textAlign,
  );
}

/// 칸의 제목. 띄어쓰기가 없는 한 낱말이면 낱말 중간에서 줄을 바꾸지 않고 줄여서
/// 맞춘다.
class FitTitle extends StatelessWidget {
  const FitTitle(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final child = WordText(text, style: style);
    return text.trim().contains(' ')
        ? child
        : FittedBox(fit: BoxFit.scaleDown, child: child);
  }
}
