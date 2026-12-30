import math, subprocess, sys, os
# Draws the UI icon sheets (4x4 icons of 256 px) and textures used by CartoonUiTheme.
# Run: python scripts/ui_icons/make_icons.py <output folder>. Needs Edge or Chrome (BROWSER).
BROWSER = os.environ.get("BROWSER", r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe")
os.makedirs(sys.argv[1], exist_ok=True)
os.chdir(sys.argv[1])
INK = "#17131f"
defs = []
def grad(name, top, bot, x2=0, y2=1):
    defs.append(f'<linearGradient id="{name}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bot}"/></linearGradient>')
    return f"url(#{name})"
STEEL = grad("steel", "#eef4ff", "#8fa2c4")
DARKSTEEL = grad("dsteel", "#7f90b4", "#4a5678")
GOLD = grad("gold", "#ffe96b", "#ff9f0f")
DGOLD = grad("dgold", "#ffb52b", "#d96a00")
RED = grad("red", "#ff7a7f", "#e01937")
PINK = grad("pink", "#ff9af0", "#e02fbf")
PURP = grad("purp", "#cf96ff", "#7c2ff0")
BLUE = grad("blue", "#6fe0ff", "#0f86f0")
GREEN = grad("green", "#a8ff5c", "#1fb52c")
DGREEN = grad("dgreen", "#37c545", "#0c7a2c")
CREAM = grad("cream", "#fffbe8", "#f3d79a")
WHITE = grad("white", "#ffffff", "#d7e2f5")
ORANGE = grad("orange", "#ffc24a", "#ff6a13")
BROWN = grad("brown", "#c98a4b", "#84481d")
CYAN = grad("cyan", "#aaf6ff", "#23c3ee")
IK = f'stroke="{INK}" stroke-width="8" stroke-linejoin="round" stroke-linecap="round"'
IK5 = f'stroke="{INK}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
def p(d, fill, st=IK, extra=""): return f'<path d="{d}" fill="{fill}" {st} {extra}/>'
def c(x, y, r, fill, st=IK): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" {st}/>'
def r(x, y, w, h, rx, fill, st=IK, extra=""): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" {st} {extra}/>'
def shine(d, w=9, o=.85): return f'<path d="{d}" fill="none" stroke="#fff" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" opacity="{o}"/>'
def e(x, y, rx, ry, fill, st="", extra=""): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" {st} {extra}/>'
def star(cx, cy, R, rr, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180 / n); q = R if i % 2 == 0 else rr
        pts.append(f"{cx + q * math.cos(a):.1f} {cy + q * math.sin(a):.1f}")
    return "M" + " L".join(pts) + "Z"
def gear():
    out = []
    n = 8; d = ""
    for i in range(n):
        a = 360 / n * i
        for off, q in ((-15, 76), (-10, 104), (10, 104), (15, 76)):
            t = math.radians(a + off)
            d += ("M" if not d else " L") + f"{128 + q * math.cos(t):.1f} {128 + q * math.sin(t):.1f}"
    return p(d + "Z", STEEL) + c(128, 128, 38, DARKSTEEL) + c(128, 128, 20, "#2a3350", IK5) + shine("M76 104 A60 60 0 0 1 112 74")
ic = {}
ic["Gear"] = gear()
ic["Quest"] = p("M64 44 H176 Q196 44 196 66 V196 Q196 218 174 218 H74 Q54 218 54 196 Z", CREAM) + p("M64 44 Q40 44 40 68 Q40 86 58 86 H78 V62 Q78 44 64 44Z", DGOLD) + p("M174 218 Q214 218 214 190 H104 Q104 218 82 218 Z", DGOLD) \
    + "".join(f'<path d="M126 {y} H176" stroke="#a8702f" stroke-width="11" stroke-linecap="round"/>' for y in (84, 122, 160)) + "".join(shine_ for shine_ in [f'<path d="M84 {y} l9 9 l17 -19" fill="none" stroke="#1fae35" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>' for y in (84, 122, 160)])
ic["Gift"] = r(44, 108, 168, 108, 14, PINK) + r(32, 76, 192, 44, 12, PURP) + r(108, 78, 40, 138, 2, GOLD) + p("M128 76 C96 76 60 66 66 42 C72 20 112 30 128 76Z", GOLD) + p("M128 76 C160 76 196 66 190 42 C184 20 144 30 128 76Z", GOLD) + c(128, 74, 13, DGOLD, IK5) + shine("M48 92 H84", 8) + shine("M60 134 V182", 8, .5)
ic["Egg"] = p("M128 30 C172 30 206 104 206 148 C206 194 172 226 128 226 C84 226 50 194 50 148 C50 104 84 30 128 30Z", PURP) + '<clipPath id="eg"><path d="M128 30 C172 30 206 104 206 148 C206 194 172 226 128 226 C84 226 50 194 50 148 C50 104 84 30 128 30Z"/></clipPath><g clip-path="url(#eg)">' + p("M40 150 L68 128 L96 154 L128 126 L160 154 L188 128 L216 150 V182 L188 160 L160 186 L128 158 L96 186 L68 160 L40 182Z", GOLD, IK5) + c(108, 86, 13, "#ffe9ff", "") + c(152, 98, 10, "#ffe9ff", "") + c(128, 206, 12, "#ffe9ff", "") + "</g>" + p("M128 30 C172 30 206 104 206 148 C206 194 172 226 128 226 C84 226 50 194 50 148 C50 104 84 30 128 30Z", "none") + shine("M78 122 C84 96 94 78 106 64", 10)
ic["Lock"] = p("M82 120 V86 C82 26 174 26 174 86 V120 H148 V88 C148 60 108 60 108 88 V120Z", STEEL) + r(50, 108, 156, 114, 22, GOLD) + p("M128 142 a20 20 0 0 1 11 36.700000 l5 24 h-32 l5 -24 A20 20 0 0 1 128 142Z", "#4a2508", "") + shine("M68 132 Q68 124 78 124 H110", 9)
ic["Check"] = p("M34 136 L68 102 L106 138 L188 54 L222 88 L108 206 Z", GREEN) + shine("M66 118 L104 156 L116 144", 8, .55) + shine("M136 124 L188 72", 9, .8)
ic["Trophy"] = p("M66 62 H30 C30 118 54 138 84 142 L82 118 C66 114 56 102 54 84 H68Z", DGOLD) + p("M190 62 H226 C226 118 202 138 172 142 L174 118 C190 114 200 102 202 84 H188Z", DGOLD) + p("M112 156 H144 V190 H112Z", DGOLD) + r(76, 186, 104, 34, 9, BROWN) + p("M60 38 H196 C196 110 184 166 128 166 C72 166 60 110 60 38Z", GOLD) + p(star(128, 96, 34, 15), "#fff3b0", IK5) + shine("M78 56 C78 86 82 110 90 126", 9)
ic["Clock"] = r(112, 18, 32, 30, 8, DARKSTEEL) + p("M186 58 l16 -16 l20 20 l-16 16Z", DARKSTEEL) + c(128, 136, 88, RED) + c(128, 136, 64, WHITE) + f'<path d="M128 136 V94" stroke="{INK}" stroke-width="13" stroke-linecap="round"/><path d="M128 136 L160 152" stroke="#e01937" stroke-width="12" stroke-linecap="round"/>' + c(128, 136, 10, INK, "") + shine("M58 118 A74 74 0 0 1 92 72", 8, .75)
ic["Bolt"] = p("M150 20 L56 142 H112 L92 236 L202 104 H142 L168 20Z", GOLD) + shine("M144 44 L88 118", 10)
ic["Shield"] = p("M128 24 C158 46 188 52 212 52 C216 132 190 196 128 232 C66 196 40 132 44 52 C68 52 98 46 128 24Z", BLUE) + p("M128 60 C146 72 164 78 180 80 C180 134 162 172 128 196Z", "#ffffff55", "") + p(star(128, 124, 40, 18), GOLD, IK5) + shine("M66 76 C66 112 72 138 86 162", 9)
ic["Crown"] = p("M36 84 L84 126 L128 46 L172 126 L220 84 L200 196 H56Z", GOLD) + r(52, 184, 152, 34, 10, DGOLD) + c(36, 80, 14, RED, IK5) + c(220, 80, 14, RED, IK5) + c(128, 44, 16, RED, IK5) + c(128, 200, 10, BLUE, IK5) + c(88, 200, 8, PINK, IK5) + c(168, 200, 8, PINK, IK5) + shine("M66 128 L74 166", 9)
ic["Star"] = p(star(128, 136, 112, 52), GOLD, f'stroke="{INK}" stroke-width="8" stroke-linejoin="round"') + shine("M104 98 L118 66", 10) + shine("M56 112 L84 110", 9, .7)
def clover():
    s = f'<path d="M136 150 C140 190 160 214 188 224" fill="none" stroke="{INK}" stroke-width="30" stroke-linecap="round"/><path d="M136 150 C140 190 160 214 188 224" fill="none" stroke="#1d8f2f" stroke-width="15" stroke-linecap="round"/>'
    for a in (0, 90, 180, 270):
        s += f'<g transform="rotate({a} 128 122)">' + p("M128 122 C96 96 70 66 88 42 C104 24 122 34 128 48 C134 34 152 24 168 42 C186 66 160 96 128 122Z", GREEN) + "</g>"
    return s + shine("M96 62 C98 54 104 50 110 52", 8) + shine("M50 100 C52 92 58 88 64 88", 8) + shine("M180 100 C184 92 192 92 198 98", 8, .7)
ic["Clover"] = clover()
ic["Flame"] = p("M132 18 C140 62 206 88 206 156 C206 204 170 234 128 234 C86 234 50 204 50 158 C50 124 72 104 78 74 C94 82 102 94 104 108 C122 88 134 58 132 18Z", ORANGE) + p("M132 112 C138 140 168 150 168 184 C168 210 150 222 128 222 C106 222 88 208 88 184 C88 160 104 154 108 138 C116 142 120 146 122 152 C130 142 134 128 132 112Z", "#ffe667", IK5) + shine("M72 152 C70 164 72 176 76 186", 9, .75)
ic["Ticket"] = '<g transform="rotate(-14 128 128)">' + p("M26 78 H230 V108 A22 22 0 0 0 230 152 V182 H26 V152 A22 22 0 0 0 26 108Z", GOLD) + f'<path d="M172 86 V176" stroke="{INK}" stroke-width="7" stroke-dasharray="11 11"/>' + p(star(104, 132, 36, 16), "#fff7c9", IK5) + shine("M46 94 H78", 9) + "</g>"
ic["Friends"] = p("M136 216 C136 168 154 146 184 146 C214 146 232 168 232 216Z", BLUE) + c(184, 106, 34, "#ffd9a8") + p("M22 224 C22 164 48 140 88 140 C128 140 154 164 154 224Z", GREEN) + c(88, 88, 44, "#ffe0b5") + shine("M58 78 C62 66 70 60 80 58", 9) + shine("M44 196 C46 180 52 172 60 168", 8, .7)
b = {}
b["Speaker"] = p("M30 98 H74 L132 48 V208 L74 158 H30Z", BLUE) + f'<path d="M164 96 C182 114 182 142 164 160 M192 68 C226 102 226 154 192 188" fill="none" stroke="{INK}" stroke-width="32" stroke-linecap="round"/><path d="M164 96 C182 114 182 142 164 160 M192 68 C226 102 226 154 192 188" fill="none" stroke="#ffffff" stroke-width="16" stroke-linecap="round"/>' + shine("M46 116 H78 L112 86", 8, .7)
b["Screen"] = r(24, 40, 208, 146, 18, DARKSTEEL) + r(44, 58, 168, 108, 8, BLUE, IK5) + p("M100 186 H156 L166 218 H90Z", STEEL) + r(72, 208, 112, 18, 9, STEEL) + p("M60 152 L98 104 L126 134 L152 112 L196 152Z", GREEN, IK5) + c(176, 86, 13, "#ffe667", IK5)
b["Gamepad"] = p("M78 74 H178 C220 74 238 118 236 168 C234 210 198 214 178 178 H78 C58 214 22 210 20 168 C18 118 36 74 78 74Z", PURP) + p("M72 104 h20 v16 h16 v20 h-16 v16 h-20 v-16 h-16 v-20 h16Z", WHITE, IK5) + c(166, 114, 13, "#ffe667", IK5) + c(194, 138, 13, "#7dff6a", IK5) + shine("M58 94 C64 88 72 86 82 86", 8, .7)
b["Magnet"] = '<g transform="rotate(35 128 128)">' + p("M40 40 H98 V134 C98 174 158 174 158 134 V40 H216 V136 C216 250 40 250 40 136Z", RED) + r(40, 34, 58, 46, 6, WHITE) + r(158, 34, 58, 46, 6, WHITE) + shine("M58 100 V138 C60 160 66 174 76 186", 9) + "</g>"
def cab(o, i, v):
    return p("M128 36 C168 20 196 44 194 72 C228 78 238 118 216 142 C232 176 206 212 170 208 C152 236 104 236 86 208 C50 212 24 176 40 142 C18 118 28 78 62 72 C60 44 88 20 128 36Z", o) + p("M128 78 C158 66 184 90 178 118 C196 142 180 182 148 184 C138 198 118 198 108 184 C76 182 60 142 78 118 C72 90 98 66 128 78Z", i, IK5) + f'<path d="M128 92 V186 M128 134 C142 128 152 118 156 106 M128 134 C114 128 104 118 100 106 M128 164 C142 160 154 152 160 142 M128 164 C114 160 102 152 96 142" fill="none" stroke="{v}" stroke-width="8" stroke-linecap="round"/>' + shine("M56 98 C60 90 66 86 74 86", 9)
b["Cabbage"] = cab(DGREEN, GREEN, "#eaffc4")
b["GoldCabbage"] = cab(DGOLD, GOLD, "#fffbe0")
b["Paw"] = p("M128 118 C168 118 200 152 196 186 C192 218 158 214 128 206 C98 214 64 218 60 186 C56 152 88 118 128 118Z", ORANGE) + "".join(f'<g transform="rotate({a} {x} {y})">' + e(x, y, w, h, ORANGE, IK) + "</g>" for x, y, w, h, a in ((50, 112, 22, 30, -28), (98, 66, 23, 33, -8), (158, 66, 23, 33, 8), (206, 112, 22, 30, 28))) + shine("M86 170 C90 154 100 144 112 140", 9) + shine("M88 56 C90 50 94 47 98 47", 7)
b["Evolve"] = p("M128 20 L222 116 H170 V160 H86 V116 H34Z", GREEN) + r(86, 176, 84, 24, 8, GREEN) + r(86, 212, 84, 20, 8, GREEN) + shine("M62 104 L124 42", 10)
b["Enchant"] = '<g transform="rotate(45 128 150)">' + r(114, 104, 28, 140, 12, BROWN) + r(112, 100, 32, 34, 8, GOLD) + "</g>" + p(star(164, 86, 66, 30, 5, -80), PINK) + p(star(60, 66, 26, 9, 4), "#fff6b0", IK5) + p(star(216, 176, 24, 8, 4), "#fff6b0", IK5) + shine("M146 72 L158 50", 8)
b["Coin"] = c(128, 128, 98, GOLD) + c(128, 128, 70, DGOLD, IK5) + p("M116 74 H140 V86 C156 90 164 100 166 112 H142 C140 106 136 104 128 104 C118 104 114 108 114 113 C114 120 122 122 132 124 C152 128 168 136 168 154 C168 168 156 178 140 180 V192 H116 V180 C98 178 88 166 88 152 H112 C112 158 118 162 128 162 C138 162 143 158 143 153 C143 146 134 144 124 142 C104 138 90 130 90 114 C90 100 100 90 116 86Z", "#fff3b0", IK5) + shine("M52 106 A80 80 0 0 1 92 56", 10)
b["Potion"] = r(98, 24, 60, 30, 9, BROWN) + p("M106 54 H150 V98 C190 112 214 142 214 172 C214 210 182 232 128 232 C74 232 42 210 42 172 C42 142 66 112 106 98Z", CYAN) + '<clipPath id="po"><path d="M106 54 H150 V98 C190 112 214 142 214 172 C214 210 182 232 128 232 C74 232 42 210 42 172 C42 142 66 112 106 98Z"/></clipPath><g clip-path="url(#po)">' + p("M30 158 C64 140 94 176 128 158 C162 140 192 176 226 158 V244 H30Z", PINK, IK5) + "</g>" + c(100, 194, 10, "#ffe4fb", "") + c(150, 186, 13, "#ffe4fb", "") + c(134, 212, 7, "#ffe4fb", "") + shine("M66 152 C72 140 80 130 92 124", 9)
b["Rocket"] = '<g transform="rotate(40 128 128)">' + p("M104 196 H152 L128 246Z", ORANGE) + p("M88 134 L48 178 V206 L94 190Z", RED) + p("M168 134 L208 178 V206 L162 190Z", RED) + p("M128 8 C170 44 178 100 164 200 H92 C78 100 86 44 128 8Z", WHITE) + p("M128 8 C146 24 158 44 164 68 H92 C98 44 110 24 128 8Z", RED) + c(128, 108, 22, BLUE) + shine("M100 96 C98 124 100 152 104 176", 8, .9) + "</g>"
b["Trap"] = f'<path d="M34 150 A94 94 0 0 1 222 150" fill="none" stroke="{INK}" stroke-width="42" stroke-linecap="round"/><path d="M34 150 A94 94 0 0 1 222 150" fill="none" stroke="#b9c6df" stroke-width="26" stroke-linecap="round"/>' + "".join(p(f"M{128 + 84 * math.cos(math.radians(a - 7)):.0f} {150 + 84 * math.sin(math.radians(a - 7)):.0f} L{128 + 46 * math.cos(math.radians(a)):.0f} {150 + 46 * math.sin(math.radians(a)):.0f} L{128 + 84 * math.cos(math.radians(a + 7)):.0f} {150 + 84 * math.sin(math.radians(a + 7)):.0f}Z", WHITE, IK5) for a in (-162, -132, -106, -74, -48, -18)) + r(22, 158, 212, 44, 16, DARKSTEEL) + c(128, 162, 32, RED) + shine("M40 176 H84", 8, .6) + shine("M112 154 C114 148 118 145 124 144", 7)
b["Slide"] = "".join(p(f"M44 {y} L128 {y + 62} L212 {y} V{y + 44} L128 {y + 106} L44 {y + 44}Z", f) for y, f in ((34, CYAN), (112, BLUE))) + shine("M62 58 L112 95", 8) + shine("M62 136 L112 173", 8)
b["Dash"] = "".join(p(f"M{x} 44 L{x + 62} 128 L{x} 212 H{x + 48} L{x + 110} 128 L{x + 48} 44Z", f) for x, f in ((30, "url(#gold)"), (112, "url(#orange)"))) + shine("M58 62 L92 108", 8) + shine("M140 62 L174 108", 8)
b["Info"] = c(128, 128, 98, BLUE) + c(128, 78, 17, "#fff", IK5) + p("M108 110 H146 V176 H158 V200 H102 V176 H114 V134 H108Z", "#ffffff", IK5) + shine("M52 106 A80 80 0 0 1 92 56", 10)

d3 = {}
d3["Cart"] = f'<path d="M22 46 H56 L70 82" fill="none" stroke="{INK}" stroke-width="32" stroke-linecap="round" stroke-linejoin="round"/><path d="M22 46 H56 L70 82" fill="none" stroke="#dbe6fa" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/>' + p("M60 74 H232 L212 160 H82Z", RED) + "".join(f'<path d="M{x} 86 L{x2} 148" stroke="#fff" stroke-width="9" stroke-linecap="round" opacity=".8"/>' for x, x2 in ((98, 108), (134, 138), (170, 167), (204, 194))) + r(76, 158, 144, 24, 11, STEEL) + c(102, 206, 20, DARKSTEEL) + c(192, 206, 20, DARKSTEEL) + c(102, 206, 6, "#fff", "") + c(192, 206, 6, "#fff", "")
d3["Book"] = p("M46 52 C46 34 58 26 74 26 H198 Q210 26 210 38 V206 Q210 230 190 230 H72 Q46 230 46 206Z", BLUE) + p("M66 190 H204 V222 H72 Q56 222 56 206 Q56 190 66 190Z", WHITE, IK5) + p("M46 206 V52 C46 34 58 26 74 26 V188 Q46 188 46 206Z", DARKSTEEL, IK5) + '<g transform="translate(76 48) scale(.5)">' + ic["Egg"].replace('id="eg"', 'id="eg2"').replace("url(#eg)", "url(#eg2)") + "</g>" + shine("M88 44 H112", 8, .7)
d3["Sneaker"] = p("M40 68 C60 88 84 88 104 66 L150 110 C168 128 204 130 224 146 Q236 156 234 178 H26 C22 140 28 100 40 68Z", CYAN) + p("M20 176 H238 Q240 208 212 208 H42 Q18 208 20 176Z", WHITE) + p("M156 116 C172 128 204 130 224 146 Q234 156 234 176 H166 C150 160 148 136 156 116Z", BLUE, IK5) + "".join(f'<path d="M{x} {y} l20 -20" stroke="{INK}" stroke-width="20" stroke-linecap="round"/><path d="M{x} {y} l20 -20" stroke="#fff" stroke-width="9" stroke-linecap="round"/>' for x, y in ((100, 108), (118, 124), (136, 140))) + p("M46 140 L84 122 L76 146 L108 142 L56 168 L64 148Z", GOLD, IK5) + shine("M50 92 C46 104 44 114 44 124", 8)
d3["Cash"] = '<g transform="rotate(-10 128 128)">' + r(36, 112, 188, 92, 12, DGREEN) + r(32, 88, 188, 92, 12, GREEN) + r(28, 62, 188, 92, 12, GREEN) + r(44, 78, 156, 60, 8, "#caffa6", IK5) + c(122, 108, 26, GREEN, IK5) + '<path d="M122 92 V124 M131 98 C126 94 113 94 113 101 C113 109 131 106 131 115 C131 122 117 122 112 117" fill="none" stroke="#0b5a20" stroke-width="6" stroke-linecap="round"/>' + c(62, 108, 7, "#1fb52c", "") + c(182, 108, 7, "#1fb52c", "") + "</g>"
def wheel():
    cols = [RED, GOLD, GREEN, CYAN, PURP, PINK, ORANGE, BLUE]
    s = c(128, 138, 104, DGOLD)
    for i, f in enumerate(cols):
        a, b2 = math.radians(i * 45 - 22.5), math.radians(i * 45 + 22.5)
        s += p(f"M128 138 L{128 + 84 * math.cos(a):.1f} {138 + 84 * math.sin(a):.1f} A84 84 0 0 1 {128 + 84 * math.cos(b2):.1f} {138 + 84 * math.sin(b2):.1f}Z", f, IK5)
    return s + c(128, 138, 24, WHITE) + p(star(128, 138, 15, 7), GOLD, "") + p("M104 16 H152 L128 66Z", RED) + shine("M52 104 A84 84 0 0 1 78 74", 8, .7)
d3["Wheel"] = wheel()
def bunny(fur, inner, eye, brow=False):
    s = p("M88 120 C62 86 56 30 80 22 C106 16 116 70 116 110Z", fur) + p("M168 120 C194 86 200 30 176 22 C150 16 140 70 140 110Z", fur) + p("M90 98 C78 76 74 48 82 42 C94 42 100 72 102 100Z", inner, "") + p("M166 98 C178 76 182 48 174 42 C162 42 156 72 154 100Z", inner, "")
    s += p("M128 96 C182 96 214 128 214 168 C214 210 176 232 128 232 C80 232 42 210 42 168 C42 128 74 96 128 96Z", fur)
    if brow:
        s += p("M70 138 L112 160 C110 178 84 180 74 162Z", eye, IK5) + p("M186 138 L144 160 C146 178 172 180 182 162Z", eye, IK5) + p("M88 192 L104 204 L116 192 L128 204 L140 192 L152 204 L168 192 C162 220 94 220 88 192Z", "#fff", IK5)
    else:
        s += e(92, 160, 13, 18, INK) + e(164, 160, 13, 18, INK) + c(96, 153, 5, "#fff", "") + c(168, 153, 5, "#fff", "") + e(68, 188, 14, 9, "#ffb1d8") + e(188, 188, 14, 9, "#ffb1d8") + p("M118 180 H138 L128 192Z", "#ff6fae", IK5) + f'<path d="M128 194 C126 206 112 208 106 202 M128 194 C130 206 144 208 150 202" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'
    return s + shine("M66 140 C74 126 86 118 98 114", 8, .8)
d3["Bunny"] = bunny(WHITE, "#ff9fd0", INK)
NIGHT = grad("night", "#6b5a8e", "#2b2147")
d3["Hare"] = bunny(NIGHT, "#c0264e", "#ff3b4e", True)
d3["House"] = r(164, 40, 30, 60, 5, BROWN) + p("M52 116 H204 V212 Q204 222 194 222 H62 Q52 222 52 212Z", CREAM) + p("M128 24 L232 116 Q238 130 222 132 H34 Q18 130 24 116Z", RED) + r(106, 152, 44, 70, 8, BROWN) + c(140, 190, 5, "#ffe667", "") + r(66, 146, 28, 28, 5, CYAN, IK5) + r(162, 146, 28, 28, 5, CYAN, IK5) + shine("M62 108 L122 56", 9)
d3["Music"] = p("M88 60 L210 32 V72 L112 94 V196 H88Z", PURP) + p("M186 62 H210 V170 H186Z", PURP) + e(78, 198, 36, 28, PURP, IK, 'transform="rotate(-14 78 198)"') + e(178, 172, 36, 28, PURP, IK, 'transform="rotate(-14 178 172)"') + shine("M106 76 L190 56", 8) + shine("M58 192 C62 184 70 180 78 180", 7)
d3["Bat"] = '<g transform="rotate(42 128 128)">' + p("M100 24 C100 4 156 4 156 24 L144 176 H112Z", ORANGE) + r(110, 172, 36, 56, 8, BROWN) + r(102, 222, 52, 22, 10, DARKSTEEL) + "".join(f'<path d="M{x} {y} h{w}" stroke="{INK}" stroke-width="6" stroke-linecap="round"/>' for x, y, w in ((112, 60, 16), (130, 96, 16), (116, 132, 14))) + shine("M114 34 L120 120", 8, .75) + "</g>" + p("M196 32 C190 10 214 6 218 24 C232 6 250 22 238 38 C254 44 246 62 230 58 L204 50Z", GREEN, IK5)
d3["Sale"] = '<g transform="rotate(18 128 128)">' + p("M72 76 L128 26 L184 76 V214 Q184 228 170 228 H86 Q72 228 72 214Z", RED) + c(128, 78, 13, "#fff") + '<path d="M104 190 L152 122" stroke="#fff" stroke-width="13" stroke-linecap="round"/>' + c(106, 132, 11, "none", 'stroke="#fff" stroke-width="10"') + c(150, 180, 11, "none", 'stroke="#fff" stroke-width="10"') + shine("M86 100 V130", 8, .7) + "</g>"
d3["Box"] = p("M128 30 L222 74 V178 L128 228 L34 178 V74Z", BROWN) + p("M128 30 L222 74 L128 120 L34 74Z", grad("boxt", "#ffd89a", "#e8a457")) + p("M128 120 V228 L34 178 V74Z", grad("boxl", "#e2a663", "#b8743a")) + p("M80 52 L174 98 V132 L152 142 V108 L58 62Z", RED, IK5) + shine("M52 104 V152", 8, .55)
d3["Heart"] = p("M128 222 C60 176 26 138 28 92 C30 50 88 30 128 78 C168 30 226 50 228 92 C230 138 196 176 128 222Z", RED) + shine("M56 98 C58 80 70 70 84 70", 11)
d3["Flag"] = r(48, 26, 20, 210, 9, STEEL) + p("M68 40 C104 20 140 62 214 40 V146 C140 168 104 126 68 146Z", WHITE) + '<clipPath id="fl"><path d="M68 40 C104 20 140 62 214 40 V146 C140 168 104 126 68 146Z"/></clipPath><g clip-path="url(#fl)">' + "".join(f'<rect x="{68 + i * 30}" y="{26 + j * 30}" width="30" height="30" fill="{INK}"/>' for i in range(5) for j in range(5) if (i + j) % 2) + "</g>" + p("M68 40 C104 20 140 62 214 40 V146 C140 168 104 126 68 146Z", "none")
d3["Plus"] = p("M98 34 H158 V98 H222 V158 H158 V222 H98 V158 H34 V98 H98Z", GREEN) + shine("M112 50 H140", 9) + shine("M50 114 H98", 9, .7)
d3["Hand"] = p("M96 124 V52 C96 24 134 24 134 52 V104 C146 92 162 96 166 108 C178 100 194 106 196 120 C210 116 222 126 222 142 V170 C222 214 192 236 152 236 C116 236 100 220 84 196 L46 148 C36 126 62 112 78 128Z", WHITE) + f'<path d="M166 112 V136 M196 124 V142" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>' + shine("M112 50 V96", 8, .9) + "".join(f'<path d="{q}" stroke="#ffe667" stroke-width="12" stroke-linecap="round"/>' for q in ("M54 58 L36 46", "M62 30 L52 12", "M166 34 L178 18", "M178 64 L198 56"))
def sheet(icons, name):
    cells = []
    for i, (k, v) in enumerate(icons.items()):
        x, y = i % 4 * 256, i // 4 * 256
        cells.append(f'<g transform="translate({x} {y})"><g transform="translate(14 11) scale(.89)" filter="url(#ol)">{v}</g></g>')
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><defs>{"".join(defs)}
<filter id="ol" x="-20%" y="-20%" width="140%" height="140%" color-interpolation-filters="sRGB">
<feGaussianBlur in="SourceAlpha" stdDeviation="4.2" result="b"/><feComponentTransfer in="b" result="d"><feFuncA type="linear" slope="26" intercept="-1.3"/></feComponentTransfer>
<feOffset in="d" dy="6" result="dd"/><feMerge result="m"><feMergeNode in="d"/><feMergeNode in="dd"/></feMerge>
<feFlood flood-color="{INK}"/><feComposite in2="m" operator="in" result="o"/><feMerge><feMergeNode in="o"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>{"".join(cells)}</svg>'''
    html = f'<html><body style="margin:0;background:transparent">{svg}</body></html>'
    open(name + ".html", "w", encoding="utf-8").write(html)
    here = os.path.abspath(".")
    edge = BROWSER
    subprocess.run([edge, "--headless=new", "--disable-gpu", f"--user-data-dir={here}\\prof", "--hide-scrollbars", "--force-device-scale-factor=1", "--default-background-color=00000000", "--window-size=1024,1024", f"--screenshot={here}\\{name}.png", "file:///" + here.replace("\\", "/") + f"/{name}.html"], check=True, timeout=60, stderr=subprocess.DEVNULL)
def shot(html, name, w, h):
    here = os.path.abspath(".")
    open(name + ".html", "w", encoding="utf-8").write(html)
    subprocess.run([BROWSER, "--headless=new", "--disable-gpu", f"--user-data-dir={here}\\prof", "--hide-scrollbars", "--force-device-scale-factor=1", "--default-background-color=00000000", f"--window-size={w},{h}", f"--screenshot={here}\\{name}.png", "file:///" + here.replace("\\", "/") + f"/{name}.html"], check=True, timeout=60, stderr=subprocess.DEVNULL)
sheet(ic, "icons_a"); sheet(b, "icons_b"); sheet(d3, "icons_c")
print(list(d3))
W = '<html><body style="margin:0;background:transparent">%s</body></html>'
# One classic stud: light rim from the top left, dark rim at the bottom right, short cast shadow
stud = """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128"><defs>
<linearGradient id="l" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".5" stop-color="#fff" stop-opacity="0"/></linearGradient>
<linearGradient id="k" x1="1" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".62"/><stop offset=".5" stop-color="#000" stop-opacity="0"/></linearGradient>
<filter id="f"><feGaussianBlur stdDeviation="3"/></filter></defs>
<mask id="q"><rect width="128" height="128" fill="#fff"/><circle cx="64" cy="64" r="37" fill="#000"/></mask>
<circle cx="70" cy="73" r="39" fill="#000" opacity=".34" filter="url(#f)" mask="url(#q)"/>
<circle cx="64" cy="64" r="38" fill="#fff" opacity=".13"/>
<circle cx="64" cy="64" r="36" fill="none" stroke="url(#l)" stroke-width="7"/><circle cx="64" cy="64" r="36" fill="none" stroke="url(#k)" stroke-width="7"/></svg>"""
shot(W % stud, "stud_round", 128, 128)
rays = "".join(f'<path d="M256 256 L{256 + 400 * math.cos(math.radians(a)):.1f} {256 + 400 * math.sin(math.radians(a)):.1f} L{256 + 400 * math.cos(math.radians(a + 15)):.1f} {256 + 400 * math.sin(math.radians(a + 15)):.1f}Z" fill="#fff"/>' for a in range(0, 360, 30))
shot(W % f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><defs><radialGradient id="m"><stop offset="0" stop-color="#fff"/><stop offset=".55" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient><mask id="x"><rect width="512" height="512" fill="url(#m)"/></mask></defs><g mask="url(#x)">{rays}</g></svg>', "rays_soft", 512, 512)

