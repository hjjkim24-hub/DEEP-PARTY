#!/usr/bin/env python3
"""DEEP PARTY 진지한 UI 아이콘 (놋쇠 · 먹 · 낡은 나무 · 쇠 · 유리 · 진홍).
SVG 로 그려 Chrome(playwright)으로 투명 PNG 로 뽑음.
  python3 tools/hud_icons/icons.py           → textures/ui/items/*.png (256) + textures/ui/hud/*.png
빛은 모두 왼쪽 위에서. 바깥 테두리는 어두운 먹색 선(#120b06)으로 통일."""
import os, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
INK = "#120b06"

# ── 공용 그라데이션 (id 앞에 아이콘 이름을 붙여 겹치지 않게) ──
def defs(n):
    return f"""<defs>
 <linearGradient id="{n}brass" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0bf"/><stop offset=".3" stop-color="#d6a84e"/><stop offset=".65" stop-color="#7a5418"/><stop offset="1" stop-color="#c99b47"/></linearGradient>
 <linearGradient id="{n}brassV" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6dc96"/><stop offset=".45" stop-color="#b98a35"/><stop offset="1" stop-color="#5e4011"/></linearGradient>
 <linearGradient id="{n}iron" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#b9c2c4"/><stop offset=".35" stop-color="#6d7779"/><stop offset=".75" stop-color="#2b3234"/><stop offset="1" stop-color="#596163"/></linearGradient>
 <linearGradient id="{n}wood" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#a5764a"/><stop offset=".5" stop-color="#6b4526"/><stop offset="1" stop-color="#3a2312"/></linearGradient>
 <linearGradient id="{n}parch" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6e7c4"/><stop offset=".55" stop-color="#d8bd88"/><stop offset="1" stop-color="#9b7b48"/></linearGradient>
 <linearGradient id="{n}bone" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fbf3df"/><stop offset=".55" stop-color="#ddcfae"/><stop offset="1" stop-color="#9c8b66"/></linearGradient>
 <radialGradient id="{n}crim" cx=".35" cy=".3" r=".9"><stop offset="0" stop-color="#ff8b7c"/><stop offset=".35" stop-color="#cf2f33"/><stop offset=".8" stop-color="#6e0c16"/><stop offset="1" stop-color="#3c050b"/></radialGradient>
 <radialGradient id="{n}glow" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#fff" stop-opacity=".9"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
 <filter id="{n}sh" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="6" stdDeviation="5" flood-color="#000" flood-opacity=".55"/></filter>
</defs>"""

def svg(n, body, vb="0 0 256 256"):
    return f'<svg id="{n}" xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="256" height="256">{defs(n)}<g filter="url(#{n}sh)">{body}</g></svg>'

I = {}

# 물약: 코르크 마개 유리병 + 진홍 물약 + 노끈 + 놋쇠 꼬리표
I["potion"] = lambda n: svg(n, f"""
 <path d="M108 40 h40 v30 c0 6 4 10 10 16 c22 20 34 40 34 70 c0 44-32 72-64 72 s-64-28-64-72 c0-30 12-50 34-70 c6-6 10-10 10-16 z" fill="#1d2a2c" stroke="{INK}" stroke-width="6"/>
 <path d="M70 150 c4-10 18-14 34-10 s36 10 52-2 c12-6 24-2 30 8 c2 40-28 64-58 64 s-60-22-58-60 z" fill="url(#{n}crim)"/>
 <path d="M82 160 c10-4 26 2 40 0" stroke="#ff9d8c" stroke-width="4" fill="none" opacity=".5" stroke-linecap="round"/>
 <path d="M96 100 c-14 14-24 30-24 52" stroke="#e8f4f2" stroke-width="7" fill="none" opacity=".45" stroke-linecap="round"/>
 <ellipse cx="102" cy="190" rx="8" ry="14" fill="#fff" opacity=".18" transform="rotate(20 102 190)"/>
 <rect x="102" y="22" width="52" height="26" rx="6" fill="url(#{n}wood)" stroke="{INK}" stroke-width="5"/>
 <path d="M108 30 h40" stroke="#c9996a" stroke-width="3" opacity=".6"/>
 <path d="M100 66 c18 8 38 8 56 0" stroke="#8a6a3e" stroke-width="7" fill="none" stroke-linecap="round"/>
 <path d="M150 68 l18 30" stroke="#8a6a3e" stroke-width="5" stroke-linecap="round"/>
 <path d="M160 92 l26 8 l-6 22 l-26-8 z" fill="url(#{n}brass)" stroke="{INK}" stroke-width="4"/>
 <circle cx="166" cy="100" r="3" fill="{INK}"/>""")

