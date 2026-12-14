"""Collect public historical USCIS chart choices and date evidence without inventing release dates.

Follows month links observed on the official USCIS index. DOS document dates and
AILA announcement dates are distinct from a confirmed first-publication date.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timezone
import hashlib
from html import unescape
from html.parser import HTMLParser
import importlib.util
import io
import json
from pathlib import Path
import re
import time
from urllib.parse import urljoin, urlparse, urlunparse
import urllib.error
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]
INDEX = 'https://www.uscis.gov/green-card/green-card-processes-and-procedures/visa-availability-priority-dates/adjustment-of-status-filing-charts-from-the-visa-bulletin'
MONTHS = 'january february march april may june july august september october november december'.split()
CACHE = ROOT / '.build/research/history'
spec = importlib.util.spec_from_file_location('bulletin_exporter', ROOT / 'scripts/export-bulletins.py')
exporter = importlib.util.module_from_spec(spec); spec.loader.exec_module(exporter)

def clean(s):
    return ' '.join(unescape(re.sub(r'<[^>]+>', ' ', s)).split())

class Links(HTMLParser):
    def __init__(self):
        super().__init__(); self.href = None; self.label = []; self.links = []
    def handle_starttag(self, tag, attrs):
        if tag == 'a': self.href = dict(attrs).get('href'); self.label = []
    def handle_data(self, data):
        if self.href: self.label.append(data)
    def handle_endtag(self, tag):
        if tag == 'a' and self.href:
            self.links.append((self.href, ' '.join(' '.join(self.label).split()))); self.href = None

def month_links(html):
    parser = Links(); parser.feed(html); result = {}
    for href, label in parser.links:
        match = re.search(r'\b(' + '|'.join(MONTHS) + r') (20\d{2})\b', label, re.I)
        url = urljoin(INDEX, href)
        # The public index contains one CMS edit-host link. Read its public path,
        # never the editing service, and still verify the returned month's title.
        if urlparse(url).hostname == 'edit.uscis.gov':
            parsed = urlparse(url); url = urlunparse(parsed._replace(netloc='www.uscis.gov'))
        if match and urlparse(url).scheme == 'https' and urlparse(url).hostname == 'www.uscis.gov':
            result[match[2] + '-%02d' % (MONTHS.index(match[1].lower()) + 1)] = url
    return result

def published_meta(html):
    for tag in re.findall(r'<meta\b[^>]*>', html, re.I):
        attrs = dict((k.lower(), unescape(v)) for k, _, v in re.findall(r'([\w:.-]+)\s*=\s*([\"\'])(.*?)\2', tag))
        if attrs.get('property', attrs.get('name')) == 'article:published_time':
            value = attrs.get('content', '')[:10]
            try: return date.fromisoformat(value).isoformat()
            except ValueError: pass
    return None

def cutoff(raw):
    raw = re.sub(r'[^A-Z0-9]', '', raw.upper())
    if raw in ['C','U']: return raw
    match = re.fullmatch(r'(\d{2})([A-Z]{3})(\d{2})', raw)
    if not match: return None
    try:
        year = int(match[3]); year += 2000 if year < 50 else 1900
        return date(year, [m[:3].upper() for m in MONTHS].index(match[2])+1, int(match[1])).isoformat()
    except ValueError: return None

def category(raw, kind):
    raw = re.sub('[^a-z0-9]', '', raw.lower())
    if kind=='family': return raw.upper() if raw in ['f1','f2a','f2b','f3','f4'] else None
    if 'otherworker' in raw: return 'EW'
    if 'religious' in raw: return 'EB4_RW'
    for number in ['1','2','3','4']:
        if raw.startswith(number): return 'EB'+number
    for marker,code in [('rural','EB5_RURAL'),('highunemployment','EB5_HIGH_UNEMPLOYMENT'),('infrastructure','EB5_INFRASTRUCTURE'),('unreserved','EB5_UNRESERVED'),('nonregional','EB5_NON_REGIONAL_CENTER'),('regionalcenter','EB5_REGIONAL_CENTER'),('targetedemployment','EB5_TEA_REGIONAL_PILOT')]:
        if raw.startswith('5') and marker in raw: return code
    return None

def parse_charts(html, month, dos=None):
    title = ' '.join(clean(x) for x in re.findall(r'<h1\b[^>]*>(.*?)</h1>', html, re.I | re.S))
    year, number = month.split('-'); expected = MONTHS[int(number)-1] + ' ' + year
    if expected not in title.lower(): raise ValueError('Page month/title mismatch')
    result = {}
    # Older archived pages use bold paragraphs; newer pages use table captions.
    labels = [value for _, value in re.findall(r'<(caption|h[234]|p)\b[^>]*>(.*?)</\1>', html, re.I | re.S)]
    for label in labels:
        label = clean(label).lower()
        heading = re.fullmatch(r'(?:application )?(dates for filing|final action dates)(?: for)? (family[- ]sponsored|employment[- ]based) adjustment of status(?: applications)?\s*:?',label)
        if heading:
            kind = 'family' if heading[2].startswith('family') else 'employment'
            chart = 'dates_for_filing' if heading[1]=='dates for filing' else 'final_action'
            if kind in result and result[kind] != chart: raise ValueError('Conflicting chart headings')
            result[kind] = chart
    overrides = {}; row_choices = {'family':{},'employment':{}}
    if dos:
        for table_match in re.finditer(r'<table\b[^>]*>(.*?)</table>',html,re.I|re.S):
            table=table_match[1]
            caption=re.findall(r'<caption\b[^>]*>(.*?)</caption>',table,re.I|re.S)
            preceding=re.findall(r'<(?:p|h[234])\b[^>]*>(.*?)</(?:p|h[234])>',html[max(0,table_match.start()-800):table_match.start()],re.I|re.S)
            label=clean(caption[-1] if caption else preceding[-1] if preceding else '').lower()
            declared='final_action' if label.startswith('final action dates') else 'dates_for_filing' if label.startswith('dates for filing') else None
            rows = [[clean(c) for c in re.findall(r'<t[dh]\b[^>]*>(.*?)</t[dh]>',r,re.I|re.S)] for r in re.findall(r'<tr\b[^>]*>(.*?)</tr>',table,re.I|re.S)]
            if not rows or not rows[0]: continue
            header = rows[0]; first = header[0].lower()
            kind = 'family' if 'family' in first else 'employment' if 'employment' in first else None
            if not kind: continue
            countries = []
            for label in header:
                value = re.sub(r'\s+','',label.lower())
                countries.append(next((code for marker,code in [('allchargeability','ROW'),('china','CN'),('india','IN'),('mexico','MX'),('philippines','PH'),('salvador','SV_GT_HN'),('vietnam','VN')] if marker in value),None))
            for cells in rows[1:]:
                if len(cells)!=len(header): continue
                cat = category(cells[0],kind)
                if not cat: continue
                for i,country in enumerate(countries):
                    if i==0 or country is None: continue
                    cell=cells[i].lower(); value=cutoff(cells[i]); choice=None
                    if 'use final action dates' in cell: choice='final_action'
                    elif 'use dates for filing' in cell: choice='dates_for_filing'
                    elif declared and value is not None: choice=declared
                    elif value is not None:
                        choices=[name for suffix,name in [('a','final_action'),('b','dates_for_filing')] if dos.get(kind+'_'+suffix,{}).get(cat,{}).get(country)==value]
                        if len(choices)==1: choice=choices[0]
                    if choice:
                        old=row_choices[kind].setdefault(cat,{}).get(country)
                        if old and old!=choice: raise ValueError('Conflicting category/country chart choices')
                        row_choices[kind][cat][country]=choice
        for kind,rows in row_choices.items():
            if kind not in result and rows:
                # Compact encoding of the selected table: common chart plus explicit
                # category overrides. Mixed historical tables must never be flattened.
                values=[v for countries in rows.values() for v in countries.values()]
                counts={name:values.count(name) for name in set(values)}
                ordered=sorted(counts,key=counts.get,reverse=True)
                if len(ordered)==1 or counts[ordered[0]]>counts[ordered[1]]: result[kind]=ordered[0]
            if kind in result:
                for cat,countries in rows.items():
                    for country,choice in countries.items():
                        if result[kind]!=choice: overrides.setdefault(kind,{}).setdefault(cat,{})[country]=choice
    if set(result) != {'family','employment'}: raise ValueError('Missing definitive chart heading or unambiguous official-table match')
    return result, overrides

def fetch(url):
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / (hashlib.sha256(url.encode()).hexdigest() + '.body')
    if path.exists(): return path.read_bytes()
    time.sleep(.25)
    request = urllib.request.Request(url, headers={'User-Agent':'USCISBulletinDataReview/1.0', 'Accept':'text/html,application/json,application/zip'})
    with urllib.request.urlopen(request, timeout=30) as response:
        if urlparse(response.url).hostname != urlparse(url).hostname: raise ValueError('Cross-origin response')
        body = response.read(25_000_001)
        if len(body) > 25_000_000: raise ValueError('Oversized source')
        if body.lstrip().startswith(b'<') and re.search(b'sorry, you have been blocked|just a moment|access denied', body[:12000], re.I): raise ValueError('Website verification required')
    path.write_bytes(body); return body

def one_chart(item):
    month, url, dos = item
    try:
        body = fetch(url); html = body.decode('utf-8')
        charts,overrides = parse_charts(html,month,dos)
        record={'charts':charts,'tableBOpen':{k:v=='dates_for_filing' for k,v in charts.items()},'categoryOverrides':overrides,'sourceURL':url,'sourceSHA256':hashlib.sha256(body).hexdigest(),'publishedOn':published_meta(html)}
        original=re.search(r'originally published on ('+'|'.join(MONTHS)+r') (\d{1,2}),? (20\d{2})',clean(html),re.I)
        if original: record['dosOriginalPublishedOn']=date(int(original[3]),MONTHS.index(original[1].lower())+1,int(original[2])).isoformat()
        return month, record, None
    except Exception as error: return month, None, str(error)

def aila_announcement(month):
    year, number = month.split('-'); url = 'https://www.aila.org/library/visa-bulletin-for-' + MONTHS[int(number)-1] + '-' + year
    try:
        try: body = fetch(url)
        except urllib.error.HTTPError as error:
            if error.code!=404: raise
            url=url.replace('/visa-bulletin-for-','/visa-bulletin-'); body=fetch(url)
        html = body.decode('utf-8')
        title = clean(' '.join(re.findall(r'<h1\b[^>]*>(.*?)</h1>', html, re.I|re.S))).lower()
        if MONTHS[int(number)-1] + ' ' + year not in title: raise ValueError('Announcement title mismatch')
        # Bound the dated record to the article header, never a related-item date.
        segment = html.split('</h1>',1)[-1].split('AILA Doc.',1)[0]
        match = re.search(r'\b(\d{1,2})/(\d{1,2})/(\d{2})\b', clean(segment))
        if not match: raise ValueError('No dated announcement')
        value = date(2000+int(match[3]), int(match[1]), int(match[2])).isoformat()
        return month, {'date':value,'sourceURL':url,'sourceSHA256':hashlib.sha256(body).hexdigest(),'meaning':'AILA announcement date; bulletin publicly available by this date, not a confirmed DOS first-release date'}, None
    except Exception as error: return month, None, str(error)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source', type=Path, default=ROOT/'.build/upstream-bulletins.json')
    p.add_argument('--metadata', type=Path, default=ROOT/'.build/exports/visa-bulletin-history-metadata.json')
    p.add_argument('--output', type=Path, default=ROOT/'.build/exports/visa-bulletins-complete.json')
    args = p.parse_args()
    snapshot = json.loads(args.source.read_bytes()); exporter.validate(snapshot)
    months = sorted(snapshot['months']); records = {m:{'officialPublishedOn':None,'officialDocumentDate':None,'bulletinAnnouncement':None,'uscis':None} for m in months}
    failures = []
    index = fetch(INDEX).decode(); links = month_links(index)
    missing = set(months)-links.keys()
    print('Observed official USCIS month links:',len(links),'missing:',sorted(missing),flush=True)
    tasks = [(m,links[m],snapshot['months'][m]) for m in months if m in links]
    with ThreadPoolExecutor(max_workers=2) as pool:
        for index,(month,value,error) in enumerate(pool.map(one_chart,tasks),1):
            if value:
                records[month]['uscis'] = value
                if value.get('dosOriginalPublishedOn'):
                    records[month]['officialPublishedOn']=value['dosOriginalPublishedOn']
                    records[month]['officialPublicationSourceURL']=value['sourceURL']
                    snapshot.setdefault('publicationDates',{})[month]=value['dosOriginalPublishedOn']
                snapshot['uscisCharts'][month] = value['charts']
                if value['categoryOverrides']: snapshot.setdefault('uscisChartExceptions',{})[month]=value['categoryOverrides']
            else: failures.append({'month':month,'field':'uscis','error':error,'sourceURL':links[month]})
            if index%12==0: print('USCIS checked',index,'/',len(tasks),flush=True)
    # GitHub raw HTML is an archived official document, not its publication date.
    archive = fetch('https://codeload.github.com/armanckeser/visa-bulletin-data/zip/refs/heads/main')
    with zipfile.ZipFile(io.BytesIO(archive)) as z:
        names = set(z.namelist())
        for month in months:
            key = 'visa-bulletin-data-main/raw/'+month+'.html'
            if key not in names: continue
            html = z.read(key).decode('utf-8'); text = clean(html)
            match = re.search(r'CA/VO\s*:\s*('+'|'.join(MONTHS)+r')\s+(\d{1,2}),?\s+(20\d{2})',text,re.I)
            if match:
                try:
                    records[month]['officialDocumentDate'] = date(int(match[3]),MONTHS.index(match[1].lower())+1,int(match[2])).isoformat()
                    records[month]['officialDocumentDateSourceURL'] = 'https://github.com/armanckeser/visa-bulletin-data/blob/main/raw/'+month+'.html'
                except ValueError: pass
            published = published_meta(html)
            if published:
                records[month]['officialPublishedOn'] = published
                snapshot.setdefault('publicationDates',{})[month] = published
    with ThreadPoolExecutor(max_workers=2) as pool:
        for index,(month,value,error) in enumerate(pool.map(aila_announcement,months),1):
            if value: records[month]['bulletinAnnouncement'] = value
            else: failures.append({'month':month,'field':'bulletinAnnouncement','error':error})
            if index%12==0: print('Announcement dates checked',index,'/',len(months),flush=True)
    stats = {'months':len(months),'uscisChartMonths':sum(r['uscis'] is not None for r in records.values()),'officialPublicationDates':sum(r['officialPublishedOn'] is not None for r in records.values()),'officialDocumentDates':sum(r['officialDocumentDate'] is not None for r in records.values()),'datedAnnouncements':sum(r['bulletinAnnouncement'] is not None for r in records.values())}
    yearly={}
    for month,record in records.items():
        year=month[:4]; summary=yearly.setdefault(year,{'familyTableBMonths':[],'employmentTableBMonths':[],'monthsWithCategoryCountryExceptions':[],'unverifiedMonths':[]})
        rule=record['uscis']
        if not rule: summary['unverifiedMonths'].append(month);continue
        for kind,value in rule['charts'].items():
            if value=='dates_for_filing': summary[kind+'TableBMonths'].append(month)
        if rule['categoryOverrides']: summary['monthsWithCategoryCountryExceptions'].append(month)
    metadata = {'schemaVersion':1,'generatedAt':datetime.now(timezone.utc).isoformat(),'coverage':stats,'dateSemantics':{'officialPublishedOn':'Explicit official publication metadata or an official statement of original publication; null means not verified','officialDocumentDate':'CA/VO document date, not first-public-release date','bulletinAnnouncement':'Dated AILA availability announcement, not first-public-release date','uscis.publishedOn':'Publication date declared by the USCIS monthly filing-chart page, separate from DOS release'},'filingChartSemantics':'Monthly default per visa family; categoryOverrides[kind][category][country] takes precedence. These encode the selected official tables, including mixed historical tables. Year summaries describe defaults; apply exceptions for an individual case.','sources':{'cutoffs':'https://github.com/armanckeser/visa-bulletin-data','filingChartsIndex':INDEX,'availabilityAnnouncements':'https://www.aila.org/'},'yearlySummary':yearly,'months':records,'collectionFailures':failures}
    snapshot['historyMetadata'] = metadata
    exporter.validate(snapshot)
    for path,value in [(args.metadata,metadata),(args.output,snapshot)]:
        path.parent.mkdir(parents=True,exist_ok=True);path.write_text(json.dumps(value,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(stats),flush=True)
    print('Metadata:',args.metadata,flush=True);print('Combined snapshot:',args.output,flush=True)

if __name__=='__main__': main()
