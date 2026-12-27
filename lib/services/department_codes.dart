/// 학과 이름 → 학교 시스템 학과 코드.
///
/// 출처: Notion "Flutter 기록" 페이지의 학과코드 목록(50개). 강의계획서/개설과목
/// 조회의 `ic_kwa_1`에 쓴다. 이름은 내 시간표 응답의 "개설학과" 칸과 글자가
/// 같아야 맞춰진다.
const Map<String, String> kDepartmentCodes = {
  '대순종학과': 'AA0002',
  '사학과': 'AA0035',
  '전기공학과': 'AA0049',
  'IT기계공학과': 'AA0055',
  '화학공학과': 'AA0058',
  '데이터경영산업공학과': 'AA0059',
  '토목공학전공': 'AA0060',
  '건축공학과': 'AA0071',
  '건축공학전공': 'AA0072',
  '영어영문학과': 'AA0101',
  '신소재공학과': 'AA0116',
  '한국어문학과': 'AA0131',
  '컴퓨터공학전공': 'AA0194',
  '환경에너지공학전공': 'AA0196',
  '문헌정보학과': 'AA0234',
  '아동학과': 'AA0235',
  '공공인재법학과': 'AA0239',
  '행정정보학과': 'AA0240',
  '글로벌경제학과': 'AA0241',
  '경영학과': 'AA0242',
  '국제통상학과': 'AA0243',
  '사회복지학과': 'AA0244',
  '미디어커뮤니케이션학과': 'AA0245',
  '시각디자인학과': 'AA0293',
  '산업디자인학과': 'AA0294',
  '식품영양학과': 'AA0315',
  '영화영상학과': 'AA0317',
  '연기예술학과': 'AA0318',
  '문예콘텐츠창작학과': 'AA0326',
  '스포츠건강과학과': 'AA0364',
  '간호학과': 'AA0469',
  '미국학전공': 'AA0479',
  '국제지역학전공': 'AA0480',
  '중국학전공': 'AA0481',
  '의생명과학과': 'AA0488',
  '에코응용화학전공': 'AA0489',
  '휴먼케어평생교육학과(야)': 'AA0514',
  '역사,문화콘텐츠학과': 'AA0723',
  '전자공학과': 'AA0726',
  '현대미술전공': 'AA0769',
  '만화게임그래픽전공': 'AA0770',
  '스마트모빌리티전공': 'AA0773',
  '실용음악학과': 'AA0813',
  'AI빅데이터전공': 'AA0816',
  '스마트시티전공': 'AA0819',
  '사회복지상담학과(야)': 'AA0827',
  '보건경영학과': 'AA0828',
  '스마트융합보안학과': 'AA0829',
  '한국학과': 'CC0871',
  '국제경영학과': 'CC0872',
};

/// 예전에 "휴면케어"로 잘못 적어 두었던 이름을 바로잡는다. 학교 응답이나 저장된
/// 시간표에 옛 표기가 있어도 학과코드를 찾을 수 있게 한다.
String fixDepartmentName(String name) => name.replaceAll('휴면케어', '휴먼케어');

/// 학생 정보의 학과 이름을 [kDepartmentCodes]의 이름으로 맞춘다. 못 맞추면 null.
///
/// 글자가 똑같으면 그대로 쓰고, 아니면 끝의 "학과/과/전공/학부"를 뗀 이름끼리
/// 비교한다(예: "컴퓨터공학과" → "컴퓨터공학전공"). 맞는 학과가 둘 이상이면
/// (예: "건축공학" → 건축공학과/건축공학전공) 어느 쪽인지 몰라 null.
String? matchDepartmentName(String? name) {
  final trimmed = fixDepartmentName(name?.replaceAll(' ', '') ?? '');
  if (trimmed.isEmpty) return null;
  if (kDepartmentCodes.containsKey(trimmed)) return trimmed;
  final bases = _departmentBases(trimmed);
  final matches = kDepartmentCodes.keys
      .where((k) => _departmentBases(k).any(bases.contains))
      .toList();
  return matches.length == 1 ? matches.single : null;
}

/// 이름 자체와, 끝말을 하나 뗀 이름들.
Set<String> _departmentBases(String name) => {
  name,
  for (final suffix in const ['학과', '과', '전공', '학부'])
    if (name.endsWith(suffix) && name.length > suffix.length)
      name.substring(0, name.length - suffix.length),
};
