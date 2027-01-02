"""Réutilise le worktree Godot et archive les résultats d’un essai."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
WORKTREE = ROOT / ".worktree" / "essais-godot"
RENDERS = WORKTREE / "godot" / "build" / "essais"
ARCHIVES = ROOT / "reports" / "essais-godot"
RENDER_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".mp4", ".webm", ".mkv", ".avi"}


def git(*args, cwd=ROOT, env=None, data=None):
    result = subprocess.run(
        ["git", "-C", str(cwd), *args], input=data, capture_output=True,
        env=os.environ | {"GIT_OPTIONAL_LOCKS": "0"} | (env or {}),
    )
    if result.returncode:
        raise ValueError(result.stderr.decode("utf-8", errors="replace").strip())
    return result.stdout


def git_path(*args, cwd=ROOT):
    return Path(os.fsdecode(git(*args, cwd=cwd).rstrip())).resolve()


def check_path(path):
    if path.resolve() != path:
        raise ValueError(f"Chemin redirigé : {path}")


def check_worktree():
    check_path(WORKTREE)
    if not (WORKTREE / ".git").is_file():
        raise ValueError("Ouvrir d’abord le worktree avec la commande ouvrir.")
    if git_path("rev-parse", "--show-toplevel", cwd=WORKTREE) != WORKTREE or git_path(
        "rev-parse", "--path-format=absolute", "--git-common-dir", cwd=WORKTREE
    ) != ROOT / ".git":
        raise ValueError("Ce dossier n’est pas le worktree d’essai de ce dépôt.")
    if git("branch", "--show-current", cwd=WORKTREE):
        raise ValueError("Le worktree d’essai doit être sur une révision détachée.")


def open_trial(args):
    check_path(WORKTREE)
    base = args.base
    if base or not WORKTREE.exists():
        revision = git("rev-parse", "--verify", "--end-of-options", f"{base or 'HEAD'}^{{commit}}")
        revision = revision.decode().strip()
        if not WORKTREE.exists():
            git("worktree", "add", "--detach", "--", str(WORKTREE), revision)
        else:
            check_worktree()
            if git("rev-parse", "HEAD", cwd=WORKTREE).decode().strip() != revision:
                check_path(RENDERS)
                if git("status", "--porcelain", "--untracked-files=normal", cwd=WORKTREE) or (
                    RENDERS.exists() and any(RENDERS.iterdir())
                ):
                    raise ValueError("Archiver et terminer l’essai en cours avant de changer de base.")
                git("switch", "--detach", revision, cwd=WORKTREE)
    check_worktree()
    check_path(RENDERS)
    RENDERS.mkdir(parents=True, exist_ok=True)
    ignore_marker = RENDERS.parent / ".gdignore"
    if not ignore_marker.exists():
        ignore_marker.touch()
    print(WORKTREE)


def selected_renders(arguments):
    check_path(RENDERS)
    files = {}
    for argument in arguments:
        path = (RENDERS / argument).resolve()
        if not path.is_relative_to(RENDERS) or path.suffix.lower() not in RENDER_EXTENSIONS:
            raise ValueError(f"Choisir un fichier image ou vidéo dans {RENDERS} : {argument}")
        if not path.is_file():
            raise ValueError(f"Rendu introuvable : {argument}")
        files[path.relative_to(RENDERS)] = path
    return files


def make_patch(base, temporary):
    objects = temporary / "objets"
    objects.mkdir()
    env = {
        "GIT_INDEX_FILE": str(temporary / "index"),
        "GIT_OBJECT_DIRECTORY": str(objects),
        "GIT_ALTERNATE_OBJECT_DIRECTORIES": str(ROOT / ".git" / "objects"),
    }
    git("read-tree", base, cwd=WORKTREE, env=env)
    git("add", "-A", "--", "godot", cwd=WORKTREE, env=env)
    diff = ("diff", "--cached", "--binary", "--full-index", "--no-ext-diff",
            "--no-textconv", "--no-renames", base, "--", "godot")
    patch = git(*diff, cwd=WORKTREE, env=env)
    if patch:
        git("read-tree", base, cwd=WORKTREE, env=env)
        git("apply", "--cached", "--whitespace=nowarn", "-", cwd=WORKTREE, env=env, data=patch)
        if git(*diff, cwd=WORKTREE, env=env) != patch:
            raise ValueError("Le patch n’a pas pu être vérifié contre sa révision de départ.")
    return patch


def archive_trial(args):
    check_worktree()
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", args.nom):
        raise ValueError("Utiliser des minuscules, des chiffres et des tirets pour nommer l’essai.")
    if git("status", "--porcelain", "--untracked-files=normal", "--", ".", ":(exclude)godot",
           cwd=WORKTREE):
        raise ValueError("Le worktree contient des changements hors de godot/.")
    if args.terminer and git("diff", "--cached", "--name-only", cwd=WORKTREE):
        raise ValueError("Retirer les changements de l’index avant de terminer l’essai.")
    renders = selected_renders(args.rendu)
    base = git("rev-parse", "HEAD", cwd=WORKTREE).decode().strip()
    check_path(ARCHIVES)
    ARCHIVES.mkdir(parents=True, exist_ok=True)
    destination = ARCHIVES / args.nom
    if destination.exists():
        raise ValueError(f"Une archive porte déjà ce nom : {destination}")
    with tempfile.TemporaryDirectory(prefix=".essai-", dir=ARCHIVES) as directory:
        temporary = Path(directory)
        patch = make_patch(base, temporary)
        if not patch and not renders:
            raise ValueError("Aucune modification Godot ni rendu sélectionné.")
        if args.terminer and patch:
            git("apply", "--reverse", "--check", "--whitespace=nowarn", "-", cwd=WORKTREE, data=patch)
        # Sur Windows, le dossier temporaire Git a des permissions privées.
        # Préparer l’archive à côté pour hériter des permissions de reports/.
        archive = ARCHIVES / f"{temporary.name}-archive"
        archive.mkdir()
        try:
            (archive / "base.txt").write_text(base + "\n", encoding="utf-8")
            if patch:
                (archive / "essai.patch").write_bytes(patch)
            for relative, source in renders.items():
                target = archive / "rendus" / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, target)
            archive.rename(destination)
        finally:
            if archive.exists():
                shutil.rmtree(archive)
    print(destination, flush=True)

    if args.terminer:
        if patch:
            saved_patch = (destination / "essai.patch").read_bytes()
            git("apply", "--reverse", "--whitespace=nowarn", "-", cwd=WORKTREE, data=saved_patch)
        if git("status", "--porcelain", "--untracked-files=normal", cwd=WORKTREE):
            raise ValueError("L’archive est créée. Le worktree contient encore des modifications.")
        check_path(RENDERS)
        if RENDERS.exists():
            shutil.rmtree(RENDERS)
        RENDERS.mkdir(parents=True, exist_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True)
    command = commands.add_parser("ouvrir", help="Créer ou retrouver la copie d’essai.")
    command.add_argument("--base", help="Révision Git à utiliser pour l’essai.")
    command.set_defaults(run=open_trial)
    command = commands.add_parser("archiver", help="Garder le patch et les rendus sélectionnés.")
    command.add_argument("nom")
    command.add_argument("--rendu", action="append", default=[], help="Fichier relatif à godot/build/essais.")
    command.add_argument("--terminer", action="store_true", help="Après archivage, vider l’essai en cours.")
    command.set_defaults(run=archive_trial)
    args = parser.parse_args()
    try:
        if git_path("rev-parse", "--absolute-git-dir") != ROOT / ".git":
            raise ValueError("Lancer le script depuis le dépôt principal.")
        args.run(args)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
