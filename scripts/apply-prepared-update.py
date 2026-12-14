"""Apply a reviewed USCIS update bundle with conflict checks and backups."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
from datetime import datetime, timezone
from pathlib import Path


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, default=Path('/Users/thristram/Developer/uscis-status-checker'))
    parser.add_argument('--bundle', type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument('--check', action='store_true', help='Validate without writing')
    parser.add_argument('--build', action='store_true', help='Run native checks and simulator build after applying')
    args = parser.parse_args()
    project = args.project.resolve()
    if not (project / 'apps/ios').is_dir():
        parser.error('Project must contain apps/ios; no files were changed')
    manifest = json.loads((args.bundle / 'update.json').read_text())
    changes = []
    conflicts = []
    for entry in manifest['files']:
        relative = Path(entry['path'])
        if relative.is_absolute() or '..' in relative.parts:
            raise RuntimeError('Unsafe update path')
        source = args.bundle / 'files' / relative
        destination = project / relative
        if not destination.resolve().is_relative_to(project) or destination.is_symlink():
            raise RuntimeError('Update target must stay inside the project: ' + str(relative))
        if entry['after'] is not None and digest(source) != entry['after']:
            raise RuntimeError('Update payload is damaged: ' + str(relative))
        actual = digest(destination)
        if destination.exists() and not destination.is_file():
            conflicts.append(str(relative))
        elif actual == entry['after']:
            continue  # Idempotent reruns preserve already-applied files.
        elif actual != entry['before']:
            conflicts.append(str(relative))
        else:
            changes.append(entry)
    if conflicts:
        raise SystemExit('Project files changed since this update was prepared. No writes performed:\n' + '\n'.join(conflicts))
    print(f'Validated {len(manifest["files"])} files; {len(changes)} need updating.', flush=True)
    if args.check:
        return
    if changes:
        backup = project / '.uscis-update-backups' / datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        backup.mkdir(parents=True)
        # Back up every existing destination before writing any payload file.
        for entry in changes:
            relative = Path(entry['path'])
            destination = project / relative
            if destination.exists():
                saved = backup / relative
                saved.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(destination, saved)
        (backup / 'update.json').write_text(json.dumps({'files': changes}, indent=2))
        print('Backup ready: ' + str(backup), flush=True)
        for entry in changes:
            relative = Path(entry['path'])
            destination = project / relative
            if entry['after'] is None:
                destination.unlink()
                continue
            destination.parent.mkdir(parents=True, exist_ok=True)
            temporary = destination.with_name('.uscis-update-' + destination.name)
            shutil.copy2(args.bundle / 'files' / relative, temporary)
            os.replace(temporary, destination)
        print('Applied update. Original files backed up at ' + str(backup), flush=True)
    if args.build:
        subprocess.run(['sh', 'scripts/check-ios.sh'], cwd=project, check=True)
        subprocess.run(['node', 'scripts/check-portal-scripts.mjs'], cwd=project, check=True)
        subprocess.run(['sh', 'scripts/check-bulletin-sync.sh'], cwd=project, check=True)
        log = Path('/tmp/uscis-build-user.log')
        print('Building iOS; log: ' + str(log), flush=True)
        with log.open('w') as output:
            result = subprocess.run(['sh', 'scripts/build-ios.sh'], cwd=project, stdout=output, stderr=subprocess.STDOUT)
        if result.returncode:
            print('\n'.join(log.read_text().splitlines()[-40:]))
            raise SystemExit('Build did not pass; full log: ' + str(log))
        print('BUILD SUCCEEDED. Open apps/ios/USCISTracker.xcodeproj to run and review the UI.')


if __name__ == '__main__':
    main()
