"""Produce immutable public month shards and a manifest. Never reads case/auth data."""
import argparse
import hashlib
import json
import re
from datetime import date
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]

def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False).encode()

def sha(value):
    return hashlib.sha256(value).hexdigest()

def validate(snapshot):
    date.fromisoformat(snapshot['snapshot'])
    months = snapshot['months']
    assert 1 <= len(months) <= 600 and snapshot['latest'] == max(months)
    for month, charts in months.items():
        assert len(month) == 7 and date.fromisoformat(month + '-01')
        assert charts and set(charts) <= {'employment_a', 'employment_b', 'family_a', 'family_b'}
        for categories in charts.values():
            assert categories
            for countries in categories.values():
                assert countries and set(countries) <= {'CN', 'IN', 'MX', 'PH', 'ROW', 'SV_GT_HN', 'VN'}
                for cutoff in countries.values():
                    assert cutoff in ('C', 'U') or date.fromisoformat(cutoff).isoformat() == cutoff
    for month, charts in snapshot['uscisCharts'].items():
        assert len(month) == 7 and date.fromisoformat(month + '-01')
        assert set(charts) <= {'employment', 'family'}
        assert all(v in ('final_action', 'dates_for_filing') for v in charts.values())
    for month, published in snapshot.get('publicationDates', {}).items():
        assert month in months and date.fromisoformat(published).isoformat() == published
    for month, kinds in snapshot.get('uscisChartExceptions', {}).items():
        assert month in months and set(kinds)<= {'family','employment'}
        for categories in kinds.values():
            for category, countries in categories.items():
                assert re.fullmatch('[A-Z0-9_]{1,80}',category)
                assert all(c in ('CN','IN','MX','PH','ROW','SV_GT_HN','VN') and v in ('final_action','dates_for_filing') for c,v in countries.items())
    if metadata := snapshot.get('historyMetadata'):
        assert metadata['schemaVersion'] == 1 and set(metadata['months']) == set(months)
        for month, entry in metadata['months'].items():
            for field in ['officialPublishedOn', 'officialDocumentDate']:
                if entry.get(field): assert date.fromisoformat(entry[field]).isoformat() == entry[field]
            if rule := entry.get('uscis'):
                assert rule['charts'] == snapshot['uscisCharts'][month]
                assert rule.get('categoryOverrides',{}) == snapshot.get('uscisChartExceptions',{}).get(month,{})
                assert urlparse(rule['sourceURL']).scheme == 'https' and urlparse(rule['sourceURL']).hostname == 'www.uscis.gov'
                assert re.fullmatch('[a-f0-9]{64}', rule['sourceSHA256'])
                if rule.get('publishedOn'): assert date.fromisoformat(rule['publishedOn']).isoformat() == rule['publishedOn']
            if notice := entry.get('bulletinAnnouncement'):
                assert date.fromisoformat(notice['date']).isoformat() == notice['date']
                assert urlparse(notice['sourceURL']).scheme == 'https' and urlparse(notice['sourceURL']).hostname == 'www.aila.org'

def export(source, output):
    snapshot = json.loads(source.read_bytes())
    validate(snapshot)
    # Only the public data contract contributes to the release ID.
    public = {k: snapshot[k] for k in ('snapshot', 'latest', 'uscisCharts', 'months')}
    if snapshot.get('publicationDates'):
        public['publicationDates'] = snapshot['publicationDates']
    if snapshot.get('historyMetadata'):
        public['historyMetadata'] = snapshot['historyMetadata']
    if snapshot.get('uscisChartExceptions'):
        public['uscisChartExceptions'] = snapshot['uscisChartExceptions']
    release = sha(canonical(public))
    manifest = {k: snapshot[k] for k in ('snapshot', 'latest', 'uscisCharts')}
    if snapshot.get('publicationDates'):
        manifest['publicationDates'] = snapshot['publicationDates']
    if snapshot.get('uscisChartExceptions'):
        manifest['uscisChartExceptions'] = snapshot['uscisChartExceptions']
    manifest.update(schemaVersion=1, release=release, months={})
    for month, value in sorted(snapshot['months'].items()):
        payload = canonical(value)
        key = f'v1/releases/{release}/months/{month}.json'
        target = output / key
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(payload)
        manifest['months'][month] = dict(key=key, sha256=sha(payload), bytes=len(payload))
    if snapshot.get('historyMetadata'):
        payload = canonical(snapshot['historyMetadata'])
        key = f'v1/releases/{release}/history-metadata.json'
        target = output / key; target.parent.mkdir(parents=True, exist_ok=True); target.write_bytes(payload)
        manifest['historyMetadata'] = dict(key=key, sha256=sha(payload), bytes=len(payload))
        payload = canonical(public)
        key = f'v1/releases/{release}/snapshot.json'
        target = output / key; target.write_bytes(payload)
        manifest['download'] = dict(key=key, sha256=sha(payload), bytes=len(payload))
    target = output / 'v1/manifest.json'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(canonical(manifest))
    return manifest

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=ROOT / '.build/bulletin-public')
    args = parser.parse_args()
    result = export(args.source, args.output)
    print(f"Exported {len(result['months'])} months; release {result['release']}")
    print(args.output / 'v1/manifest.json')
