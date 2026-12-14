'use strict';
// Interactive design only. Shared state and localization are provided by app.js.

function sortedCategories(group){const order=['EB1','EB2','EB3','EB4','EW','EB4_RW','EB5_UNRESERVED','EB5_UNRESERVED_I5_R5','EB5_NON_REGIONAL_CENTER','EB5_REGIONAL_CENTER','EB5_TEA_REGIONAL_PILOT','EB5_RURAL','EB5_HIGH_UNEMPLOYMENT','EB5_INFRASTRUCTURE','F1','F2A','F2B','F3','F4'];return Object.keys(group).sort((a,b)=>order.indexOf(a)-order.indexOf(b));}

function dataPage(){
 const group=bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{},other=state.dataCountry==='ROW'?'CN':'ROW';
 let html=mainHeader(tr('Visa Bulletin','排期总览'))+bulletinFilters();
 html+='<div class="card table-wrap dense-table-wrap"><table class="bulletin-table dense-table" id="bulletin-table"><thead><tr><th>'+tr('Category','类别')+'</th><th>'+shortCountry(state.dataCountry)+'</th><th>'+shortCountry(other)+'</th></tr></thead><tbody>'+sortedCategories(group).map(cat=>'<tr class="interactive '+(cat===state.profile.category?'my-category':'')+'" data-action="row-history" data-value="'+cat+'" tabindex="0" role="button" aria-label="'+esc(categoryNames[cat]||cat)+' '+tr('history','历史走势')+'"><td><span class="category-text">'+esc(categoryNames[cat]||cat).replace(' 技术工人','').replace(' Skilled','')+'</span></td>'+[state.dataCountry,other].map(country=>{const value=group[cat][country],mv=movement(state.dataMonth,state.dataKind,state.chart,cat,country);return '<td><span class="'+(value==='C'?'current':'')+'">'+(value?fmtDate(value):tr('Not listed','未列出'))+'</span>'+movementMarkup(mv)+'</td>';}).join('')+'</tr>').join('')+'</tbody></table></div>';
 return html+'<button class="compact-source-link" data-action="sources">'+tr('Dec 2 snapshot · Tap a row for history','12 月 2 日快照 · 点击类别查看历史')+'</button>';
}

function historyPage(){
 const groups=bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{};
 if(!groups[state.historyCategory])state.historyCategory=sortedCategories(groups)[0];
 let html=mainHeader(tr('History','历史走势'))+bulletinFilters(true);
 html+='<div class="segmented range-control">'+[['3m',tr('3 mo','3个月')],['1y',tr('1 yr','1年')],['2y',tr('2 yr','2年')],['5y',tr('5 yr','5年')],['all',tr('All','全部')]].map(([v,label])=>'<button data-action="range" data-value="'+v+'" class="'+(state.range===v?'active':'')+'">'+label+'</button>').join('')+'</div>';
 const ms=historyMonths();if(!ms.includes(state.selectedMonth))state.selectedMonth=ms.at(-1);
 const selected=cutoff(state.selectedMonth,state.dataKind,state.chart,state.historyCategory,state.dataCountry),delta=movement(state.selectedMonth,state.dataKind,state.chart,state.historyCategory,state.dataCountry);
 html+='<div class="card chart-card compact-chart"><div class="chart-heading history-chart-heading"><div><button class="history-category-selector" data-action="category-picker">'+esc(categoryNames[state.historyCategory]||state.historyCategory)+icon('down')+'</button><span class="meta">'+fmtMonth(state.selectedMonth)+'</span></div><div class="history-chart-meta"><div class="chart-value">'+fmtDate(selected)+'</div><span class="badge neutral">'+ms.length+tr(' months',' 个月')+'</span>'+movementMarkup(delta,true)+'</div></div>'+renderChart(ms)+'<div class="chart-legend"><span><i class="legend-line"></i>'+tr('Cutoff date','截止日期')+'</span>'+(state.showPD&&state.profile.pd?'<span><i class="legend-line pd"></i>'+tr('My PD','我的 PD')+'</span>':'')+'</div></div>';
 const years=[...new Set(Object.keys(bulletin.months).map(m=>m.slice(0,4)))].sort().reverse(),year=years.includes(state.recordYear)?state.recordYear:years[0],records=Object.keys(bulletin.months).filter(m=>m.startsWith(year+'-')).sort().reverse().slice(0,12);
 html+='<div class="card pd-switch-card"><label class="switch-row compact-switch"><span>'+tr('Show my priority date','显示我的 PD')+'</span>'+switchMarkup({id:'show-pd',label:tr('Show my priority date','显示我的 PD'),checked:state.showPD,disabled:!state.profile.pd})+'</label></div><div class="compact-section-heading"><h2>'+tr('Monthly Record','逐月记录')+'</h2><select id="record-year" aria-label="'+tr('Record Year','记录年份')+'">'+years.map(y=>'<option '+(y===year?'selected ':'')+'value="'+y+'">'+y+'</option>').join('')+'</select></div><div class="card history-list">'+records.map(m=>'<button class="list-row history-record" data-action="select-month" data-value="'+m+'" style="width:100%"><span class="record-month"><span class="record-month-title">'+fmtMonth(m)+(filingRule(m,state.dataKind,state.historyCategory,state.dataCountry)==='dates_for_filing'?'<i class="history-table-b-dot" role="img" aria-label="'+tr('Table B Open','表 B 开放')+'"></i>':'')+'</span><small>'+publishedLabel(m)+'</small></span><span class="value"><span class="history-record-date">'+fmtDate(cutoff(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry),true)+'</span>'+movementMarkup(movement(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry))+'</span></button>').join('')+'</div><p class="history-table-b-legend"><i class="history-table-b-dot" aria-hidden="true"></i>'+tr('Table B Open','表 B 开放')+'</p>';
 return html;
}