# 방패: 둥근 나무 방패 + 쇠 테 + 리벳 + 따개비
def _shield(n):
    rivets = "".join(f'<circle cx="{128+92*__import__("math").cos(a)}" cy="{132+92*__import__("math").sin(a)}" r="5" fill="#c5ccce" stroke="{INK}" stroke-width="2"/>' for a in [k*0.785 for k in range(8)])
    barn = ""
    for (x, y, r) in [(150, 96, 13), (168, 118, 10), (140, 118, 8), (96, 168, 11), (112, 182, 8), (176, 164, 7)]:
        barn += f'<circle cx="{x}" cy="{y}" r="{r}" fill="#d8d2c0" stroke="{INK}" stroke-width="3"/><circle cx="{x}" cy="{y}" r="{r*0.45}" fill="#3a3a33"/><path d="M{x-r*0.7} {y-r*0.3} a {r} {r} 0 0 1 {r*1.2} -{r*0.4}" stroke="#fff" stroke-width="2" fill="none" opacity=".6"/>'
    return svg(n, f"""
 <circle cx="128" cy="132" r="104" fill="url(#{n}iron)" stroke="{INK}" stroke-width="6"/>
 <circle cx="128" cy="132" r="86" fill="url(#{n}wood)" stroke="{INK}" stroke-width="4"/>
 <path d="M52 112 h152 M48 140 h160 M54 168 h148" stroke="#2a170a" stroke-width="3" opacity=".55"/>
 <path d="M70 96 c30-30 80-34 112-8" stroke="#c99a6a" stroke-width="5" fill="none" opacity=".35" stroke-linecap="round"/>
 <circle cx="128" cy="132" r="24" fill="url(#{n}iron)" stroke="{INK}" stroke-width="5"/>
 <circle cx="120" cy="124" r="7" fill="#fff" opacity=".45"/>
 {rivets}{barn}""")
I["shield"] = _shield

# 주사위: 오래된 뼈 주사위 (3/4 시점)
I["dice"] = lambda n: svg(n, f"""
 <path d="M128 30 l86 40 v100 l-86 50 l-86-50 v-100 z" fill="#6f6045" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
 <path d="M128 30 l86 40 l-86 42 l-86-42 z" fill="url(#{n}bone)"/>
 <path d="M42 70 l86 42 v108 l-86-50 z" fill="#d6c7a2"/>
 <path d="M214 70 l-86 42 v108 l86-50 z" fill="#a89772"/>
 <path d="M128 30 l86 40 v100 l-86 50 l-86-50 v-100 z M42 70 l86 42 l86-42 M128 112 v108" fill="none" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
 <ellipse cx="128" cy="71" rx="11" ry="6" fill="#2a1d10"/>
 <g fill="#2a1d10"><ellipse cx="70" cy="110" rx="8" ry="10"/><ellipse cx="100" cy="170" rx="8" ry="10"/><ellipse cx="85" cy="140" rx="8" ry="10"/></g>
 <g fill="#241a0e"><ellipse cx="156" cy="128" rx="8" ry="10"/><ellipse cx="190" cy="110" rx="8" ry="10"/><ellipse cx="156" cy="186" rx="8" ry="10"/><ellipse cx="190" cy="168" rx="8" ry="10"/></g>
 <path d="M60 78 l60 28" stroke="#fff" stroke-width="5" opacity=".55" stroke-linecap="round"/>
 <path d="M150 150 l20 -6 M60 196 l14 6" stroke="#5a4a30" stroke-width="2" opacity=".6"/>""")

