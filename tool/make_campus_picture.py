"""assets/campus/campus_paths.geojson으로 오늘 화면의 캠퍼스 그림 자료를 만든다.

    python3 tool/make_campus_picture.py

길과 건물을 그림 좌표(1m = 1.5)로 옮기고, 길과 건물을 피해 나무를 심는다.
좌표 식은 lib/screens/home/widgets/campus_picture.dart의 _project와 같아야 한다.
"""
import json
import math
import random
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCALE = 1.5
LAT_TOP, LNG_LEFT = 37.8773, 127.1536
METERS_PER_LNG = math.cos(math.radians(37.87)) * 111320
METERS_PER_LAT = 110990

# 건물 외곽선이 자료에 없으면 네모로 그린다.
NAMES = [
    '인문학관', '사회과학관', '학생회관', '중앙도서관', '공대 가동', '공대 나동',
    '공대 다동', '본관', '예술관', '대진교육관', '남자기숙사', '여자기숙사',
    '체육관', '미술학관', '음악학관', '생활과학관', '대학원', '산학협동실습관',
    '정보전산원', '국제학관',
]
# 한 외곽선 안에 여러 이름이 들어 있을 때 쓸 이름.
PREFERRED = ['학생회관', '국제학관']


def project(lng, lat):
    return (
        (lng - LNG_LEFT) * METERS_PER_LNG * SCALE + 40,
        (LAT_TOP - lat) * METERS_PER_LAT * SCALE + 90,
    )


def inside(point, polygon):
    x, y = point
    hit = False
    for (x1, y1), (x2, y2) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            hit = not hit
    return hit


def distance(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = dx * dx + dy * dy
    t = 0 if length == 0 else ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / length
    t = max(0, min(1, t))
    return math.dist(p, (a[0] + t * dx, a[1] + t * dy))


def edges(polygon):
    return list(zip(polygon, polygon[1:] + polygon[:1]))


def main():
    geo = json.loads((ROOT / 'assets/campus/campus_paths.geojson').read_text())
    places = {}
    for file in (ROOT / 'lib/screens/campus_map/models').glob('*.dart'):
        for name, lat, lng in re.findall(
            r"CampusBuilding\(name: '([^']+)', lat: ([\d.]+), lng: ([\d.]+)",
            file.read_text(),
        ):
            places[name] = project(float(lng), float(lat))

    buildings, paths = [], []
    for feature in geo['features']:
        shape = feature['geometry']
        if shape['type'] == 'LineString':
            paths.append([project(*p) for p in shape['coordinates']])
        elif shape['type'] == 'Polygon' and 'building' in feature['properties']:
            outline = [project(*p) for p in shape['coordinates'][0][:-1]]
            found = [n for n in NAMES if n in places and inside(places[n], outline)]
            name = next((n for n in PREFERRED if n in found), None)
            name = name or (found[0] if found else None)
            buildings.append((name, outline))

    # 예술관은 위치가 외곽선 바로 밖에 있어 가장 가까운 것으로 정한다.
    x, y = places['예술관']
    index = min(
        (i for i, (name, _) in enumerate(buildings) if name is None),
        key=lambda i: min(math.dist((x, y), p) for p in buildings[i][1]),
    )
    buildings[index] = ('예술관', buildings[index][1])

    named = {name for name, _ in buildings}
    for name in NAMES:
        if name not in named and name in places:
            x, y = places[name]
            buildings.append((name, [
                (x - 44, y - 26), (x + 44, y - 26), (x + 44, y + 22), (x - 44, y + 22),
            ]))
    # 아래쪽 건물이 위쪽 건물을 덮게 위에서부터 그린다.
    buildings.sort(key=lambda b: max(p[1] for p in b[1]))

    random.seed(4)
    segments = [pair for line in paths for pair in zip(line, line[1:])]
    trees = []
    for _ in range(6000):
        p = (random.uniform(-40, 1000), random.uniform(-30, 1720))
        if any(math.dist(p, t) < 34 for t in trees):
            continue
        if min(distance(p, a, b) for a, b in segments) < 20:
            continue
        if any(
            inside(p, outline) or min(distance(p, a, b) for a, b in edges(outline)) < 26
            for _, outline in buildings
        ):
            continue
        trees.append(p)
        if len(trees) > 230:
            break

    def rounded(points):
        return [[round(x), round(y)] for x, y in points]

    data = {
        'buildings': [
            {'p': rounded(outline), **({'n': name} if name else {})}
            for name, outline in buildings
        ],
        'paths': [rounded(line) for line in paths],
        'trees': rounded(trees),
    }
    (ROOT / 'assets/campus/campus_picture.json').write_text(
        json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n'
    )


if __name__ == '__main__':
    main()
