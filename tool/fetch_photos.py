"""Finds public-domain photos on Wikimedia Commons and draws a numbered sheet."""
import io, json, os, urllib.parse, urllib.request
from PIL import Image, ImageDraw

UA = {'User-Agent': 'RoehensPhotoPicker/1.0 (https://github.com/helpfavourv1/Roehens)'}
QUERIES = ['house front driveway', 'living room interior', 'shop interior',
           'warehouse aisle', 'garden backyard house', 'office entrance lobby']


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40).read()


chosen = os.environ.get('PHOTO_URL')
if chosen:
    Image.open(io.BytesIO(get(chosen))).convert('RGB').save('photos/chosen.png')
    raise SystemExit(0)

picks, sheet = [], []
for q in QUERIES:
    args = {'action': 'query', 'format': 'json', 'generator': 'search', 'gsrnamespace': 6,
            'gsrlimit': 30, 'gsrsearch': f'{q} filetype:bitmap haswbstatement:P275=Q6938433',
            'prop': 'imageinfo', 'iiprop': 'url|size|extmetadata', 'iiurlwidth': 1280}
    data = json.loads(get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(args)))
    found = 0
    for page in sorted(data.get('query', {}).get('pages', {}).values(), key=lambda p: p['index']):
        info = page['imageinfo'][0]
        licence = info['extmetadata'].get('LicenseShortName', {}).get('value', '')
        w, h = info['width'], info['height']
        if 'CC0' not in licence or w < 1920 or not 1.3 <= w / h <= 1.9:
            continue
        try:
            image = Image.open(io.BytesIO(get(info['thumburl']))).convert('RGB')
        except Exception as error:
            print('skip', page['title'], error)
            continue
        number = len(picks) + 1
        picks.append(f"PHOTO {number} | {licence} | {info['descriptionurl']} | {info['thumburl']}")
        cell = image.resize((480, 270))
        draw = ImageDraw.Draw(cell)
        draw.rectangle([0, 0, 60, 40], fill='black')
        draw.text((12, 6), str(number), fill='white', font_size=26)
        sheet.append(cell)
        found += 1
        if found == 3:
            break

rows = (len(sheet) + 2) // 3
canvas = Image.new('RGB', (1460, rows * 280), 'white')
for i, cell in enumerate(sheet):
    canvas.paste(cell, ((i % 3) * 490, (i // 3) * 280))
canvas.save('photos/sheet.png')
print('\n'.join(picks))