function renderChart(ms){
 const rows=ms.map(m=>({m,v:cutoff(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry)}));
 const dateVals=rows.filter(r=>r.v&&r.v!=='C'&&r.v!=='U').map(r=>Date.parse(r.v));
 if(state.showPD&&state.profile.pd)dateVals.push(Date.parse(state.profile.pd));
 const hasDates=dateVals.length>0;if(!hasDates)dateVals.push(Date.parse(DEMO_TODAY));
 const min=Math.min(...dateVals),max=Math.max(...dateVals),spread=Math.max(max-min,86400000*180),lo=min-spread*.12,hi=max+spread*.15,W=328,H=220,L=54,R=12,T=45,B=25;
 const x=i=>L+(W-L-R)*(ms.length===1?.5:i/(ms.length-1)),y=v=>T+(hi-Date.parse(v))/(hi-lo)*(H-T-B);
 let s='<svg class="history-chart" viewBox="0 0 328 220" role="img" aria-label="'+tr('Monthly cutoff date step chart','逐月排期阶梯图')+'">';
 for(let i=0;hasDates&&i<4;i++){const val=lo+(hi-lo)*i/3,yy=T+(hi-val)/(hi-lo)*(H-T-B);s+='<line class="grid-line" x1="'+L+'" x2="'+(W-R)+'" y1="'+yy+'" y2="'+yy+'"/><text x="1" y="'+(yy+3)+'">'+new Date(val).toISOString().slice(0,7).replace('-','/')+'</text>';}
 s+='<text x="1" y="16">'+tr('C · Current','C 无排期')+'</text><text x="1" y="33">'+tr('U · Unavail.','U 不可用')+'</text>';
 if(state.showPD&&state.profile.pd)s+='<line class="pd-line" x1="'+L+'" x2="'+(W-R)+'" y1="'+y(state.profile.pd)+'" y2="'+y(state.profile.pd)+'"/>';
 let path='',last=false;rows.forEach((r,i)=>{if(!r.v||r.v==='C'||r.v==='U'){last=false;return;}path+=last?'H'+x(i)+'V'+y(r.v):'M'+x(i)+','+y(r.v);last=true;});
 const selectedIndex=rows.findIndex(r=>r.m===state.selectedMonth);if(selectedIndex>=0){const r=rows[selectedIndex],xx=x(selectedIndex);s+='<line class="selection-line" x1="'+xx+'" x2="'+xx+'" y1="'+T+'" y2="'+(H-B)+'"/>';if(r.v&&r.v!=='C'&&r.v!=='U')s+='<line class="selection-line" x1="'+L+'" x2="'+(W-R)+'" y1="'+y(r.v)+'" y2="'+y(r.v)+'"/>';}
 if(path)s+='<path class="data-line" d="'+path+'"/>';
 rows.forEach((r,i)=>{if(!r.v)return;const xx=x(i),yy=r.v==='C'?13:r.v==='U'?30:y(r.v),active=r.m===state.selectedMonth;s+='<circle class="point '+(active?'active':'')+'" cx="'+xx+'" cy="'+yy+'" r="'+(active?4:ms.length>24?1.5:2.8)+'" tabindex="0" role="button" aria-label="'+r.m+' '+fmtDate(r.v)+'" data-action="select-month" data-value="'+r.m+'"/><circle cx="'+xx+'" cy="'+yy+'" r="9" fill="transparent" stroke="none" data-action="select-month" data-value="'+r.m+'"/>';});
 [0,Math.floor((ms.length-1)/2),ms.length-1].filter((v,i,a)=>a.indexOf(v)===i).forEach(i=>s+='<text x="'+x(i)+'" y="217" text-anchor="'+(i===0?'start':i===ms.length-1?'end':'middle')+'">'+ms[i].replace('-','/')+'</text>');
 return s+'</svg>';
}
