# 홈의 캠퍼스 그림(assets/images/scene/*.svg)을 만든다. 세로 300~760이 화면에 보이는 자리다.
import random,sys
OUT=sys.argv[1]
def tree(x,y,h,c,c2,snow):
    s=f'<rect x="{x-2}" y="{y-h*.25:.1f}" width="4" height="{h*.25:.1f}" fill="{c2}"/>'
    for i in range(3):
        w=h*(.24+.09*i);t=y-h+i*h*.22;s+=f'<path d="M{x} {t:.1f}L{x+w:.1f} {t+h*.36:.1f}L{x-w:.1f} {t+h*.36:.1f}Z" fill="{c}"/>'
        if snow: s+=f'<path d="M{x} {t:.1f}L{x+w*.55:.1f} {t+h*.2:.1f}q{-w*.25:.1f} {-h*.03:.1f} {-w*.45:.1f} {h*.03:.1f}q{-w*.3:.1f} {-h*.06:.1f} {-w*.65:.1f} {-h*.03:.1f}Z" fill="#fff"/>'
    return s
P={ # far, mid, near, wall, roof, win(on), win(off), road, tree far, tree near, shadow
'day':('#C22B45','#8A1C4A','#4B1140','#FFE9C7','#5E1445','#8A1C4A','#8A1C4A','#FFC93C',('#6B1547','#3A0C33'),('#3A0C33','#2A0826'),'#C97A1A'),
'night':('#4B1F8C','#2E1262','#190A38','#241050','#120726','#FFD34D','#4A2E8C','#8F5BE0',('#3A1878','#160830'),('#120726','#0B0418'),'#5B34A0'),
'snow_day':('#2F6BEA','#CFDFFF','#FFFFFF','#FFE3B8','#FFFFFF','#2446B8','#2446B8','#9DBEFF',('#1C46B4','#122E7C'),('#1C46B4','#122E7C'),'#7FA6F5'),
'snow_night':('#2A3FB0','#C6D2FF','#FFFFFF','#1A2468','#FFFFFF','#FFD34D','#33409A','#A9BBFF',('#14206B','#0B1348'),('#1B2F9C','#0B1348'),'#7F95EE')}
L,R=-700,1090
for n,(far,mid,near,wall,roof,win,off,road,tf,tn,sh) in P.items():
    random.seed(4); snow='snow' in n; night='night' in n; s=''
    if night:
        for _ in range(60): s+=f'<circle cx="{random.uniform(L,R):.0f}" cy="{random.uniform(300,430):.0f}" r="{random.choice([1,1.3,1.8])}" fill="#fff" fill-opacity="{random.uniform(.4,.95):.2f}"/>'
        s+='<path d="M322 304A33 33 0 1 1 288 348A27 27 0 1 0 322 304Z" fill="#FFE9A8"/>'
    else: s+=f'<circle cx="{292 if not snow else 318}" cy="{405 if not snow else 352}" r="{74 if not snow else 38}" fill="#FFE07A"/>'
    s+=f'<path d="M{L} 440H-150Q-60 400 0 455Q60 400 120 430T230 415Q300 370 390 440Q470 400 560 440H{R}V780H{L}Z" fill="{far}"/>'
    s+=f'<path d="M{L} 520H0Q90 468 190 492T390 500H{R}V780H{L}Z" fill="{mid}"/>'
    bx,by=62,424
    s+=f'<path d="M{bx} {by-6}h150v78h-150z" fill="{wall}"/><path d="M{bx+54} {by-40}h42v112h-42z" fill="{wall}"/><path d="M{bx+48} {by-38}L{bx+75} {by-66}L{bx+102} {by-38}Z" fill="{roof}"/><rect x="{bx-5}" y="{by-12}" width="60" height="9" rx="2" fill="{roof}"/><rect x="{bx+95}" y="{by-12}" width="60" height="9" rx="2" fill="{roof}"/>'
    for r in range(2):
        for c in [8,24,40,102,118,134]:
            on=(r,c) in [(0,24),(1,118),(1,8)]
            s+=f'<rect x="{bx+c-2}" y="{by+8+r*24}" width="10" height="14" rx="1" fill="{win if on else off}"/>'
    s+=f'<circle cx="{bx+75}" cy="{by-16}" r="9" fill="{win}"/><path d="M{bx+75} {by-21}v5l4 3" stroke="{wall}" stroke-width="1.8" fill="none" stroke-linecap="round"/><path d="M{bx+66} {by+72}v-22a9 9 0 0 1 18 0v22z" fill="{win}"/>'
    s+=f'<path d="M{L} 540H0Q90 480 190 500T390 512H{R}V780H{L}Z" fill="{mid}"/>'
    s+=f'<path d="M129 494C150 520 250 520 246 556C240 596 90 590 96 660C100 700 160 740 190 760H400C330 730 190 700 186 664C184 610 292 606 290 552C288 508 170 512 145 494Z" fill="{road}"/>'
    for x,y,h in [(24,520,74),(44,532,54),(338,520,88),(366,534,64),(306,530,50),(-70,540,86),(-110,548,60),(-240,540,78),(-420,545,90),(-460,550,60),(470,535,80),(520,545,60),(650,540,92),(820,545,70),(860,550,90)]: s+=tree(x,y,h,*tf,snow)
    s+=f'<path d="M{L} 640H-120Q-60 660 0 660Q40 640 66 672T60 780H{L}Z" fill="{near}"/><path d="M{R} 620H480Q430 600 390 600Q300 610 262 668T390 780H{R}Z" fill="{near}"/><path d="M{L} 742H0Q120 712 230 738T390 726H{R}V780H{L}Z" fill="{near}"/>'
    for x,y,h in [(362,690,130),(14,664,96),(-130,700,130),(-330,690,110),(560,700,130),(780,690,110)]: s+=tree(x,y,h,*tn,snow)
    s+=f'<ellipse cx="143" cy="737" rx="36" ry="7" fill="{sh}" fill-opacity=".75"/>'
    if snow:
        for _ in range(190):
            x,y=random.uniform(L,R),random.uniform(300,740)
            if 90<x<340 and y>595: continue
            s+=f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{random.uniform(1.5,4):.1f}" fill="#fff" fill-opacity="{random.uniform(.6,1):.2f}"/>'
    open(f'{OUT}/{n}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="1790" height="460" viewBox="-700 300 1790 460">{s}</svg>\n')
