"""Sync approved GitHub public data to R2. Validate all objects; commit manifest last."""
import argparse
import copy
from datetime import datetime, timezone
import importlib.util
import json
import os
from pathlib import Path
import re
import tempfile
import urllib.request

ROOT = Path(__file__).resolve().parents[1]


def module(name, filename):
    spec = importlib.util.spec_from_file_location(name, ROOT / 'scripts' / filename)
    value = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(value)
    return value


exporter = module('bulletin_exporter', 'export-bulletins.py')
upstream = module('bulletin_upstream', 'fetch-upstream-bulletins.py')


def merge(current, incoming):
    """Retain imported official date evidence/exceptions; never fabricate new dates."""
    exporter.validate(current)
    exporter.validate(incoming)
    result = copy.deepcopy(current)
    result['months'].update(incoming['months'])
    for month, rules in incoming['uscisCharts'].items():
        result['uscisCharts'].setdefault(month, {}).update(rules)
    if 'historyMetadata' in result:
        for month in result['months']:
            evidence = result['historyMetadata']['months'].setdefault(month, {})
            # Existing curated official rules outrank a less specific upstream default.
            if evidence.get('uscis'):
                result['uscisCharts'][month] = copy.deepcopy(evidence['uscis']['charts'])
    result['latest'] = max(result['months'])
    result['snapshot'] = incoming['snapshot']
    exporter.validate(result)
    return result


def content(value):
    # Download/check dates and source hashes alone must not republish all history.
    return {k: value.get(k) for k in ('latest', 'months', 'uscisCharts', 'publicationDates', 'uscisChartExceptions', 'historyMetadata')}


def validate_update(current, incoming):
    if not set(current['months']).issubset(incoming['months']):
        raise ValueError('Upstream history shrank; refusing automatic publication')
    for month, charts in incoming['months'].items():
        if set(charts) != {'employment_a', 'employment_b', 'family_a', 'family_b'}:
            raise ValueError('Incomplete upstream month: ' + month)
    for month, charts in current['months'].items():
        for chart, categories in charts.items():
            for category, countries in categories.items():
                if not set(countries).issubset(incoming['months'][month].get(chart, {}).get(category, {})):
                    raise ValueError('Upstream cells disappeared; refusing automatic publication')


def checked_entry(entry, release):
    key = entry['key']
    if not re.fullmatch(r'[a-f0-9]{64}', release) or not re.fullmatch(r'v1/releases/' + release + r'/(?:months/\d{4}-\d{2}|history-metadata|snapshot)\.json', key):
        raise ValueError('Invalid R2 object key')
    if not 2 <= entry['bytes'] <= 20_000_000 or not re.fullmatch(r'[a-f0-9]{64}', entry['sha256']):
        raise ValueError('Invalid R2 object metadata')
    return key


def verified_object(store, entry, release):
    data = store.get(checked_entry(entry, release))
    if len(data) != entry['bytes'] or exporter.sha(data) != entry['sha256']:
        raise ValueError('R2 object integrity check failed')
    return json.loads(data)


def load_current(store):
    manifest = json.loads(store.get('v1/manifest.json'))
    if manifest.get('schemaVersion') != 1:
        raise ValueError('Unsupported manifest')
    release = manifest['release']
    if manifest.get('download'):
        result = verified_object(store, manifest['download'], release)
        if result['latest'] != manifest['latest'] or set(result['months']) != set(manifest['months']):
            raise ValueError('Manifest and snapshot disagree')
    else:
        result = {k: manifest[k] for k in ('snapshot', 'latest', 'uscisCharts')}
        result['months'] = {month: verified_object(store, entry, release) for month, entry in manifest['months'].items()}
        for field in ('publicationDates', 'uscisChartExceptions'):
            if manifest.get(field):
                result[field] = manifest[field]
        if manifest.get('historyMetadata'):
            result['historyMetadata'] = verified_object(store, manifest['historyMetadata'], release)
    exporter.validate(result)
    return result


