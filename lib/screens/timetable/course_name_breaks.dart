/// 과목 이름에 자주 나오는 낱말. 붙여 쓴 이름("객체지향자바")을 좁은 칸에서
/// 뜻이 통하는 자리("객체지향 / 자바")에서 줄바꿈하는 데 쓴다.
const _nameWords = {
  '객체지향', '자바', '파이썬', '프로그래밍', '프로그램', '프로젝트', '마이크로', '임베디드', //
  '프로세서', '컴퓨터', '네트워크', '데이터', '베이스', '데이터베이스', '보안', '정보', '시스템', //
  '소프트웨어', '하드웨어', '공학', '과학', '사회', '인문', '캡스톤', '디자인', '설계', '실습', //
  '실험', '실기', '개론', '원론', '입문', '기초', '심화', '고급', '응용', '이론', '분석', '통계', //
  '확률', '알고리즘', '자료구조', '운영체제', '인공지능', '머신러닝', '딥러닝', '빅데이터', //
  '클라우드', '모바일', '웹', '멀티미디어', '콘텐츠', '게임', '그래픽', '영상', '처리', '디지털', //
  '아날로그', '논리', '회로', '전자', '전기', '기계', '재료', '화학', '물리', '물리학', '생물', //
  '생명', '환경', '건축', '토목', '교통', '경영', '경영학', '경제', '경제학', '회계', '재무', //
  '마케팅', '무역', '국제', '행정', '행정학', '법학', '정책', '정치', '심리', '심리학', '상담', //
  '복지', '사회복지', '아동', '교육', '교육학', '교육과정', '평가', '지도', '방법', '방법론', //
  '교재', '연구', '간호', '간호학', '건강', '스포츠', '체육', '영어', '중국어', '일본어', '한국어', //
  '영문학', '문학', '문화', '역사', '철학', '윤리', '글쓰기', '토론', '사고', '창의', '창의적', //
  '융합', '창업', '취업', '진로', '대학', '대학생활', '생활', '현장', '실무', '세미나', '커뮤니케이션', //
  '비즈니스', '글로벌', '리더십', '산업', '산업혁명', '기술', '관리', '계획', '제어', '신호', '통신', //
  '반도체', '센서', '로봇', '선형대수', '미적분', '미적분학', '수학', '이산수학', '언어', '구조', //
  '구조론', '이해', '활용', '제작', '기획', '연출', '연기', '음악', '미술', '사진',
};
final _longestWord = _nameWords.fold(0, (n, w) => w.length > n ? w.length : n);

/// [name]을 줄을 바꿔도 되는 조각으로 나눈다. 앞에 빈칸이 있던 조각은
/// `space`가 true. 모르는 낱말은 나누지 않고 한 조각으로 둔다.
List<({String text, bool space})> courseNamePieces(String name) {
  final pieces = <({String text, bool space})>[];
  for (final word in name.trim().split(RegExp(r'\s+'))) {
    final parts = <String>[];
    var rest = '';
    // 한 글자("및", "론")만 남으면 옆 조각에 붙인다.
    var i = 0;
    while (i < word.length) {
      String? hit;
      for (var n = _longestWord; n >= 1 && hit == null; n--) {
        if (i + n > word.length) continue;
        final candidate = word.substring(i, i + n);
        if (_nameWords.contains(candidate)) hit = candidate;
      }
      if (hit == null) {
        rest += word[i++];
        continue;
      }
      final joinsNext = rest.isEmpty || rest == '(' || rest == '및';
      if (joinsNext) {
        parts.add('$rest$hit');
      } else if (rest.endsWith('(') || rest.endsWith('및')) {
        final head = rest.substring(0, rest.length - 1);
        if (head.length == 1 && parts.isNotEmpty) {
          parts.last += head;
        } else {
          parts.add(head);
        }
        parts.add('${rest[rest.length - 1]}$hit');
      } else if (rest.length == 1 && parts.isEmpty) {
        parts.add('$rest$hit');
      } else if (rest.length == 1) {
        parts.last += rest;
        parts.add(hit);
      } else {
        parts
          ..add(rest)
          ..add(hit);
      }
      rest = '';
      i += hit.length;
    }
    if (rest.isNotEmpty) {
      if (parts.isNotEmpty && rest.length == 1) {
        parts.last += rest;
      } else {
        parts.add(rest);
      }
    }
    for (final (n, part) in parts.indexed) {
      pieces.add((text: part, space: n == 0 && pieces.isNotEmpty));
    }
  }
  return pieces;
}

/// [name]을 [width] 폭의 줄들로 나눈다. 한 조각이 줄보다 길면 [splitLong]일
/// 때만 길이가 비슷하게 잘라 넣고, 아니면 null.
List<String>? wrapCourseName(
  String name,
  double width,
  double Function(String) measure, {
  bool splitLong = false,
}) {
  final lines = <String>[];
  for (final (:text, :space) in courseNamePieces(name)) {
    if (lines.isNotEmpty) {
      final joined = '${lines.last}${space ? ' ' : ''}$text';
      if (measure(joined) <= width) {
        lines.last = joined;
        continue;
      }
    }
    if (measure(text) <= width) {
      lines.add(text);
      continue;
    }
    if (!splitLong || width <= 0) return null;
    // "객체지향자 / 바"처럼 한 글자만 남지 않게 고르게 나눈다.
    var count = (measure(text) / width).ceil();
    List<String> cut() {
      final size = (text.length / count).ceil();
      return [
        for (var i = 0; i < text.length; i += size)
          text.substring(i, i + size > text.length ? text.length : i + size),
      ];
    }

    var parts = cut();
    while (count < text.length && parts.any((p) => measure(p) > width)) {
      count++;
      parts = cut();
    }
    lines.addAll(parts);
  }
  return lines.isEmpty ? null : lines;
}
