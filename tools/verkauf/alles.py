#!/usr/bin/env python3
"""alles.py: sammelt alles für die Verkaufsseite in einen Ordner und eine ZIP, mit eingesetztem Namen und einer Vorschau zum Anklicken.

Texte aus tools/verkauf/, dazu Spielbilder, Film, Schleifen und Bilder mit Schriftzug aus $T/verkauf/ (bilder.sh, film.sh, schleifen.py, kapseln.py).
Ergebnis: $T/verkauf/<Name>_Verkaufsseite.zip, der Ordner daneben. Vorschau.html zeigt alles so beisammen, wie es später auf der Seite steht.
Geprüft wird: die Regeln des Ladens (pruefen.py und der Skill steam-verkaufsseite), und ob die Zahlen in den Texten zu data/ passen.
Nichts davon gehört ins Git, und veröffentlichen darf es nur der Besitzer. Ende 0 = alles da und in Ordnung."""
import html, json, os, re, shutil, subprocess, sys, zipfile

HIER = os.path.dirname(os.path.abspath(__file__)); WURZEL = os.path.dirname(os.path.dirname(HIER))
V = (os.environ.get('AOB_ARBEIT') or os.environ.get('TMPDIR', '/tmp') + '/aob') + '/verkauf'
NAME = re.search(r'^config/name="(.*)"$', open(WURZEL + '/project.godot', encoding='utf-8').read(), re.M)[1]
ZIEL = f'{V}/{re.sub("[^A-Za-z0-9]", "", NAME.title())}_Verkaufsseite'
TEXTE = ('kurztext', 'beschreibung', 'probefassung', 'ki')
ZAHLWORT = {'en': 'no one two three four five six seven'.split(), 'de': 'keine eine zwei drei vier fünf sechs sieben'.split()}
fehler = []


def lies(datei): return open(f'{HIER}/{datei}', encoding='utf-8').read().strip().replace('@NAME@', NAME)
def daten(name): return json.load(open(f'{WURZEL}/data/{name}.json', encoding='utf-8'))


def zahlen_stimmen():
    """Nichts versprechen, was fehlt: Was die Texte zählen, zählt data/ genauso."""
    techs, ai = daten('techs'), daten('ai')
    zahl = {'ages': len(daten('ages')), 'classes': len(daten('classes')['classes']), 'nations': len(ai['nations']), 'techs': len(techs)}
    for sprache, worte in (('en', ('ages', 'classes', 'different neighbors', 'technologies')), ('de', ('Zeitalter', 'Klassen', 'verschiedene Nachbarn', 'Forschungen'))):
        text = lies(f'beschreibung_{sprache}.txt').lower()
        for (was, n), wort in zip(zahl.items(), worte):
            if not any(f'{z} {wort.lower()}' in text for z in (str(n), *ZAHLWORT[sprache][n:n + 1])): fehler.append(f'beschreibung_{sprache}.txt: in data/ stehen {n} ({was}), der Text sagt etwas anderes')


def absaetze(text):
    """Die Auszeichnung des Ladens ([h2], [list], [Bild: …]) als Seite."""
    t = html.escape(text, quote=False)
    t = re.sub(r'\[list\](.*?)\[/list\]', lambda m: '<ul>' + ''.join(f'<li>{z.strip()}</li>' for z in m[1].split('[*]')[1:]) + '</ul>', t, flags=re.S)
    t = re.sub(r'\[h2\](.*?)\[/h2\]\n?', r'<h3>\1</h3>\n\n', t)
    t = re.sub(r'\[Bild: (\S+?)\]', lambda m: f'<img src="schleifen/{m[1]}" alt="">' if os.path.exists(f'{ZIEL}/schleifen/{m[1]}') else fehler.append('Schleife fehlt: ' + m[1]) or '', t)
    return '\n'.join(b if b.startswith('<') else f'<p>{b}</p>' for b in re.split(r'\n\s*\n', t) if b.strip())