# 두루마리: 양피지 + 붉은 밀랍 봉인
I["scroll"] = lambda n: svg(n, f"""
 <path d="M60 70 h132 v120 h-132 z" fill="url(#{n}parch)" stroke="{INK}" stroke-width="5"/>
 <path d="M78 98 h96 M78 118 h84 M78 138 h96 M78 158 h70" stroke="#6b5030" stroke-width="4" opacity=".55" stroke-linecap="round"/>
 <rect x="40" y="52" width="176" height="34" rx="17" fill="url(#{n}parch)" stroke="{INK}" stroke-width="5"/>
 <rect x="40" y="174" width="176" height="34" rx="17" fill="url(#{n}parch)" stroke="{INK}" stroke-width="5"/>
 <ellipse cx="40" cy="69" rx="10" ry="17" fill="#b39463" stroke="{INK}" stroke-width="4"/><ellipse cx="216" cy="69" rx="10" ry="17" fill="#9b7b48" stroke="{INK}" stroke-width="4"/>
 <ellipse cx="40" cy="191" rx="10" ry="17" fill="#b39463" stroke="{INK}" stroke-width="4"/><ellipse cx="216" cy="191" rx="10" ry="17" fill="#9b7b48" stroke="{INK}" stroke-width="4"/>
 <path d="M60 60 h140" stroke="#fff6dd" stroke-width="4" opacity=".7" stroke-linecap="round"/>
 <path d="M150 182 c-4 20 6 34 22 40 l-4-22 l18 10 c-2-14-10-24-20-28" fill="#8e1a20" stroke="{INK}" stroke-width="3"/>
 <circle cx="164" cy="176" r="22" fill="url(#{n}crim)" stroke="{INK}" stroke-width="4"/>
 <path d="M156 170 l8 -6 l8 6 l-3 10 h-10 z" fill="none" stroke="#5a0710" stroke-width="3"/>""")

# 소라: 뾰족한 나선 꼭대기 + 넓게 벌어진 분홍 입술
I["conch"] = lambda n: svg(n, f"""
 <path d="M44 60 l40 12 c30 -6 70 4 100 30 c26 24 36 60 26 92 c-8 24 -30 38 -58 34 c-34 -4 -66 -30 -86 -64 c-16 -28 -26 -64 -22 -104 z" fill="url(#{n}bone)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
 <path d="M44 60 l30 26 M64 74 l30 18 M84 72 c4 14 6 30 2 46 M118 76 c6 18 6 40 -2 60" stroke="#8a6a44" stroke-width="5" fill="none" stroke-linecap="round"/>
 <path d="M74 116 c20 6 40 4 58 -6 M86 150 c24 6 48 2 70 -12" stroke="#a5865e" stroke-width="5" fill="none" stroke-linecap="round"/>
 <path d="M150 112 c26 18 40 48 36 76 c-4 26 -28 40 -52 36 c14 -10 22 -26 22 -44 c0 -26 -10 -48 -6 -68 z" fill="#efb2a2" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
 <path d="M152 128 c14 16 22 36 20 58" stroke="#c4776a" stroke-width="5" fill="none" stroke-linecap="round"/>
 <path d="M60 80 c20 -6 50 -2 72 8" stroke="#fff" stroke-width="6" opacity=".6" fill="none" stroke-linecap="round"/>
 <g fill="#d4c2a0" stroke="{INK}" stroke-width="3"><path d="M128 74 l10 -18 l8 20 z"/><path d="M160 90 l16 -12 l2 20 z"/><path d="M98 70 l4 -18 l10 16 z"/></g>""")