def publish(store, snapshot, output, public_read):
    source = output / 'source.json'
    source.write_bytes(exporter.canonical(snapshot))
    manifest = exporter.export(source, output)
    entries = list(manifest['months'].values())
    entries += [manifest[k] for k in ('historyMetadata', 'download') if manifest.get(k)]
    for entry in entries:
        key = checked_entry(entry, manifest['release'])
        payload = (output / key).read_bytes()
        store.put(key, payload, 'public, max-age=31536000, immutable')
        # Check actual delivery to the native app before moving the release pointer.
        public_payload = public_read(key)
        if len(public_payload) != entry['bytes'] or exporter.sha(public_payload) != entry['sha256']:
            raise ValueError('Public object verification failed; previous manifest retained')
    payload = (output / 'v1/manifest.json').read_bytes()
    store.put('v1/manifest.json', payload, 'public, max-age=300')
    if store.get('v1/manifest.json') != payload:
        raise ValueError('R2 manifest verification failed')
    print('Published release ' + manifest['release'] + '; public manifest cache may take up to 5 minutes to refresh.')
    return manifest


class R2:
    def __init__(self, bucket):
        import boto3
        from botocore.config import Config
        required = ('R2_ACCOUNT_ID', 'R2_ACCESS_KEY_ID', 'R2_SECRET_ACCESS_KEY')
        if any(not os.environ.get(k) for k in required):
            raise ValueError('Configure R2_ACCOUNT_ID, R2_ACCESS_KEY_ID and R2_SECRET_ACCESS_KEY secrets')
        if not re.fullmatch(r'[a-fA-F0-9]{32}', os.environ['R2_ACCOUNT_ID']):
            raise ValueError('Invalid R2_ACCOUNT_ID')
        self.bucket = bucket
        self.client = boto3.client('s3', endpoint_url='https://' + os.environ['R2_ACCOUNT_ID'] + '.r2.cloudflarestorage.com',
                                   aws_access_key_id=os.environ['R2_ACCESS_KEY_ID'], aws_secret_access_key=os.environ['R2_SECRET_ACCESS_KEY'],
                                   region_name='auto', config=Config(connect_timeout=10, read_timeout=30, retries={'max_attempts': 3}))

    def get(self, key):
        stream = self.client.get_object(Bucket=self.bucket, Key=key)['Body']
        try:
            value = stream.read(20_000_001)
            if len(value) > 20_000_000:
                raise ValueError('R2 object too large')
            return value
        finally:
            stream.close()

    def put(self, key, payload, cache):
        self.client.put_object(Bucket=self.bucket, Key=key, Body=payload, ContentType='application/json', CacheControl=cache)


def download(url):
    request = urllib.request.Request(url, headers={'Accept': 'application/json', 'User-Agent': 'USCIS-Public-Bulletin-Sync/1.0'})
    with urllib.request.urlopen(request, timeout=60) as response:
        if response.status != 200 or response.url != url:
            raise ValueError('Unexpected upstream/public response')
        value = response.read(20_000_001)
        if len(value) > 20_000_000:
            raise ValueError('Public response too large')
        return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bucket', default='uscis-status-checker')
    parser.add_argument('--public-url', default='https://pub-5d9874c5e6e04631bca5e28e46013887.r2.dev')
    parser.add_argument('--publish', action='store_true')
    args = parser.parse_args()
    if not args.public_url.startswith('https://'):
        parser.error('Public URL must use HTTPS')
    store = R2(args.bucket)
    current = load_current(store)  # Fail closed: never replace an unreadable history import.
    rows = json.loads(download(upstream.BASE + 'visa_bulletin.json'))
    charts = json.loads(download(upstream.BASE + 'uscis_chart.json'))
    incoming = upstream.normalize(rows, charts, datetime.now(timezone.utc).date().isoformat())
    validate_update(current, incoming)
    result = merge(current, incoming)
    if content(result) == content(current):
        print('No public-data changes; zero R2 writes.')
        return
    print('Validated ' + str(len(result['months'])) + ' months through ' + result['latest'])
    if not args.publish:
        print('Dry run; no R2 writes. Use --publish to publish.')
        return
    with tempfile.TemporaryDirectory(prefix='uscis-bulletin-sync-') as folder:
        publish(store, result, Path(folder), lambda key: download(args.public_url.rstrip('/') + '/' + key))


if __name__ == '__main__':
    main()
