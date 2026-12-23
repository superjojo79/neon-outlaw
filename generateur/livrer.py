"""Copie dans le jeu les kits et niveaux du générateur, seule source à modifier.

python generateur/livrer.py              copie vers godot/kits et godot/niveaux
python generateur/livrer.py --controle   échoue si une copie diffère, sans rien écrire
"""
import sys
from pathlib import Path

KITS = ['gare']
NIVEAUX = ['gare-triage', 'gare-depot']

ici = Path(__file__).resolve().parent
jeu = ici.parent / 'godot'


def contenu(fichier: Path) -> bytes | None:
    if not fichier.is_file():
        return None
    octets = fichier.read_bytes()
    return octets.replace(b'\r\n', b'\n') if fichier.suffix == '.json' else octets


paires = [(ici / f'{n}.json', jeu / 'niveaux' / f'{n}.json') for n in NIVEAUX]
for kit in KITS:
    source = ici / f'kit-{kit}'
    paires += [(f, jeu / 'kits' / kit / f.name) for f in sorted([source / 'kit.json', *source.glob('*.png')])]

attendus = {cible for _, cible in paires}
presents = {*jeu.glob('kits/*/*.png'), *jeu.glob('kits/*/*.json'), *jeu.glob('niveaux/*.json')}
ecarts = [cible for source, cible in paires if contenu(source) is None or contenu(source) != contenu(cible)]
intrus = sorted(presents - attendus)

if '--controle' not in sys.argv:
    for source, cible in paires:
        if cible in ecarts:
            cible.parent.mkdir(parents=True, exist_ok=True)
            cible.write_bytes(contenu(source))
            print('copié', cible.relative_to(jeu.parent).as_posix())
    ecarts = []
for fichier in ecarts:
    print('différent', fichier.relative_to(jeu.parent).as_posix())
for fichier in intrus:
    print('sans source', fichier.relative_to(jeu.parent).as_posix())
print(f'{len(paires)} fichiers, {len(ecarts) + len(intrus)} écarts')
sys.exit(1 if ecarts or intrus else 0)