# 산소통: 놋쇠 잠수 탱크 + 밸브 + 압력계
I["oxygen"] = lambda n: svg(n, f"""
 <rect x="80" y="70" width="96" height="160" rx="44" fill="url(#{n}brass)" stroke="{INK}" stroke-width="6"/>
 <path d="M80 120 h96 M80 196 h96" stroke="{INK}" stroke-width="5"/>
 <rect x="80" y="118" width="96" height="10" fill="#5e4011" opacity=".6"/>
 <path d="M98 92 v120" stroke="#fff6d0" stroke-width="9" opacity=".55" stroke-linecap="round"/>
 <rect x="112" y="40" width="32" height="34" rx="6" fill="url(#{n}iron)" stroke="{INK}" stroke-width="5"/>
 <rect x="92" y="30" width="72" height="16" rx="6" fill="url(#{n}iron)" stroke="{INK}" stroke-width="5"/>
 <circle cx="186" cy="54" r="22" fill="url(#{n}brass)" stroke="{INK}" stroke-width="5"/>
 <circle cx="186" cy="54" r="14" fill="#efe6cf" stroke="{INK}" stroke-width="3"/>
 <path d="M186 54 l8 -8" stroke="#8e1a20" stroke-width="3" stroke-linecap="round"/>
 <path d="M144 50 h22" stroke="{INK}" stroke-width="6"/>
 <g fill="#3a2a0e"><circle cx="100" cy="160" r="4"/><circle cx="156" cy="160" r="4"/></g>""")

# 곰덫: 쇠 이빨 덫 (벌어진 모습)
def _trap(n):
    teeth_top = "".join(f'<path d="M{60+k*20} 120 l10 -26 l10 26" fill="#c9d0d2" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>' for k in range(7))
    teeth_bot = "".join(f'<path d="M{60+k*20} 150 l10 26 l10 -26" fill="#a7afb1" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>' for k in range(7))
    return svg(n, f"""
 <ellipse cx="128" cy="200" rx="104" ry="28" fill="url(#{n}iron)" stroke="{INK}" stroke-width="6"/>
 <path d="M36 120 c0-40 40-62 92-62 s92 22 92 62" fill="none" stroke="url(#{n}iron)" stroke-width="16" stroke-linecap="round"/>
 <path d="M36 120 c0-40 40-62 92-62 s92 22 92 62" fill="none" stroke="{INK}" stroke-width="4" opacity=".7"/>
 {teeth_top}
 <path d="M44 120 h168" stroke="url(#{n}iron)" stroke-width="12" stroke-linecap="round"/>
 <path d="M44 150 h168" stroke="url(#{n}iron)" stroke-width="12" stroke-linecap="round"/>
 {teeth_bot}
 <circle cx="128" cy="196" r="20" fill="url(#{n}brass)" stroke="{INK}" stroke-width="5"/>
 <path d="M56 70 c30-14 70-16 100-6" stroke="#fff" stroke-width="5" opacity=".4" fill="none" stroke-linecap="round"/>
 <path d="M220 196 c20 4 24 20 14 30" stroke="#6d7779" stroke-width="8" fill="none" stroke-linecap="round"/>
 <g fill="#7a3a1c" opacity=".5"><circle cx="90" cy="208" r="5"/><circle cx="170" cy="190" r="4"/></g>""")
I["bear_trap"] = _trap

# 그물: 대나무 막대에 걸린 그물 + 코르크 부표
def _net(n):
    lines = ""
    for k in range(8):
        x = 52 + k * 22
        lines += f'<path d="M{x} 64 C {x-6} 120, {x+10} 170, {x+4} 220" stroke="#b9a37a" stroke-width="3.5" fill="none"/>'
    for k in range(7):
        y = 86 + k * 20
        lines += f'<path d="M48 {y} C 100 {y+10}, 160 {y-6}, 212 {y+6}" stroke="#a48c62" stroke-width="3" fill="none"/>'
    floats = "".join(f'<ellipse cx="{58+k*28}" cy="62" rx="11" ry="9" fill="{"#c0542f" if k % 2 else "#e0cfa2"}" stroke="{INK}" stroke-width="3"/>' for k in range(6))
    return svg(n, f"""
 {lines}
 <path d="M30 56 h196" stroke="url(#{n}wood)" stroke-width="14" stroke-linecap="round"/>
 <path d="M30 56 h196" stroke="{INK}" stroke-width="3" opacity=".6"/>
 {floats}
 <path d="M60 222 h140" stroke="#6b5030" stroke-width="5" stroke-linecap="round"/>""")
