"""Download the approved public upstream dataset; never uses the design fixture."""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import json
from pathlib import Path
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
BASE = 'https://raw.githubusercontent.com/armanckeser/visa-bulletin-data/main/data/'
spec = importlib.util.spec_from_file_location('exporter', ROOT/'scripts/export-bulletins.py')
exporter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(exporter)

def normalize(rows, charts, day):
    months = {}
    assert 1 <= len(rows) <= 100000
    for row in rows:
        assert row['chart'] in ('final_action', 'dates_for_filing') and row['kind'] in ('employment', 'family')
        if row['status'] == 'date': value = row['date']
        elif row['status'] == 'current': value = 'C'
        elif row['status'] == 'unavailable': value = 'U'
        else: raise ValueError('Unknown upstream status')
        table = row['kind'] + ('_a' if row['chart'] == 'final_action' else '_b')
        countries = months.setdefault(row['bulletin'], {}).setdefault(table, {}).setdefault(row['category'], {})
        assert row['country'] not in countries or countries[row['country']] == value
        countries[row['country']] = value
    value = dict(source='https://github.com/armanckeser/visa-bulletin-data', snapshot=day, latest=max(months), uscisCharts=charts, months=months)
    exporter.validate(value)
    return value

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT/'.build/upstream-bulletins.json')
    args = parser.parse_args()
    bodies = []
    for name in ['visa_bulletin.json', 'uscis_chart.json']:
        request = urllib.request.Request(BASE+name, headers={'Accept':'application/json'})
        with urllib.request.urlopen(request, timeout=60) as response:
            assert response.status == 200 and response.url == BASE+name
            body = response.read(20000001)
            assert len(body) <= 20000000
            bodies.append(body)
    value = normalize(json.loads(bodies[0]), json.loads(bodies[1]), datetime.now(timezone.utc).date().isoformat())
    value['upstreamHashes'] = [hashlib.sha256(body).hexdigest() for body in bodies]
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(exporter.canonical(value))
    print(f"Downloaded and validated {len(value['months'])} months through {value['latest']} to {args.output}")
    print('No R2 upload performed. Upstream content has not been independently checked against every official cell.')

if __name__ == '__main__':
    main()
