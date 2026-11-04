#!/usr/bin/env python3
"""Build a Godot Project Manager compatible ZIP with explicit directories."""
import argparse
from pathlib import Path
import stat
import zipfile

EXCLUDED = {'.git', '.godot', 'builds', '__pycache__'}


def package_project(root: Path, output: Path) -> None:
    root = root.resolve()
    output = output.resolve()
    if not (root / 'project.godot').is_file():
        raise ValueError('Source directory must contain project.godot')
    output.parent.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in root.rglob('*') if p.is_file()
                   and p.resolve() != output
                   and not EXCLUDED.intersection(p.relative_to(root).parts))
    directories = {parent for p in files for parent in p.relative_to(root).parents
                   if parent != Path('.')}
    with zipfile.ZipFile(output, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        # Godot's project installer needs directory entries before their files.
        # Keep project.godot at ZIP root so no prefix removal is necessary.
        for directory in sorted(directories, key=lambda p: (len(p.parts), str(p))):
            entry = zipfile.ZipInfo(directory.as_posix() + '/')
            entry.create_system = 3
            entry.external_attr = ((stat.S_IFDIR | 0o755) << 16) | 0x10
            archive.writestr(entry, b'')
        for path in files:
            entry = zipfile.ZipInfo(path.relative_to(root).as_posix())
            entry.create_system = 3
            entry.external_attr = (stat.S_IFREG | 0o644) << 16
            entry.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(entry, path.read_bytes())
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None:
            raise RuntimeError('ZIP integrity check failed')
    print(f'{output}: {len(files)} files, {len(directories)} directories, {output.stat().st_size} bytes')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    package_project(Path(__file__).resolve().parents[1], args.output)