I["net"] = _net

# 금 주사위
I["golden_dice"] = lambda n: svg(n, f"""
 <path d="M128 30 l86 40 v100 l-86 50 l-86-50 v-100 z" fill="#5e4011" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
 <path d="M128 30 l86 40 l-86 42 l-86-42 z" fill="url(#{n}brass)"/>
 <path d="M42 70 l86 42 v108 l-86-50 z" fill="#d9ab4e"/>
 <path d="M214 70 l-86 42 v108 l86-50 z" fill="#93661f"/>
 <path d="M128 30 l86 40 v100 l-86 50 l-86-50 v-100 z M42 70 l86 42 l86-42 M128 112 v108" fill="none" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
 <path d="M128 62 l6 10 l11 1 l-8 8 l2 11 l-11-6 l-11 6 l2-11 l-8-8 l11-1 z" fill="#8e1a20" stroke="{INK}" stroke-width="2"/>
 <g fill="#3a2508"><ellipse cx="70" cy="110" rx="8" ry="10"/><ellipse cx="100" cy="170" rx="8" ry="10"/></g>
 <g fill="#2e1d05"><ellipse cx="156" cy="128" rx="8" ry="10"/><ellipse cx="190" cy="168" rx="8" ry="10"/><ellipse cx="173" cy="148" rx="8" ry="10"/></g>
 <path d="M60 78 l60 28" stroke="#fff6d0" stroke-width="6" opacity=".8" stroke-linecap="round"/>
 <circle cx="196" cy="56" r="10" fill="url(#{n}glow)"/><path d="M196 40 v32 M180 56 h32" stroke="#fff" stroke-width="2" opacity=".8"/>""")

# 잠수종: 놋쇠 종 + 둥근 창
I["diving_bell"] = lambda n: svg(n, f"""
 <path d="M64 200 c0-70 20-150 64-150 s64 80 64 150 z" fill="url(#{n}brass)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
 <rect x="48" y="196" width="160" height="22" rx="8" fill="url(#{n}brassV)" stroke="{INK}" stroke-width="5"/>
 <path d="M70 150 c4-40 20-70 40-84" stroke="#fff6d0" stroke-width="8" opacity=".5" fill="none" stroke-linecap="round"/>
 <path d="M66 160 h124 M74 110 h108" stroke="{INK}" stroke-width="4" opacity=".7"/>
 <g fill="#2a1d08"><circle cx="76" cy="160" r="3"/><circle cx="100" cy="160" r="3"/><circle cx="128" cy="160" r="3"/><circle cx="156" cy="160" r="3"/><circle cx="180" cy="160" r="3"/></g>
 <circle cx="128" cy="132" r="24" fill="url(#{n}iron)" stroke="{INK}" stroke-width="5"/>
 <circle cx="128" cy="132" r="15" fill="#1e4a52" stroke="{INK}" stroke-width="3"/>
 <path d="M120 124 a10 10 0 0 1 12 -4" stroke="#bfe3ea" stroke-width="3" fill="none"/>
 <rect x="116" y="30" width="24" height="24" rx="5" fill="url(#{n}iron)" stroke="{INK}" stroke-width="4"/>
 <path d="M128 30 c0-12 14-14 22-8" stroke="#6d7779" stroke-width="6" fill="none" stroke-linecap="round"/>""")

