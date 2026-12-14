"""Offline checks for historical source interpretation and publication semantics."""
import importlib.util
from pathlib import Path
import tempfile
import json

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('history',ROOT/'scripts/enrich-bulletin-history.py')
history=importlib.util.module_from_spec(spec);spec.loader.exec_module(history)
html='''<h1>When to File: January 2020</h1>
<p>Dates for Filing for Family-Sponsored Adjustment of Status Applications:</p>
<p>Dates for Filing for Employment-Based Adjustment of Status Applications:</p>
<table><tr><th>Employment-Based</th><th>All Chargeability Areas Except Those Listed</th><th>CHINA-mainland born</th><th>INDIA</th></tr>
<tr><td>3rd</td><td>Use Final Action Dates Chart above</td><td>01MAR17</td><td>01FEB10</td></tr></table>'''
charts,exceptions=history.parse_charts(html,'2020-01',{'employment_b':{'EB3':{'CN':'2017-03-01','IN':'2010-02-01'}}})
assert charts=={'family':'dates_for_filing','employment':'dates_for_filing'}
assert exceptions=={'employment':{'EB3':{'ROW':'final_action'}}}
try:history.parse_charts(html,'2020-02');raise RuntimeError('Wrong month accepted')
except ValueError:pass
assert history.published_meta('<meta content="2026-11-27" property="article:published_time">')=='2026-11-27'
assert history.published_meta('<meta property="article:modified_time" content="2026-11-27">') is None
links=history.month_links('<a href="https://edit.uscis.gov/public-path">January 2026</a><a href="https://other.example/a">February 2026</a>')
assert links=={'2026-01':'https://www.uscis.gov/public-path'}
assert history.cutoff('31FEB26') is None
snapshot={'snapshot':'2026-12-04','latest':'2020-01','months':{'2020-01':{'employment_b':{'EB3':{'CN':'2017-03-01'}}}},'uscisCharts':{'2020-01':charts},'uscisChartExceptions':{'2020-01':exceptions}}
metadata={'schemaVersion':1,'months':{'2020-01':{'officialPublishedOn':None,'officialDocumentDate':None,'uscis':{'charts':charts,'categoryOverrides':exceptions,'sourceURL':'https://www.uscis.gov/public-path','sourceSHA256':'a'*64,'publishedOn':'2019-12-20'},'bulletinAnnouncement':None}}}
snapshot['historyMetadata']=metadata
with tempfile.TemporaryDirectory() as d:
 p=Path(d)/'source.json';p.write_text(json.dumps(snapshot))
 manifest=history.exporter.export(p,Path(d)/'out')
 assert manifest['uscisChartExceptions']==snapshot['uscisChartExceptions']
 entry=manifest['historyMetadata'];body=(Path(d)/'out'/entry['key']).read_bytes()
 assert history.exporter.sha(body)==entry['sha256'] and len(body)==entry['bytes']
 assert json.loads(body)==metadata and 'publicationDates' not in manifest
print('PASS historical mixed-country rules, title validation, source dates, canonical links, metadata export and hashes')