def unterlage(text):
    """LADENSEITE.md als Seite: Überschriften, Tabellen, Listen, Absätze."""
    def satz(s): return re.sub(r'`(.+?)`', r'<code>\1</code>', re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', html.escape(s, quote=False)))
    aus = []
    for block in re.split(r'\n\s*\n', text):
        if block.startswith('#'): aus.append(f'<h2>{satz(block.lstrip("# "))}</h2>')
        elif block.startswith('|'):
            reihen = [z.strip().strip('|').split('|') for z in block.split('\n') if not re.fullmatch(r'[|\s:-]+', z)]
            aus.append('<table>' + ''.join('<tr>' + ''.join(f'<td>{satz(f.strip())}</td>' for f in r) + '</tr>' for r in reihen) + '</table>')
        elif block.startswith('- '): aus.append('<ul>' + ''.join(f'<li>{satz(" ".join(z.split()))}</li>' for z in re.split(r'\n- ', '\n' + block)[1:]) + '</ul>')
        else: aus.append(f'<p>{satz(" ".join(block.split()))}</p>')
    return '\n'.join(aus)


def seite():
    bilder = sorted(os.listdir(ZIEL + '/spielbilder')); tags = [z for z in lies('schlagwoerter.txt').split('\n') if z]
    def sprache(s, titel, zeigen):
        meine = [b for b in bilder if b.endswith('_german.png') == (s == 'de')]
        return f'''<section id="{s}"{"" if zeigen else " hidden"}>
<div class="oben"><div><video controls preload="none" poster="film/vorschau.png" src="film/film.mp4"></video>
<div class="reihe">{"".join(f'<a href="spielbilder/{b}"><img src="spielbilder/{b}" alt=""></a>' for b in meine)}</div></div>
<div><img src="kapseln/{KOPF}" alt="{html.escape(NAME)}"><p>{html.escape(lies(f"kurztext_{s}.txt"), quote=False)}</p>
<p class="tags">{"".join(f"<span>{html.escape(t)}</span>" for t in tags)}</p></div></div>
<h2>{titel[0]}</h2><div class="text">{absaetze(lies(f"beschreibung_{s}.txt"))}</div>
<h2>{titel[1]}</h2><div class="text">{absaetze(lies(f"probefassung_{s}.txt"))}</div>
<h2>{titel[2]}</h2><div class="text">{absaetze(lies(f"ki_{s}.txt"))}</div></section>'''
    kapseln = ''.join(f'<figure><img src="kapseln/{k}" alt=""><figcaption>{k}</figcaption></figure>' for k in sorted(os.listdir(ZIEL + '/kapseln')) if k.endswith(('.png', '.jpg')))
    return f'''<!DOCTYPE html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>{html.escape(NAME)}: Vorschau der Verkaufsseite</title><style>
@font-face {{ font-family: Titel; src: url(schrift/grenze-latin-800-normal.woff2) }} @font-face {{ font-family: Text; src: url(schrift/signika-latin-500-normal.woff2) }}
body {{ margin: 0 auto; max-width: 1180px; padding: 24px; background: #1d1511; color: #efe3cf; font: 18px/1.5 Text, sans-serif }} h1, h2, h3 {{ font-family: Titel, serif; line-height: 1.15 }}
h1 {{ font-size: 40px }} h2 {{ margin: 48px 0 12px; border-bottom: 2px solid #6b4a2f; padding-bottom: 6px }} h3 {{ margin: 32px 0 8px; font-size: 25px; color: #ffd98a }} img, video {{ max-width: 100%; display: block; border-radius: 4px }}
button {{ font: inherit; padding: 8px 20px; margin-right: 8px; border: 0; border-radius: 4px; background: #c69255; color: #2a1a10; cursor: pointer }} button[aria-pressed=true] {{ background: #3b6fd1; color: #fff }}
.oben {{ display: grid; grid-template-columns: 2fr 1fr; gap: 20px; margin-top: 20px }} .reihe {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin-top: 8px }} .text {{ max-width: 640px }} .text img {{ width: 616px; margin: 20px 0 }}
.tags span {{ display: inline-block; background: #3a2a1f; padding: 2px 10px; margin: 0 6px 6px 0; border-radius: 3px; font-size: 15px }} table {{ border-collapse: collapse }} td {{ border: 1px solid #5a4230; padding: 8px 12px; vertical-align: top }} tr:first-child td {{ font-family: Titel, serif }}
code {{ background: #3a2a1f; padding: 1px 5px; border-radius: 3px }} figure {{ display: inline-block; margin: 0 16px 20px 0; vertical-align: top; max-width: 560px }} figcaption {{ font-size: 15px; opacity: .8 }} @media (max-width: 800px) {{ .oben {{ grid-template-columns: 1fr }} }}
</style><h1>So sieht die Verkaufsseite aus</h1><p>Nur eine Vorschau auf deinem PC. Veröffentlicht ist nichts, das machst nur du. Ein Klick auf ein Bild zeigt es groß.</p>
<p><button aria-pressed="true" onclick="zeig('de', this)">Deutsch</button><button aria-pressed="false" onclick="zeig('en', this)">Englisch</button></p>
{sprache("de", ("Über dieses Spiel", "Text für die kostenlose Demo", "Angabe zur KI"), True)}
{sprache("en", ("About this game", "Text for the free demo", "AI disclosure"), False)}
<h2>Alle Bilder mit Schriftzug</h2>{kapseln}
{unterlage(lies("LADENSEITE.md").split(chr(10), 1)[1].strip())}
<script>function zeig(s, k) {{ for (const a of ["de", "en"]) document.getElementById(a).hidden = a !== s; for (const b of document.querySelectorAll("button")) b.setAttribute("aria-pressed", b === k) }}</script></html>'''


shutil.rmtree(ZIEL, ignore_errors=True); os.makedirs(ZIEL + '/texte')
for teil in ('bilder:spielbilder', 'schleifen', 'kapseln'):
    von, nach = (teil.split(':') * 2)[:2]
    if os.path.isdir(f'{V}/{von}'): shutil.copytree(f'{V}/{von}', f'{ZIEL}/{nach}')
    else: os.makedirs(f'{ZIEL}/{nach}'); fehler.append(f'{V}/{von} fehlt')
for ordner, dateien in (('film', [f'{V}/film.mp4', f'{V}/vorschau.png']), ('schrift', [f'{WURZEL}/assets/fonts/{d}' for d in ('grenze-latin-800-normal.woff2', 'signika-latin-500-normal.woff2', 'OFL.txt')])):
    os.makedirs(f'{ZIEL}/{ordner}')
    for d in dateien: shutil.copy(d, f'{ZIEL}/{ordner}') if os.path.exists(d) else fehler.append(d + ' fehlt')
KOPF = next((k for k in sorted(os.listdir(ZIEL + '/kapseln')) if k.startswith('kopf')), '')
for d in [f'{t}_{s}.txt' for t in TEXTE for s in ('de', 'en')] + ['schlagwoerter.txt']: open(f'{ZIEL}/texte/{d}', 'w', encoding='utf-8', newline='\r\n').write(lies(d) + '\n')
zahlen_stimmen(); open(ZIEL + '/Vorschau.html', 'w', encoding='utf-8').write(seite())
pruefer = WURZEL + '/.claude/skills/steam-verkaufsseite/seite/scripts/check_store_assets.py'
for s in ('en', 'de'):
    if subprocess.run([sys.executable, pruefer, '--short', f'{ZIEL}/texte/kurztext_{s}.txt', '--about', f'{ZIEL}/texte/beschreibung_{s}.txt']).returncode: fehler.append('Text ' + s)
if subprocess.run([sys.executable, HIER + '/pruefen.py', V]).returncode: fehler.append('pruefen.py')
with zipfile.ZipFile(ZIEL + '.zip', 'w') as z:  # Bilder und Film sind schon klein, packen bringt nichts
    for ordner, _, dateien in os.walk(ZIEL):
        for d in sorted(dateien): z.write(f'{ordner}/{d}', os.path.relpath(f'{ordner}/{d}', V))
print(f'{ZIEL}.zip, {os.path.getsize(ZIEL + ".zip") / 1048576:.0f} MB'); print('\n'.join('FEHLER ' + f for f in fehler) or 'FERTIG'); sys.exit(bool(fehler))