# 크라켄 뿔나팔: 휘어진 뿔 + 놋쇠 띠
I["kraken_horn"] = lambda n: svg(n, f"""
 <path d="M40 200 c20-6 40-26 60-56 c24-36 50-80 90-96 c14-6 30-4 36 6 c-30 14-46 40-60 70 c-22 46-50 78-104 92 c-12 2-22-4-22-16 z" fill="url(#{n}bone)" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
 <ellipse cx="214" cy="56" rx="14" ry="22" transform="rotate(30 214 56)" fill="#3a2a18" stroke="{INK}" stroke-width="5"/>
 <path d="M86 160 l30 20 M120 112 l30 18" stroke="url(#{n}brass)" stroke-width="16"/>
 <path d="M86 160 l30 20 M120 112 l30 18" stroke="{INK}" stroke-width="3" opacity=".6"/>
 <path d="M56 196 c30-10 50-32 70-62 c20-30 40-60 70-76" stroke="#fff" stroke-width="5" opacity=".5" fill="none" stroke-linecap="round"/>
 <path d="M60 210 c30 14 70 4 90-24" stroke="#5e4a30" stroke-width="4" fill="none" stroke-dasharray="6 8"/>
 <g fill="#8a7a5a"><path d="M150 150 c6 4 10 10 8 18" stroke="#8a7a5a" stroke-width="3" fill="none"/></g>""")

# 인어의 눈물: 물방울 모양 진주 보석 + 은빛 사슬
I["mermaid_tear"] = lambda n: svg(n, f"""
 <circle cx="128" cy="140" r="90" fill="url(#{n}glow)" opacity=".25"/>
 <path d="M128 40 c30 50 70 90 70 130 a70 70 0 0 1 -140 0 c0-40 40-80 70-130 z" fill="#3fa9b8" stroke="{INK}" stroke-width="6"/>
 <path d="M128 60 c24 44 56 80 56 112 a56 56 0 0 1 -56 54 z" fill="#1c6e7c" opacity=".7"/>
 <path d="M128 40 c30 50 70 90 70 130 a70 70 0 0 1 -140 0 c0-40 40-80 70-130 z M128 40 v186 M64 170 l64 -30 l64 30 M80 210 l48 -70 l48 70" fill="none" stroke="#bff0f4" stroke-width="2.5" opacity=".55"/>
 <path d="M96 128 c6-20 18-40 30-58" stroke="#fff" stroke-width="8" opacity=".75" fill="none" stroke-linecap="round"/>
 <circle cx="102" cy="168" r="6" fill="#fff" opacity=".7"/>
 <path d="M128 40 c0-14 10-20 18-18" stroke="#c9d0d2" stroke-width="5" fill="none" stroke-linecap="round"/>""")

# 해적 갈고리: 쇠 갈고리 + 가죽 팔목
I["pirate_hook"] = lambda n: svg(n, f"""
 <path d="M136 58 c50 0 72 36 60 72 c-8 24-34 36-58 30" fill="none" stroke="url(#{n}iron)" stroke-width="22" stroke-linecap="round"/>
 <path d="M136 58 c50 0 72 36 60 72 c-8 24-34 36-58 30" fill="none" stroke="{INK}" stroke-width="4" opacity=".6"/>
 <path d="M136 58 l-12 -8 l-4 18 z" fill="#c9d0d2" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
 <path d="M150 52 c26 4 40 24 36 50" stroke="#fff" stroke-width="5" opacity=".55" fill="none" stroke-linecap="round"/>
 <path d="M138 154 l-4 34" stroke="url(#{n}iron)" stroke-width="18" stroke-linecap="round"/>
 <rect x="96" y="180" width="80" height="18" rx="6" fill="url(#{n}brassV)" stroke="{INK}" stroke-width="5"/>
 <path d="M90 196 h92 l-10 44 h-72 z" fill="url(#{n}wood)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>
 <path d="M104 210 h64 M108 226 h56" stroke="#2a170a" stroke-width="3" opacity=".6"/>
 <g fill="#c9a35a"><circle cx="104" cy="204" r="4"/><circle cx="168" cy="204" r="4"/></g>""")

