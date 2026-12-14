"""Offline publisher regressions; no credentials, network, or actual R2 writes."""
import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('sync', ROOT / 'scripts/sync-bulletins.py')
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


def snapshot():
    tables = {table: {'EB3' if table.startswith('employment') else 'F1': {'CN': '2022-01-01', 'ROW': 'C'}}
              for table in ('employment_a', 'employment_b', 'family_a', 'family_b')}
    return {'snapshot': '2026-12-01', 'latest': '2026-12', 'months': {'2026-12': tables},
            'uscisCharts': {'2026-12': {'employment': 'dates_for_filing'}},
            'historyMetadata': {'schemaVersion': 1, 'months': {'2026-12': {
                'uscis': {'publishedOn': '2026-11-27', 'sourceURL': 'https://www.uscis.gov/filing-charts/december-2026',
                          'sourceSHA256': 'a' * 64, 'charts': {'employment': 'dates_for_filing'}}}}}}


class Store:
    def __init__(self):
        self.objects = {'v1/manifest.json': b'old manifest'}
        self.writes = []

    def get(self, key):
        return self.objects[key]

    def put(self, key, payload, cache):
        self.writes.append(key)
        self.objects[key] = payload


class PublisherChecks(unittest.TestCase):
    def test_noop_ignores_download_day(self):
        current = snapshot()
        incoming = copy.deepcopy(current)
        incoming['snapshot'] = '2026-12-02'
        self.assertEqual(sync.content(current), sync.content(sync.merge(current, incoming)))

    def test_new_month_keeps_verified_dates_and_rules(self):
        current = snapshot()
        incoming = copy.deepcopy(current)
        incoming.pop('historyMetadata')
        incoming['months']['2027-01'] = copy.deepcopy(incoming['months']['2026-12'])
        incoming['latest'] = '2027-01'
        incoming['uscisCharts']['2026-12']['employment'] = 'final_action'
        value = sync.merge(current, incoming)
        self.assertEqual(value['latest'], '2027-01')
        self.assertEqual(value['historyMetadata']['months']['2026-12']['uscis']['publishedOn'], '2026-11-27')
        self.assertEqual(value['uscisCharts']['2026-12']['employment'], 'dates_for_filing')
        self.assertEqual(value['historyMetadata']['months']['2027-01'], {})

    def test_shrunken_or_partial_input_rejected(self):
        for mutate in [lambda v: v['months'].clear(), lambda v: v['months']['2026-12'].pop('family_b'),
                       lambda v: v['months']['2026-12']['employment_a']['EB3'].pop('CN')]:
            incoming = snapshot()
            mutate(incoming)
            with self.assertRaises(ValueError):
                sync.validate_update(snapshot(), incoming)

    def test_manifest_is_last_and_roundtrips(self):
        store = Store()
        with tempfile.TemporaryDirectory() as folder:
            sync.publish(store, snapshot(), Path(folder), store.get)
        self.assertEqual(store.writes[-1], 'v1/manifest.json')
        self.assertEqual(sync.load_current(store), {k: snapshot()[k] for k in snapshot()})

    def test_bad_public_read_preserves_old_manifest(self):
        store = Store()
        with tempfile.TemporaryDirectory() as folder, self.assertRaises(ValueError):
            sync.publish(store, snapshot(), Path(folder), lambda _: b'corrupt')
        self.assertEqual(store.get('v1/manifest.json'), b'old manifest')
        self.assertNotIn('v1/manifest.json', store.writes)

    def test_corrupt_download_rejected(self):
        store = Store()
        with tempfile.TemporaryDirectory() as folder:
            manifest = sync.publish(store, snapshot(), Path(folder), store.get)
        store.objects[manifest['download']['key']] = b'corrupt'
        with self.assertRaises(ValueError):
            sync.load_current(store)


if __name__ == '__main__':
    unittest.main()
