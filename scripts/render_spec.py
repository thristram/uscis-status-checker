from pathlib import Path
from html import escape
import re

root = Path(__file__).resolve().parents[1]
source = root / 'design/spec/USCIS-Tracker-Spec-v0.4.md'
lines = source.read_text().splitlines()
toc = []
blocks = []
paragraph = []
table = []
in_list = False

def inline(text):
    text = escape(text)
    return re.sub(r'https?://[^\s<]+', lambda m: '<a href="' + m[0] + '" target="_blank" rel="noopener">' + m[0] + '</a>', text)

def flush_p():
    if paragraph:
        blocks.append('<p>' + inline(' '.join(paragraph)) + '</p>')
        paragraph.clear()

def flush_table():
    if not table:
        return
    rows = [[c.strip() for c in row.strip().strip('|').split('|')] for row in table]
    head = rows[0]
    body = [row for row in rows[1:] if not all(re.fullmatch(r':?-+:?', c) for c in row)]
    blocks.append('<div class="table-container"><table><thead><tr>' + ''.join('<th>'+inline(c)+'</th>' for c in head) + '</tr></thead><tbody>' + ''.join('<tr>'+''.join('<td>'+inline(c)+'</td>' for c in row)+'</tr>' for row in body) + '</tbody></table></div>')
    table.clear()

for line in lines:
    if line.startswith('|'):
        flush_p()
        if in_list:
            blocks.append('</ul>')
            in_list = False
        table.append(line)
        continue
    flush_table()
    if line.startswith('#'):
        flush_p()
        if in_list:
            blocks.append('</ul>')
            in_list = False
        level = len(line) - len(line.lstrip('#'))
        title = line[level:].strip()
        number = re.match(r'(\d+(?:\.\d+)*)', title)
        anchor = 'review' if title.startswith('15.') else 'section-' + (number[1].replace('.', '-') if number else 'intro')
        if level == 2:
            toc.append((anchor, title))
        blocks.append('<h'+str(level)+' id="'+anchor+'">'+inline(title)+'</h'+str(level)+'>')
    elif line.startswith('- '):
        flush_p()
        if not in_list:
            blocks.append('<ul>')
            in_list = True
        blocks.append('<li>'+inline(line[2:])+'</li>')
    elif not line.strip():
        flush_p()
        if in_list:
            blocks.append('</ul>')
            in_list = False
    else:
        paragraph.append(line.strip())
flush_p()
flush_table()
if in_list:
    blocks.append('</ul>')
nav = ''.join('<a href="#'+anchor+'">'+escape(title)+'</a>' for anchor,title in toc)
style = """
:root{font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;color:#202735;background:#f7f8fa;font-size:15px}*{box-sizing:border-box}body{margin:0}a{color:#086bdc;text-decoration:none}a:hover{text-decoration:underline}.doc-top{height:66px;position:sticky;top:0;z-index:10;display:flex;align-items:center;justify-content:space-between;background:#ffffffed;backdrop-filter:blur(18px);border-bottom:1px solid #e5e8ef;padding:0 35px}.doc-top strong{font-size:14px}.doc-top span{font-size:11px;color:#8190a3;margin-left:10px}.doc-actions{display:flex;gap:20px;font-size:12px}.doc-layout{display:grid;grid-template-columns:260px minmax(0,940px);max-width:1300px;margin:auto}.doc-toc{position:sticky;top:66px;height:calc(100dvh - 66px);overflow:auto;padding:35px 20px;border-right:1px solid #e5e8ef}.doc-toc>span{display:block;font-size:10px;letter-spacing:2px;color:#8d98a8;margin:0 10px 18px}.doc-toc a{display:block;font-size:12px;line-height:1.7;padding:7px 10px;color:#65758b;border-radius:7px}.doc-toc a:hover{background:#eaf1fc;color:#086bdc;text-decoration:none}.doc-body{padding:48px 55px 100px;min-width:0;background:#fff}.doc-body h1{font-size:32px;line-height:1.4;letter-spacing:-1px;margin:0 0 22px;font-weight:700}.doc-body h2{font-size:23px;letter-spacing:-.5px;line-height:1.5;margin:55px 0 20px;padding-top:18px;border-top:1px solid #e5e8ef;scroll-margin-top:88px}.doc-body h3{font-size:17px;margin:30px 0 15px;scroll-margin-top:88px}.doc-body p,.doc-body li{font-size:14px;line-height:1.95;color:#5a687a;overflow-wrap:anywhere}.doc-body p:first-of-type{font-size:12px;color:#8290a1}.doc-body ul{padding-left:22px}.doc-body li{padding:4px 0}.table-container{overflow:auto;margin:20px 0;border:1px solid #e0e6ee;border-radius:10px}table{border-collapse:collapse;min-width:100%;font-size:12px;line-height:1.8;text-align:left}th{background:#f3f6fa;color:#3e5066;font-weight:600;white-space:nowrap}td,th{padding:12px 14px;vertical-align:top;border-bottom:1px solid #e6eaf0}td{color:#65758a;min-width:88px}tr:last-child td{border-bottom:0}td:first-child{font-weight:550;color:#364a63}tr:hover td{background:#fafcff}.doc-end{font-size:12px;color:#8a97a9;border-top:1px solid #e5e8ef;padding-top:20px;margin-top:40px}@media(max-width:800px){.doc-layout{display:block}.doc-toc{position:static;height:auto;border-right:0;border-bottom:1px solid #e5e8ef;padding:20px;display:flex;gap:7px;overflow:auto}.doc-toc>span{display:none}.doc-toc a{white-space:nowrap;background:white;border:1px solid #e5e8ef}.doc-body{padding:30px 22px 60px}.doc-body h1{font-size:27px}.doc-top{padding:0 20px}.doc-top span{display:none}.doc-actions{gap:12px;font-size:11px}}@media print{.doc-top,.doc-toc{display:none}.doc-layout{display:block}.doc-body{padding:0}.doc-body h2{break-after:avoid}.table-container{overflow:visible}tr{break-inside:avoid}a{color:inherit}}
"""
html = '<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>USCIS Tracker · Spec v0.4</title><style>'+style+'</style></head><body><header class="doc-top"><div><strong>USCIS Tracker</strong><span>产品与技术规格 · 评审稿</span></div><div class="doc-actions"><a href="./">打开交互原型</a><a href="USCIS-Tracker-Spec-v0.4.md" download>下载 Markdown</a><button type="button" onclick="window.print()" style="font:inherit;border:0;background:none;color:#086bdc;cursor:pointer">打印 / PDF</button></div></header><div class="doc-layout"><nav class="doc-toc" aria-label="规格目录"><span>SPECIFICATION · V0.4</span>'+nav+'</nav><main class="doc-body">'+''.join(blocks)+'<footer class="doc-end">设计评审稿 · 原生 iOS 实现进行中；真机集成待验证 · 与交互原型同步维护</footer></main></div></body></html>'
(root/'dist/spec.html').write_text(html)
print('Rendered spec.html: '+str(len(toc))+' sections')