# ── HUD: 루비 하트 · 빈 하트 · 금화 ──
HUD = {}
HUD["heart"] = lambda n: f"""<svg id="{n}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 34 31" width="136" height="124"><defs>
 <linearGradient id="{n}bz" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff2c4"/><stop offset=".35" stop-color="#c79a45"/><stop offset=".7" stop-color="#5e4114"/><stop offset="1" stop-color="#d7b46a"/></linearGradient>
 <radialGradient id="{n}rb" cx=".38" cy=".3" r=".85"><stop offset="0" stop-color="#ff9a8a"/><stop offset=".35" stop-color="#e0393a"/><stop offset=".75" stop-color="#8a111b"/><stop offset="1" stop-color="#4a0610"/></radialGradient></defs>
 <path d="M17 30 C 7 22, 1 16.5, 1 9.5 A 8 8 0 0 1 17 5.5 A 8 8 0 0 1 33 9.5 C 33 16.5, 27 22, 17 30 Z" fill="url(#{n}bz)"/>
 <path d="M17 26.5 C 9 20, 4 15.5, 4 10 A 5.6 5.6 0 0 1 17 8.6 A 5.6 5.6 0 0 1 30 10 C 30 15.5, 25 20, 17 26.5 Z" fill="url(#{n}rb)" stroke="#3a0409" stroke-width=".8"/>
 <path d="M17 8.6 L 17 26.5 M4.5 11 L 17 16 L 29.5 11 M 9 20 L 17 16 L 25 20" stroke="rgba(255,190,180,.28)" stroke-width=".8" fill="none"/>
 <ellipse cx="10.5" cy="11" rx="3.6" ry="2.2" transform="rotate(-30 10.5 11)" fill="rgba(255,255,255,.7)"/>
 <circle cx="23.5" cy="10.5" r="1.1" fill="rgba(255,255,255,.55)"/></svg>"""
HUD["heart_empty"] = lambda n: f"""<svg id="{n}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 34 31" width="136" height="124">
 <path d="M17 30 C 7 22, 1 16.5, 1 9.5 A 8 8 0 0 1 17 5.5 A 8 8 0 0 1 33 9.5 C 33 16.5, 27 22, 17 30 Z" fill="#6b5326" opacity=".8"/>
 <path d="M17 26.5 C 9 20, 4 15.5, 4 10 A 5.6 5.6 0 0 1 17 8.6 A 5.6 5.6 0 0 1 30 10 C 30 15.5, 25 20, 17 26.5 Z" fill="#0b171c" stroke="#000" stroke-width=".8"/>
 <path d="M12 13 L 15 17 L 13 21" stroke="rgba(200,163,90,.4)" stroke-width=".9" fill="none"/></svg>"""
HUD["coin"] = lambda n: f"""<svg id="{n}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="128" height="128"><defs>
 <linearGradient id="{n}cr" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3c2"/><stop offset=".45" stop-color="#d9a640"/><stop offset=".8" stop-color="#7a5414"/><stop offset="1" stop-color="#c79a3e"/></linearGradient>
 <radialGradient id="{n}cf" cx=".4" cy=".35" r=".8"><stop offset="0" stop-color="#ffe9a0"/><stop offset=".6" stop-color="#d8a23c"/><stop offset="1" stop-color="#9a6b1c"/></radialGradient></defs>
 <circle cx="16" cy="16" r="15" fill="url(#{n}cr)"/>
 <circle cx="16" cy="16" r="14" fill="none" stroke="#6b470f" stroke-width="1.2" stroke-dasharray="1.4 1.5"/>
 <circle cx="16" cy="16" r="11.2" fill="url(#{n}cf)" stroke="#8a5e16" stroke-width=".9"/>
 <g fill="none" stroke-linecap="round" transform="translate(16 16)">
  <g stroke="#fff2c0" stroke-width="1.6" transform="translate(-.6 -.6)"><path d="M0 -6.5 V 6"/><path d="M-3.2 -3.8 H 3.2"/><path d="M-6 1.8 Q -5 6.6 0 6.6 Q 5 6.6 6 1.8"/><circle cx="0" cy="-7.6" r="1.4"/></g>
  <g stroke="#7a4f10" stroke-width="1.6"><path d="M0 -6.5 V 6"/><path d="M-3.2 -3.8 H 3.2"/><path d="M-6 1.8 Q -5 6.6 0 6.6 Q 5 6.6 6 1.8"/><circle cx="0" cy="-7.6" r="1.4"/></g></g>
 <path d="M6.5 11 A 10.5 10.5 0 0 1 14 5.6" stroke="rgba(255,255,255,.75)" stroke-width="1.6" fill="none" stroke-linecap="round"/></svg>"""
