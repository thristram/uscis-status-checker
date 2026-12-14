"""Package changed source files relative to a read-only primary checkout."""
import argparse
import hashlib
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--primary', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise SystemExit('Output already exists; choose a fresh directory')
    tracked = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
    new = subprocess.check_output(['git', 'ls-files', '--others', '--exclude-standard', '-z'], cwd=ROOT).decode().split('\0')
    entries = []
    for relative in sorted(set(tracked + new + ['apps/ios/USCISTracker/Features/Views.swift']) - {''}):
        source = ROOT / relative
        if source.is_symlink():
            continue
        before, after = digest(args.primary / relative), digest(source)
        if before == after:
            continue
        if after is not None:
            target = args.output / 'files' / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
        entries.append(dict(path=relative, before=before, after=after))
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / 'update.json').write_text(json.dumps(dict(files=entries), indent=2))
    shutil.copy2(ROOT / 'scripts/apply-prepared-update.py', args.output / 'apply.py')
    (args.output / 'README.md').write_text('''# USCIS native UI / cloud update

Apply the checked files with automatic backups and build the native app:

```sh
python3 apply.py --build
```

The default target is `/Users/thristram/Developer/uscis-status-checker`.
`--check` performs a read-only preflight. A conflicting local edit stops the update before any file write. Already-applied files are skipped. Existing files are backed up under `.uscis-update-backups/` in the project. This does not delete the retired checkout or overwrite its Git metadata.

After application, read `docs/CASE-PARSING-AND-UI.md` for the native case parser/UI and automatic official-login flow. No cloud upload or scheduled job is performed by this installer.
''')
    print(f'Packaged {len(entries)} changed files at {args.output}')


if __name__ == '__main__':
    main()
