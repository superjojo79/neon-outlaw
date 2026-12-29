"""Copie dans le jeu les kits et niveaux du générateur, seule source à modifier.

python generateur/livrer.py              copie vers godot/kits et godot/niveaux
python generateur/livrer.py --controle   échoue si une copie diffère, sans rien écrire
"""
import sys
from pathlib import Path

KITS = ['gare', 'saloon', 'canyon', 'citadelle', 'relais']
NIVEAUX = ['gare-neons', 'gare-triage', 'gare-depot', 'saloon-dernier', 'saloon-couvre-feu',
           'arc1-saloon', 'arc1-cloche', 'arc1-couvre-feu', 'arc1-camp', 'arc1-prison', 'essai-tactique', 'essai-courant',
           'arc2-triage', 'arc2-depot', 'arc2-dette', 'arc2-providence',
           'arc3-portes', 'arc3-mine', 'arc3-puits', 'arc3-nid', 'arc4-remparts', 'arc4-bloc', 'arc4-prisonnier', 'arc4-sloane',
           'arc5-relais', 'arc5-relais-seul', 'arc5-toit', 'arc5-tombe']
# Réglages d'import que le shader du jeu attend ; Godot complète le reste.
# Compression WebP à 90 : invisible sur téléphone, plusieurs fois plus légère dans l'APK que sans perte.
REGLAGES = ['compress/mode=1', 'compress/lossy_quality=0.9', 'mipmaps/generate=true', 'process/premult_alpha=true']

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

images = [cible for _, cible in paires if cible.suffix == '.png']


def import_faux(image: Path) -> bool:
    fiche = image.with_name(image.name + '.import')
    lignes = fiche.read_text('utf8').splitlines() if fiche.is_file() else []
    return not all(r in lignes for r in REGLAGES)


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
    for image in filter(import_faux, images):
        fiche = image.with_name(image.name + '.import')
        texte = fiche.read_text('utf8') if fiche.is_file() else '[remap]\n\nimporter="texture"\n\n[params]\n\n'
        for reglage in REGLAGES:     # en place, pour garder l'identifiant que Godot a donné à l'image
            cle = reglage.split('=')[0] + '='
            lignes = [reglage if l.startswith(cle) else l for l in texte.splitlines()]
            texte = '\n'.join(lignes if reglage in lignes else lignes + [reglage]) + '\n'
        fiche.write_text(texte, 'utf8')
        print('import réglé', fiche.relative_to(jeu.parent).as_posix())
    ecarts = []
ecarts += [i.with_name(i.name + '.import') for i in images if import_faux(i)]
for fichier in ecarts:
    print('différent', fichier.relative_to(jeu.parent).as_posix())
for fichier in intrus:
    print('sans source', fichier.relative_to(jeu.parent).as_posix())
print(f'{len(paires)} fichiers, {len(ecarts) + len(intrus)} écarts')
sys.exit(1 if ecarts or intrus else 0)