HUD["kraken"] = lambda n: f"""<svg id="{n}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="128" height="128"><defs>
 <radialGradient id="{n}k" cx=".45" cy=".3" r=".8"><stop offset="0" stop-color="#f08a78"/><stop offset=".55" stop-color="#b5363a"/><stop offset="1" stop-color="#5a0d16"/></radialGradient></defs>
 <g fill="url(#{n}k)" stroke="#2a0508" stroke-width=".9" stroke-linejoin="round">
  <path d="M8 31 C 6 25, 11 22, 11 17 L 14 17 C 14 23, 9 25, 11 31 Z"/>
  <path d="M24 31 C 26 25, 21 22, 21 17 L 18 17 C 18 23, 23 25, 21 31 Z"/>
  <path d="M14.4 31 C 13.5 26, 15 23, 14.6 18 L 17.4 18 C 17 23, 18.5 26, 17.6 31 Z"/>
  <path d="M16 2 C 23.5 2, 25.5 8, 25 13 C 24.6 17, 21 19.5, 16 19.5 C 11 19.5, 7.4 17, 7 13 C 6.5 8, 8.5 2, 16 2 Z"/></g>
 <g fill="#ffd36b"><ellipse cx="12.4" cy="13" rx="1.9" ry="1.3"/><ellipse cx="19.6" cy="13" rx="1.9" ry="1.3"/></g>
 <g fill="#1a0204"><rect x="12" y="12" width=".8" height="2.1"/><rect x="19.2" y="12" width=".8" height="2.1"/></g>
 <path d="M11 6 C 13 4.5, 17 4.2, 19.5 5.4" stroke="rgba(255,255,255,.45)" stroke-width="1.2" fill="none" stroke-linecap="round"/></svg>"""


def main():
    from playwright.sync_api import sync_playwright
    page = "<html><body style='margin:0;background:transparent'>" + "".join(f(k) for k, f in I.items()) + "".join(f("hud_" + k) for k, f in HUD.items()) + "</body></html>"
    tmp = "/tmp/hud_icons.html"
    open(tmp, "w").write(page)
    only = sys.argv[1:]
    os.makedirs(os.path.join(ROOT, "textures/ui/hud"), exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path="/usr/bin/google-chrome")
        pg = b.new_page(viewport={"width": 600, "height": 600})
        pg.goto("file://" + tmp)
        for k in I:
            # 아이템 그림은 이제 런웨이 그림을 씀 (2026-12-07) — --items 를 줄 때만 벡터 그림으로 덮어씀
            if "--items" not in only:
                continue
            if only and k not in only and len(only) > 1:
                continue
            pg.locator(f"#{k}").screenshot(path=os.path.join(ROOT, f"textures/ui/items/{k}.png"), omit_background=True)
        for k in HUD:
            pg.locator(f"#hud_{k}").screenshot(path=os.path.join(ROOT, f"textures/ui/hud/{k}.png"), omit_background=True)
        b.close()
    print("ok", len(I), "items +", len(HUD), "hud")


if __name__ == "__main__":
    main()
