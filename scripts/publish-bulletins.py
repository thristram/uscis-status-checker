"""Publish a reviewed local snapshot to R2 via Wrangler (shards first, manifest last)."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import importlib.util
import json
import subprocess
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('exporter', ROOT / 'scripts/export-bulletins.py')
exporter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(exporter)


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'Accept': 'application/json', 'User-Agent': 'USCIS-Bulletin-Publisher/1.0'}), timeout=30) as response:
        return response.read(2_000_001)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bucket', default='uscis-status-checker')
    parser.add_argument('--public-url', default='https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev')
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--publish', action='store_true', help='Without this flag, only prepare and validate files.')
    args = parser.parse_args()
    if not args.public_url.startswith('https://'):
        parser.error('Public URL must use HTTPS')
    output = ROOT / '.build/bulletin-public'
    manifest = exporter.export(args.source, output)
    print(f"Prepared {len(manifest['months'])} public month shards for {args.bucket}; release {manifest['release']}", flush=True)
    if not args.publish:
        print('No remote writes. Add --publish after reviewing the snapshot.')
        return
    base = args.public_url.rstrip('/')
    try:
        if get(base + '/v1/manifest.json') == (output / 'v1/manifest.json').read_bytes():
            print('This exact manifest is already public; no writes needed.')
            return
    except urllib.error.HTTPError as error:
        if error.code != 404:
            raise
    def upload(key, cache):
        result = subprocess.run(['npx', '--yes', 'wrangler@4', 'r2', 'object', 'put', args.bucket + '/' + key,
                        '--file', str(output / key), '--content-type', 'application/json',
                        '--cache-control', cache, '--remote'], capture_output=True, text=True)
        if result.returncode: raise RuntimeError('Upload failed for '+key+'\n'+result.stdout+'\n'+result.stderr)
    # A failed shard write/read stops publication; the old manifest remains valid.
    entries = list(sorted(manifest['months'].items()))
    if manifest.get('historyMetadata'): entries.append(('history metadata', manifest['historyMetadata']))
    if manifest.get('download'): entries.append(('complete snapshot', manifest['download']))
    def publish_entry(item):
        month, entry = item
        upload(entry['key'], 'public, max-age=31536000, immutable')
        payload = get(base + '/' + entry['key'])
        if len(payload) != entry['bytes'] or exporter.sha(payload) != entry['sha256']:
            raise RuntimeError(f'Public shard verification failed for {month}; manifest not changed')
        print('Verified ' + month, flush=True)
    # Immutable keys are independent; the shared manifest is committed sequentially last.
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(publish_entry, entries))
    upload('v1/manifest.json', 'public, max-age=300')
    # An existing CDN cache can take up to its TTL to expose the new manifest.
    if get(base + '/v1/manifest.json') != (output / 'v1/manifest.json').read_bytes():
        raise RuntimeError('Manifest uploaded but public read is stale or different; check again after its 5-minute TTL')
    print('Published and verified public manifest. This does not install a daily scheduler.')


if __name__ == '__main__':
    main()
