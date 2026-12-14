'use strict';

// Browser-only interaction prototype. No credentials, USCIS requests or uploads.
const APP_VERSION = '0.4.0';
const DEMO_TODAY = '2026-12-03';
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const app = document.getElementById('app');
const overlay = document.getElementById('overlay');
const categoryNames = {EB1:'EB-1',EB2:'EB-2',EB3:'EB-3 技术工人',EW:'其他工人',EB4:'EB-4',EB4_RW:'宗教工作者',EB5_UNRESERVED:'EB-5 非预留',EB5_UNRESERVED_I5_R5:'EB-5 非预留（I5/R5）',EB5_NON_REGIONAL_CENTER:'EB-5 非区域中心',EB5_REGIONAL_CENTER:'EB-5 区域中心',EB5_TEA_REGIONAL_PILOT:'EB-5 TEA／区域中心',EB5_RURAL:'EB-5 农村',EB5_HIGH_UNEMPLOYMENT:'EB-5 高失业',EB5_INFRASTRUCTURE:'EB-5 基建',F1:'F1',F2A:'F2A',F2B:'F2B',F3:'F3',F4:'F4'};
const countryNames = {CN:'中国大陆',IN:'印度',MX:'墨西哥',PH:'菲律宾',ROW:'其他国家／地区',VN:'越南',SV_GT_HN:'萨尔瓦多／危地马拉／洪都拉斯'};
const accounts = [{id:'self',name:'我的账号',person:'Alex Chen',email:'a•••@example.com',initials:'AC'},{id:'family',name:'家庭账号',person:'Jamie Chen',email:'j•••@example.com',initials:'JC'}];
const caseFixtures = [
 {id:'485',account:'self',form:'I-485',name:'绿卡申请',person:'Alex Chen',receipt:'TST0927604101',rd:'2026-11-03',updated:'2026-11-30T23:04:00Z',status:'案件正在处理中',english:'Case Is Being Actively Reviewed',desc:'USCIS 已记录案件更新，当前无需额外操作。',code:'FTA0',events:4},
 {id:'765',account:'self',form:'I-765',name:'工作许可',person:'Alex Chen',receipt:'TST0927604102',rd:'2026-11-03',updated:'2026-11-30T23:07:00Z',status:'案件正在处理中',english:'Case Is Being Actively Reviewed',desc:'请以官方案件状态和通知为准。',code:'FTA0',events:3},
 {id:'131',account:'self',form:'I-131',name:'旅行文件',person:'Alex Chen',receipt:'TST0927604103',rd:'2026-11-03',updated:'2026-11-05T17:30:00Z',status:'申请已收到',english:'Case Was Received',desc:'收件记录已创建。',code:'IAF',events:2},
 {id:'485j',account:'self',form:'I-485J',name:'工作确认',person:'Alex Chen',receipt:'TST0927604104',rd:'2026-11-03',updated:'2026-11-05T17:32:00Z',status:'申请已收到',english:'Case Was Received',desc:'收件记录已创建。',code:'IAF',events:2},
 {id:'family485',account:'family',form:'I-485',name:'绿卡申请',person:'Jamie Chen',receipt:'TST0927604201',rd:'2026-11-03',updated:'2026-11-30T23:09:00Z',status:'案件正在处理中',english:'Case Is Being Actively Reviewed',desc:'USCIS 已记录案件更新，当前无需额外操作。',code:'FTA0',events:4},
 {id:'family765',account:'family',form:'I-765',name:'工作许可',person:'Jamie Chen',receipt:'TST0927604202',rd:'2026-11-03',updated:'2026-11-30T23:12:00Z',status:'申请已收到',english:'Case Was Received',desc:'收件记录已创建。',code:'IAF',events:2}
];
const defaultState = {tab:'cases',detail:null,account:'all',scenario:'normal',theme:'light',profile:{kind:'employment',category:'EB3',country:'CN',pd:'2022-06-15',filed:true},dataView:'overview',dataKind:'employment',dataCountry:'CN',dataMonth:'2026-12',chart:'a',historyCategory:'EB3',range:'1y',selectedMonth:'2026-12',showPD:true,widgetMode:'elapsed',widgetSize:'small',widgetCase:'485',widgetN:180,widgetAccount:'all',widgetHideName:false,timezone:'America/Los_Angeles',hiddenAccounts:[],aliases:{},pins:[]};
let state = structuredClone(defaultState);
try { const saved=JSON.parse(localStorage.getItem('uscis-design-v01')||'null'); if(saved) state={...state,theme:saved.theme||'light',profile:{...state.profile,...saved.profile},timezone:saved.timezone||state.timezone}; } catch {}
let bulletin = null, busy = false, toastTimer = null, modalClose = null;
function persist(){try{localStorage.setItem('uscis-design-v01',JSON.stringify({theme:state.theme,profile:state.profile,timezone:state.timezone}));}catch{}}
function activeAccounts(){return accounts.filter(a=>!state.hiddenAccounts.includes(a.id));}
function visibleCases(){if(state.scenario==='empty')return [];return caseFixtures.filter(c=>activeAccounts().some(a=>a.id===c.account)&&(state.account==='all'||state.account===c.account)).sort((a,b)=>Number(state.pins.includes(b.id))-Number(state.pins.includes(a.id)));}
function getCase(id){const c=caseFixtures.find(c=>c.id===id)||caseFixtures[0];return {...c,name:state.aliases[id]||c.name};}
function days(a,b=DEMO_TODAY){return Math.round((Date.parse(b+'T12:00:00Z')-Date.parse(a+'T12:00:00Z'))/86400000);}
function fmtDate(value,short=false){if(value==='C')return '无排期限制';if(value==='U')return '不可用';if(!value)return '未提供';const [y,m,d]=value.slice(0,10).split('-');return short?y+'/'+m+'/'+d:y+'年'+Number(m)+'月'+Number(d)+'日';}
function fmtTime(value){return new Intl.DateTimeFormat('zh-CN',{timeZone:state.timezone,month:'numeric',day:'numeric',hour:'2-digit',minute:'2-digit',hour12:false}).format(new Date(value));}
function fmtMonth(value){return Number(value.slice(0,4))+'年'+Number(value.slice(5,7))+'月';}
function monthBefore(value){const [y,m]=value.split('-').map(Number);return m===1?(y-1)+'-12':y+'-'+String(m-1).padStart(2,'0');}
function cutoff(month,kind,chart,category,country){return bulletin?.months?.[month]?.[kind+'_'+chart]?.[category]?.[country]??null;}
function movement(month,kind,chart,cat,country){const now=cutoff(month,kind,chart,cat,country),prev=cutoff(monthBefore(month),kind,chart,cat,country);if(now==null||prev==null)return {text:'无可比数据',cls:''};if(now===prev)return {text:'无变化',cls:''};if(now==='C')return {text:'转为无排期限制',cls:'advance'};if(now==='U')return {text:'转为不可用',cls:'retrogress'};if(prev==='C'||prev==='U')return {text:'由'+(prev==='C'?'C':'U')+'转为日期',cls:''};const delta=days(prev,now);return {text:(delta>0?'前进 ':'倒退 ')+Math.abs(delta)+' 天',cls:delta>0?'advance':'retrogress'};}
function earlier(pd,date){return date==='C'||(date&&date!=='U'&&pd<date);}
function pdStatus(){const p=state.profile,a=cutoff(bulletin.latest,p.kind,'a',p.category,p.country),b=cutoff(bulletin.latest,p.kind,'b',p.category,p.country),rule=bulletin.uscisCharts?.[bulletin.latest]?.[p.kind];if(!a&&!b)return {text:'暂无对应数据',detail:'当前快照未提供该类别的排期。',tone:'orange'};if(a==='U')return {text:'表 A 暂不可用',detail:'当前类别未开放最终裁定名额。',tone:'orange'};if(earlier(p.pd,a))return {text:'PD 已早于表 A',detail:'排期满足最终裁定日期条件，审批仍取决于案件审理及其他条件。',tone:'green'};if(!rule)return {text:'递交用表待确认',detail:'已取得本月 A/B 表；当前数据快照尚未包含 USCIS 当月用表规则。',tone:'orange'};if(earlier(p.pd,rule==='dates_for_filing'?b:a))return {text:'满足递交排期条件',detail:'依据 USCIS 本月用表规则判断；其他递交资格需另行满足。',tone:'blue'};return {text:'排期尚未到',detail:'你的 PD 尚未早于本月适用的截止日期。',tone:'neutral'};}
function bar(){return '<nav class="tabbar" aria-label="App 主导航">'+[['cases','tray','我的案件'],['priority','calendar','我的排期'],['data','chart','排期数据']].map(([id,ic,t])=>'<button data-action="tab" data-value="'+id+'" class="'+(state.tab===id&&!state.detail?'active':'')+'" aria-current="'+(state.tab===id?'page':'false')+'">'+icon(ic)+'<span>'+t+'</span></button>').join('')+'</nav>';}
function topbar(label,detail=false){return '<div class="topbar">'+(detail?'<button class="back-button" data-action="back">'+icon('back')+'案件</button>':'<span class="page-kicker">'+label+'</span>')+'<div class="right-actions">'+(detail?'<button class="icon-circle" data-action="case-options" aria-label="案件操作">'+icon('more')+'</button>':'<button class="icon-circle" data-action="settings" aria-label="设置">'+icon('settings')+'</button>')+'<button class="icon-circle" data-action="refresh" aria-label="刷新" '+(busy?'disabled':'')+'>'+icon('refresh')+'</button></div></div>';}
function banner(iconName,title,description,action,label,tone=''){return '<div class="notice-banner '+tone+'">'+icon(iconName)+'<div><strong>'+title+'</strong>'+description+(action?'<br><button data-action="'+action+'">'+label+'</button>':'')+'</div></div>';}
function casesPage(){
 const cs=visibleCases(),ac=activeAccounts(),expired=state.scenario==='expired'&&ac.some(a=>a.id==='family');
 let s=topbar('12 月 2 日，星期三')+'<h1 class="page-heading">我的案件</h1>';
 if(state.scenario==='empty'||!ac.length)return s+'<div class="empty"><div class="empty-icon">'+icon('tray')+'</div><h2>你的案件，从这里开始</h2><p>连接 USCIS 账号，查看案件状态、<br>通知和完整事件时间线。</p><button class="primary-button" data-action="connect">连接 USCIS 账号</button><p class="tiny" style="margin-top:18px">登录在 USCIS 官方网站完成。<br>此原型仅演示流程，无需输入真实账号。</p></div>';
 s+='<div class="account-filter"><button class="chip-button" data-action="accounts">'+icon('users')+esc(state.account==='all'?'全部账号':accounts.find(a=>a.id===state.account)?.name||'全部账号')+icon('down')+'</button><div class="account-avatars">'+ac.map(a=>'<span>'+a.initials+'</span>').join('')+'</div></div>';
 if(expired)s+=banner('lock','家庭账号需要重新登录','保留上次同步结果；其他账号可正常刷新。','reconnect','重新连接');
 if(state.scenario==='offline')s+=banner('wifi','当前离线','正在显示上次成功同步的数据。','retry','重试连接');
 if(state.scenario==='failure')s+=banner('warning','部分案件未能刷新','1 个案件读取失败，其他案件已同步。','retry','重试失败案件');
 if(state.scenario==='updated')s+=banner('checkcircle','发现 1 条新变化','工作许可的案件记录有新事件。','open-updated','查看变化','blue');
 s+='<div class="overview-strip"><div><strong>'+cs.length+'</strong><span class="unit">个案件</span><small>'+ac.length+' 个账号已连接</small></div><div><strong>'+days('2026-11-03')+'</strong><span class="unit">天</span><small>距示例 I-485 的 RD</small></div></div>';
 s+='<div class="section-heading"><span>正在跟踪</span><button data-action="manage-accounts">管理账号</button></div>';
 s+=cs.map(raw=>{const c=getCase(raw.id),isUpdated=state.scenario==='updated'&&c.id==='765';return '<button class="card case-card" data-action="case" data-value="'+c.id+'"><div class="case-head"><span class="form-badge"><span class="form-icon">'+icon('document')+'</span>'+c.form+'</span><span class="badge '+(isUpdated?'green':'neutral')+'">'+(isUpdated?'有新变化':c.code==='IAF'?'已收件':'处理中')+'</span></div><div class="case-title">'+esc(c.name)+'<span class="muted" style="font-weight:400"> · '+c.person+'</span></div><p class="case-description">'+c.status+'</p><div class="case-foot"><div><span class="receipt">'+c.receipt+'</span><br><span>USCIS 更新 '+fmtDate(c.updated,true)+'</span></div><span class="case-detail-link">详情'+icon('chevron')+'</span></div></button>';}).join('');
 s+='<div class="sync-line"><span>'+icon(state.scenario==='offline'?'clock':'checkcircle')+(state.scenario==='offline'?'上次同步 12/01 18:42':'最近同步 12/02 09:41')+'</span><span>下拉刷新</span></div><div class="source-footer">虚构案件，仅供交互评审。<br>同步时间不代表 USCIS 的案件更新时间。</div>';return s;
}
function priorityPage(){
 const p=state.profile,status=pdStatus(),a=cutoff(bulletin.latest,p.kind,'a',p.category,p.country),b=cutoff(bulletin.latest,p.kind,'b',p.category,p.country);
 let s=topbar('PRIORITY DATE')+'<h1 class="page-heading">我的排期</h1>';
 s+='<div class="pd-hero"><div class="pd-top"><span>我的优先日期</span><button class="text-button" style="padding:0" data-action="profile">编辑</button></div><div class="pd-date">'+fmtDate(p.pd)+'</div><div class="hero-meta">'+esc(categoryNames[p.category]||p.category)+'<span>·</span>'+countryNames[p.country]+'</div><div class="hero-meta">'+(p.filed?'已递交 I-485':'尚未递交 I-485')+'</div><div class="hero-status">'+icon(status.tone==='green'?'checkcircle':'clock')+status.text+'</div><p class="hero-note">'+status.detail+'</p></div>';
 s+='<div class="section-heading"><span>最新公告</span><span class="badge neutral">当前生效月份</span></div><button class="card bulletin-summary" style="width:100%;text-align:left" data-action="sources"><span class="calendar-tile"><span>2026</span><strong>12</strong></span><span><span class="hero-title">'+fmtMonth(bulletin.latest)+'排期</span><span class="meta" style="display:block">数据快照 · 12 月 2 日</span></span>'+icon('chevron')+'</button>';
 s+='<div class="section-heading"><span>当前排期</span><span class="meta">'+countryNames[p.country]+'</span></div><div class="card">'+[['a','最终裁定日期 · 表 A',a],['b','递交申请日期 · 表 B',b]].map(([chart,title,value])=>{const mv=movement(bulletin.latest,p.kind,chart,p.category,p.country),gap=value&&value!=='C'&&value!=='U'?days(value,p.pd):null;return '<div class="date-row"><div class="date-row-top"><span>'+title+'</span>'+(earlier(p.pd,value)?'<span class="badge green">PD 已早于截止日</span>':'')+'</div><div class="cutoff-date" '+(chart==='b'?'style="color:var(--accent)"':'')+'>'+fmtDate(value)+'</div><div class="date-row-bottom"><span>'+mv.text+'</span><span>'+(gap>0?'与 PD 相差 '+gap+' 天':gap===0?'PD 与截止日相同':'')+'</span></div></div>';}).join('')+'</div>';
 s+='<p class="filter-subtitle" style="margin:11px 5px">截止日差距不等于预计等待时间。表 B 日期已满足，也需确认 USCIS 当月允许使用的表格。</p><button class="card data-cta" data-action="profile-history"><span>'+icon('chart')+'查看我的历史走势</span>'+icon('chevron')+'</button><button class="card data-cta" data-action="official"><span>'+icon('globe')+'从官网核验排期</span>'+icon('chevron')+'</button><div class="source-footer">排期：美国国务院 · 递交用表：USCIS<br><button class="text-button" data-action="sources" style="font-size:11px;padding:4px">查看数据来源与核验时间</button></div>';return s;
}
function dataPage(){
 let s=topbar('VISA BULLETIN')+'<h1 class="page-heading">排期数据</h1><div class="segmented large"><button data-action="data-view" data-value="overview" class="'+(state.dataView==='overview'?'active':'')+'">排期总览</button><button data-action="data-view" data-value="history" class="'+(state.dataView==='history'?'active':'')+'">历史走势</button></div>';
 s+='<div class="segmented"><button data-action="kind" data-value="employment" class="'+(state.dataKind==='employment'?'active':'')+'">职业移民</button><button data-action="kind" data-value="family" class="'+(state.dataKind==='family'?'active':'')+'">亲属移民</button></div>';
 if(state.dataView==='overview')return s+overviewContent();
 return s+historyContent();
}
function overviewContent(){
 let s='<div class="filter-row"><button data-action="month-picker">'+fmtMonth(state.dataMonth)+icon('down')+'</button><button data-action="country-picker">'+countryNames[state.dataCountry]+icon('down')+'</button></div>'+chartSelector();
 const rawGroup=bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{};const categoryOrder=['EB1','EB2','EB3','EW','EB4','EB4_RW','EB5_UNRESERVED','EB5_UNRESERVED_I5_R5','EB5_NON_REGIONAL_CENTER','EB5_REGIONAL_CENTER','EB5_TEA_REGIONAL_PILOT','EB5_RURAL','EB5_HIGH_UNEMPLOYMENT','EB5_INFRASTRUCTURE','F1','F2A','F2B','F3','F4'];const group=Object.fromEntries(Object.entries(rawGroup).sort((a,b)=>categoryOrder.indexOf(a[0])-categoryOrder.indexOf(b[0])));
 s+='<div class="section-heading"><span>'+(state.dataKind==='employment'?'职业移民':'亲属移民')+'</span><span class="meta">较上月变化</span></div><div class="card table-wrap"><table class="bulletin-table"><thead><tr><th>类别</th><th>'+countryNames[state.dataCountry]+'</th><th>'+(state.dataCountry==='ROW'?'中国大陆':'其他国家')+'</th></tr></thead><tbody>';
 s+=Object.entries(group).map(([cat,countries])=>{const other=state.dataCountry==='ROW'?'CN':'ROW';return '<tr class="interactive '+(cat===state.profile.category?'my-category':'')+'" tabindex="0" role="button" aria-label="'+esc(categoryNames[cat]||cat)+'历史走势" data-action="row-history" data-value="'+cat+'"><td>'+esc(categoryNames[cat]||cat).replace(' 技术工人','')+'</td>'+[state.dataCountry,other].map(country=>{const value=countries[country],mv=movement(state.dataMonth,state.dataKind,state.chart,cat,country);return '<td><span class="'+(value==='C'?'current':'')+'">'+(value==='C'?'无排期':value==='U'?'不可用':value?fmtDate(value,true):'未列出')+'</span><span class="delta '+mv.cls+'">'+mv.text+'</span></td>';}).join('')+'</tr>';}).join('');
 s+='</tbody></table></div><p class="filter-subtitle">点击类别查看历史走势。筛选不会改变「我的排期」设置。</p>'+dataFooter();return s;
}
function chartSelector(){return '<div class="segmented"><button data-action="chart" data-value="a" class="'+(state.chart==='a'?'active':'')+'">表 A · 最终裁定</button><button data-action="chart" data-value="b" class="'+(state.chart==='b'?'active':'')+'">表 B · 递交申请</button></div>';}
function historyMonths(){const all=Object.keys(bulletin.months).sort().filter(m=>m<=state.dataMonth);const n={'3m':3,'1y':12,'2y':24,'5y':60,all:all.length}[state.range]||12;return all.slice(-n);}
function historyContent(){
 const categoryOptions=Object.keys(bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{});
 if(!categoryOptions.includes(state.historyCategory))state.historyCategory=categoryOptions[0]||'EB3';
 let s='<div class="filter-row"><button data-action="category-picker">'+esc(categoryNames[state.historyCategory]||state.historyCategory)+icon('down')+'</button><button data-action="country-picker">'+countryNames[state.dataCountry]+icon('down')+'</button></div>'+chartSelector();
 s+='<div class="segmented range-control">'+[['3m','3个月'],['1y','1年'],['2y','2年'],['5y','5年'],['all','全部']].map(([v,t])=>'<button data-action="range" data-value="'+v+'" class="'+(state.range===v?'active':'')+'">'+t+'</button>').join('')+'</div>';
 const ms=historyMonths();if(!ms.includes(state.selectedMonth))state.selectedMonth=ms.at(-1);const selected=cutoff(state.selectedMonth,state.dataKind,state.chart,state.historyCategory,state.dataCountry);
 s+='<div class="card chart-card"><div class="chart-heading"><div><strong>'+esc(categoryNames[state.historyCategory]||state.historyCategory)+' · '+countryNames[state.dataCountry]+'</strong><div class="meta">'+fmtMonth(state.selectedMonth)+' · 表 '+state.chart.toUpperCase()+'</div><div class="chart-value">'+fmtDate(selected)+'</div></div><span class="badge neutral">'+ms.length+' 个月</span></div>'+renderChart(ms)+'<div class="chart-legend"><span><i class="legend-line"></i>公告截止日</span>'+(state.showPD?'<span><i class="legend-line pd"></i>我的 PD</span>':'')+'</div></div>';
 s+='<div class="switch-row"><span>显示我的 PD 参考线</span><input class="native-switch" type="checkbox" role="switch" switch aria-label="显示我的 PD 参考线" id="show-pd" '+(state.showPD?'checked':'')+'></div><p class="filter-subtitle">点选图中月份查看日期；C / U 单独显示，未提供的数据保留断点。</p>';
 s+='<div class="section-heading"><span>逐月记录</span><span class="meta">最近 '+Math.min(ms.length,12)+' 个月</span></div><div class="card history-list">'+ms.slice(-12).reverse().map(m=>{const mv=movement(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry);return '<button class="list-row" style="width:100%;text-align:left" data-action="select-month" data-value="'+m+'"><span>'+m+'</span><span class="value"><strong style="color:var(--text);font-weight:500">'+fmtDate(cutoff(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry),true)+'</strong><br><span class="tiny">'+mv.text+'</span></span></button>';}).join('')+'</div>'+dataFooter();return s;
}
function renderChart(ms){
 const rows=ms.map(m=>({m,v:cutoff(m,state.dataKind,state.chart,state.historyCategory,state.dataCountry)})),dateVals=rows.filter(r=>r.v&&r.v!=='C'&&r.v!=='U').map(r=>Date.parse(r.v));
 if(state.showPD)dateVals.push(Date.parse(state.profile.pd));
 const hasDates=dateVals.length>0;if(!hasDates)dateVals.push(Date.parse(DEMO_TODAY));const min=Math.min(...dateVals),max=Math.max(...dateVals),spread=Math.max(max-min,86400000*180),lo=min-spread*.14,hi=max+spread*.15,W=320,H=230,L=54,R=14,T=48,B=27;
 const x=i=>L+(W-L-R)*(ms.length===1?.5:i/(ms.length-1));
 const y=v=>T+(hi-Date.parse(v))/(hi-lo)*(H-T-B);
 let content='<svg class="history-chart" viewBox="0 0 320 230" role="img" aria-label="'+esc(categoryNames[state.historyCategory])+'逐月排期阶梯图，点选月份查看日期">';
 for(let i=0;hasDates&&i<4;i++){const val=lo+(hi-lo)*i/3,yy=T+(hi-val)/(hi-lo)*(H-T-B);content+='<line class="grid-line" x1="'+L+'" x2="'+(W-R)+'" y1="'+yy+'" y2="'+yy+'"/><text x="1" y="'+(yy+3)+'">'+new Date(val).toISOString().slice(0,7).replace('-','/')+'</text>';}
 content+='<text x="1" y="18">C 无排期</text><text x="1" y="35">U 不可用</text>';
 if(state.showPD){const py=y(state.profile.pd);content+='<line class="pd-line" x1="'+L+'" x2="'+(W-R)+'" y1="'+py+'" y2="'+py+'"/>';}
 let d='',previous=null;
 rows.forEach((r,i)=>{const isDate=r.v&&r.v!=='C'&&r.v!=='U';if(!isDate){previous=null;return;}const xx=x(i),yy=y(r.v);d+=previous?'H'+xx+'V'+yy:'M'+xx+','+yy;previous=r;});
 if(d)content+='<path class="data-line" d="'+d+'"/>';
 rows.forEach((r,i)=>{if(!r.v)return;const xx=x(i),yy=r.v==='C'?15:r.v==='U'?32:y(r.v),active=r.m===state.selectedMonth;if(active)content+='<line class="selection-line" x1="'+xx+'" x2="'+xx+'" y1="8" y2="'+(H-B)+'"/>';content+='<circle class="point '+(active?'active':'')+'" cx="'+xx+'" cy="'+yy+'" r="'+(active?4.8:ms.length>24?1.8:3.2)+'" tabindex="0" role="button" aria-label="'+r.m+' '+fmtDate(r.v)+'" data-action="select-month" data-value="'+r.m+'"/><circle cx="'+xx+'" cy="'+yy+'" r="10" fill="transparent" stroke="none" data-action="select-month" data-value="'+r.m+'"/>';});
 [0,Math.floor((ms.length-1)/2),ms.length-1].filter((v,i,a)=>a.indexOf(v)===i).forEach(i=>{content+='<text x="'+x(i)+'" y="225" text-anchor="'+(i===0?'start':i===ms.length-1?'end':'middle')+'">'+ms[i].replace('-','/')+'</text>';});
 return content+'</svg>';
}
function dataFooter(){return '<div class="source-footer">美国国务院 Visa Bulletin · 历史始于 2015 年 10 月<br>快照上游：armanckeser/visa-bulletin-data<br><button data-action="sources" class="text-button" style="padding:5px;font-size:11px">查看来源与数据说明</button></div>';}
function detailPage(){
 const c=getCase(state.detail),isNew=state.scenario==='updated'&&c.id==='765';
 let s=topbar('',true)+'<div class="detail-form">'+icon('document')+c.form+'<span class="badge neutral">示例案件</span></div><h1 class="detail-title">'+esc(c.name)+'</h1><div class="card padded"><span class="badge '+(isNew?'green':'')+'">'+(isNew?'有新记录':'官方状态 · 示例')+'</span><div class="detail-status">'+c.status+'</div><div class="meta">'+c.english+'</div><p class="hero-note">'+c.desc+'</p><div class="detail-stat-grid"><div><strong>'+days(c.rd)+'</strong><span>距 RD 天数</span></div><div><strong>'+c.events+'</strong><span>系统事件</span></div><div><strong>2</strong><span>通知记录</span></div></div></div>';
 s+='<div class="section-heading"><span>处理阶段</span><span class="meta">根据现有记录整理</span></div><div class="card"><div class="milestones">'+[['done','收件'],['current','处理中'],['','决定'],['','文件签发']].map(([cl,t])=>'<div class="milestone '+cl+'"><i>'+(cl==='done'?icon('check'):'')+'</i>'+t+'</div>').join('')+'</div></div><p class="filter-subtitle">阶段不代表完成比例，也不用于预测批准日期。</p>';
 s+='<div class="section-heading"><span>事件时间线</span><button data-action="timezone">'+({"America/Los_Angeles":"太平洋时间","America/Denver":"山地时间","America/Chicago":"中部时间","America/New_York":"东部时间","Pacific/Honolulu":"夏威夷时间","UTC":"UTC"}[state.timezone]||state.timezone)+'</button></div><div class="card timeline">';
 if(isNew)s+=timelineItem('2026-12-02T17:30:00Z','新记录','案件记录发生变化','App 对比两次快照发现新增记录；本示例不代表真实 USCIS 状态。','本次同步检测到，尚无可确认的额外处理结论。');
 const timelineEvents=caseEventFixtures(c).map(e=>({...e,time:e.eventDateTime}));
 if(c.code==='FTA0')timelineEvents.push({time:'2026-11-25T18:00:00Z',eventCode:'记录变化',title:'记录更新时间发生变化',description:'这次更新时间变化没有伴随新的可见事件。不能据此确认移民官已经查看案件。',explanation:'对比 updatedAt 与上次保存的记录。记录变化与新增事件分开处理。'});
 timelineEvents.sort((a,b)=>b.time.localeCompare(a.time)).forEach(e=>{s+=timelineItem(e.time,e.eventCode,e.title,e.description,e.explanation);});
 s+='</div>';
 s+='<div class="section-heading"><span>通知与补件</span></div><div class="card">'+[['收件通知','生成日期 2026/11/05'],['生物识别预约通知','预约信息见正式通知']].map(([title,subtitle])=>'<button class="notice-row" style="width:100%;text-align:left" data-action="notice" data-value="'+title+'">'+icon('mail')+'<span><strong>'+title+'</strong><small>'+subtitle+'</small></span></button>').join('')+'<div class="list-row"><span>补件请求</span><span class="value">当前示例为空</span></div></div>';
 s+='<div class="section-heading"><span>案件资料</span></div><div class="card">'+[['申请人',c.person],['收件号',c.receipt],['RD',fmtDate(c.rd)],['提交渠道','在线'],['USCIS 更新时间',fmtTime(c.updated)],['App 最近同步','12/02 09:41']].map(([k,v])=>'<div class="list-row"><span>'+k+'</span><span class="value">'+v+'</span></div>').join('')+'</div>';
 s+='<div class="section-heading"><span>原始状态字段</span></div><div class="card">'+[['案件关闭','false'],['审理系统确认','true'],['加急处理','false'],['需要操作','false'],['组状态完成','未提供'],['组内成员旅行授权','未提供']].map(([k,v])=>'<div class="list-row"><span>'+k+'</span><span class="value flag-value">'+v+'</span></div>').join('')+'</div><div class="detail-actions"><button class="secondary-button" data-action="raw">'+icon('document')+'查看 JSON</button><button class="secondary-button" data-action="export-json">'+icon('download')+'导出 JSON</button></div><div class="source-footer">此页全部案件内容为虚构示例。<br>原始字段、正式状态与应用解读分别展示。</div>';
 return s;
}
function caseEventFixtures(c){
 const records=[{eventCode:'RD',eventDateTime:c.rd+'T00:00:00Z',title:'申请已收到',description:'受理日期：'+fmtDate(c.rd)+'。',explanation:'RD 作为日历日期保存，不因切换时区而改变。'},{eventCode:'IAF',eventDateTime:'2026-11-05T17:30:00Z',title:'收件通知已记录',description:'申请已进入系统，收件通知已生成。',explanation:'事件时间及记录时间以 API 实际字段为准。'}];
 if(c.form==='I-485')records.push({eventCode:'FNB',eventDateTime:'2026-11-30T23:00:00Z',title:'生物识别采集记录',description:'示例记录显示生物识别采集相关事件。',explanation:'正式通知与原始记录优先；不从这条记录推断全部背景检查已完成。'});
 if(c.code==='FTA0')records.push({eventCode:'FTA0',eventDateTime:c.updated,title:'数据库检查相关记录',description:'代码与检查结果接收有关；单凭这条记录无法确认所有 FBI 检查已完成。',explanation:'USCIS 原始代码：FTA0。解释属于应用整理，需结合正式状态和通知理解。'});
 return records;
}
function timelineItem(time,code,title,description,extra){return '<article class="timeline-item"><span class="timeline-dot"></span><div class="meta">'+(code==='RD'?fmtDate(time):fmtTime(time))+'</div><h3>'+title+'</h3><span class="code-label">'+code+'</span><p>'+description+'</p><details><summary>查看原始时间与解释依据</summary><p>'+extra+'<br>原始时间：'+time+'<br>显示时区：'+state.timezone+'</p></details></article>';}
function widgetsPage(){
 const c=getCase(state.widgetCase),allowed=state.widgetMode==='all'?['large','extra']:['small','medium'];if(!allowed.includes(state.widgetSize))state.widgetSize=allowed[0];
 let s='<div class="topbar"><button class="back-button" data-action="back-widgets">'+icon('back')+'案件</button><span class="page-kicker">设计预览</span></div><h1 class="page-heading">Widget</h1><p class="filter-subtitle">添加到主屏幕，把想看的进展留在眼前。</p><div class="segmented">'+[['elapsed','距 RD 天数'],['countdown','目标倒计时'],['single','单个案件'],['all','全部案件']].map(([v,t])=>'<button data-action="widget-mode" data-value="'+v+'" class="'+(state.widgetMode===v?'active':'')+'">'+t+'</button>').join('')+'</div><div class="widget-canvas">'+widgetMarkup(c)+'</div><div class="segmented">'+allowed.map(v=>'<button data-action="widget-size" data-value="'+v+'" class="'+(state.widgetSize===v?'active':'')+'">'+({small:'Small · 2×2',medium:'Medium · 4×2',large:'Large · 4×4',extra:'Extra Large · iPad'}[v])+'</button>').join('')+'</div><p class="widget-warning">'+(state.widgetSize==='extra'?'Extra Large 仅适用于 iPad 等支持的平台；此处缩小预览。':'尺寸由系统适配；iPhone 主屏幕支持 Small、Medium、Large。')+'</p>';
 s+='<div class="section-heading"><span>显示设置</span></div><div class="card">';
 if(state.widgetMode!=='all')s+='<button class="list-row" style="width:100%" data-action="widget-case-picker"><span>选择案件</span><span class="value blue">'+c.form+' · '+c.person+'</span></button>';
 else s+='<button class="list-row" style="width:100%" data-action="widget-account-picker"><span>账号范围</span><span class="value blue">'+(state.widgetAccount==='all'?'全部账号':accounts.find(a=>a.id===state.widgetAccount).name)+'</span></button>';
 if(state.widgetMode==='countdown')s+='<div class="list-row"><label for="widget-n">RD 后目标天数</label><input id="widget-n" type="number" min="1" max="3650" value="'+state.widgetN+'" style="width:78px;border:0;background:var(--app-bg);color:var(--accent);border-radius:7px;padding:7px;text-align:right"></div>';
 s+='<label class="switch-row"><span>隐藏申请人姓名</span><input class="native-switch" type="checkbox" role="switch" switch id="widget-hide-name" '+(state.widgetHideName?'checked':'')+'></label></div><p class="filter-subtitle">点击 widget 将打开对应案件或列表。案件状态采用最近一次成功同步的数据。</p><button class="primary-button" data-action="widget-save">保存此配置（演示）</button><p class="source-footer">本页面模拟 WidgetKit 配置与外观，<br>不会向系统添加真实 widget。</p>';return s;
}
function widgetMarkup(c){
 let inner='',name=state.widgetHideName?'姓名已隐藏':c.person;
 if(state.widgetMode==='elapsed'||state.widgetMode==='countdown'){
 const elapsed=days(c.rd),left=state.widgetN-elapsed,num=state.widgetMode==='elapsed'?elapsed:Math.abs(left),label=state.widgetMode==='elapsed'?'已等待':left>0?'距目标日还有':left===0?'今天已达目标日':'已超过目标日';
 const date=new Date(c.rd+'T12:00:00Z');date.setUTCDate(date.getUTCDate()+Number(state.widgetN));const target=date.toISOString().slice(0,10);
 const primary='<div><div class="widget-eyebrow">'+icon('calendar')+label+'</div><div class="widget-number">'+num+'<span>天</span></div></div>',secondary='<div class="'+(state.widgetSize==='medium'?'widget-split':'')+'"><div class="widget-title">'+c.form+' · '+esc(c.name)+'</div><div class="widget-foot">'+name+'<br>'+(state.widgetMode==='elapsed'?'RD '+fmtDate(c.rd,true):'目标 '+fmtDate(target,true))+'</div></div>';
 inner=state.widgetSize==='medium'?'<div class="widget-two-col">'+primary+secondary+'</div>':primary+secondary;
 }else if(state.widgetMode==='single'){
 const primary='<div><div class="widget-eyebrow">'+icon('document')+c.form+'</div><div class="widget-single-status">'+c.status+'</div></div>',secondary='<div class="'+(state.widgetSize==='medium'?'widget-split':'')+'"><div class="widget-foot">'+name+'<br>USCIS 更新 '+fmtDate(c.updated,true)+'<br>同步 12/02 09:41</div></div>';inner=state.widgetSize==='medium'?'<div class="widget-two-col">'+primary+secondary+'</div>':primary+secondary;
 }else{
 const cs=caseFixtures.filter(x=>!state.hiddenAccounts.includes(x.account)&&(state.widgetAccount==='all'||x.account===state.widgetAccount)),limit=state.widgetSize==='large'?4:6;
 inner='<div class="widget-eyebrow">'+icon('tray')+'我的案件 <span style="margin-left:auto">'+cs.length+' 个</span></div><div class="'+(state.widgetSize==='extra'?'widget-grid':'')+'">'+cs.slice(0,limit).map(x=>'<div class="widget-case-row"><strong>'+x.form+'</strong><div>'+x.status+'<br><span>'+(state.widgetHideName?'姓名已隐藏':x.person)+' · '+fmtDate(x.updated,true)+'</span></div></div>').join('')+'</div><div class="widget-foot" style="margin-top:10px">'+(cs.length>limit?'另有 '+(cs.length-limit)+' 个案件 · ':'')+'同步 12/02 09:41</div>';
 }
 return '<button class="widget-preview '+state.widgetSize+'" data-action="widget-open" aria-label="点击打开对应案件">'+inner+'</button>';
}
function render(keepScroll=false){
 const scroll=keepScroll?app.querySelector('.page-scroll')?.scrollTop||0:0;
 document.querySelector('.device').classList.toggle('dark',state.theme==='dark');
 document.getElementById('theme-toggle').innerHTML=icon(state.theme==='dark'?'sun':'moon');
 if(!bulletin){app.innerHTML='<div class="page-scroll">'+topbar('USCIS TRACKER')+'<h1 class="page-heading">我的案件</h1>'+Array.from({length:3},()=>'<div class="card padded" style="margin-top:14px"><div class="skeleton big"></div><div class="skeleton"></div><div class="skeleton short"></div></div>').join('')+'</div>';return;}
 const page=state.detail?detailPage():state.tab==='cases'?casesPage():state.tab==='priority'?priorityPage():state.tab==='data'?dataPage():widgetsPage();
 app.innerHTML='<div class="page-scroll" id="page-scroll">'+(busy?'<div class="loading-bar" role="progressbar" aria-label="正在刷新"></div>':'')+page+'</div>'+(state.tab==='widgets'?'':bar());
 if(keepScroll)app.querySelector('.page-scroll').scrollTop=scroll;
 document.querySelectorAll('.screen-nav button').forEach(b=>b.classList.toggle('selected',b.dataset.nav===state.tab));
 const note={cases:['先看到变化，<br>再查看细节。','每个案件保留自己的状态与时间。账号登录过期时，已经同步的内容仍可查看。'],priority:['两张表，<br>一个清楚的判断。','截止日期和当月递交用表分开核验。缺少规则时，明确显示待确认。'],data:['看懂这个月，<br>也看见过去。','按月记录排期，保留倒退、Current 和 Unavailable 的真实含义。'],widgets:['一眼进展，<br>每天陪伴。','小组件按系统尺寸适配。日期自动变化，案件状态显示最近一次成功同步。']}[state.tab]||[];
 document.getElementById('review-title').innerHTML=note[0]||'';document.getElementById('review-copy').textContent=note[1]||'';
}
function navigate(tab){state.tab=tab;state.detail=null;closeSheet();render();}
function toast(text){const el=document.getElementById('toast');clearTimeout(toastTimer);el.textContent=text;el.classList.add('visible');toastTimer=setTimeout(()=>el.classList.remove('visible'),3500);}
function sheet(title,html,onMount){modalClose=null;overlay.innerHTML='<section class="sheet" role="dialog" aria-modal="true" aria-label="'+esc(title)+'" tabindex="-1"><div class="sheet-handle"></div><div class="sheet-header"><h2>'+title+'</h2><button class="sheet-close" data-action="close-sheet" aria-label="关闭">'+icon('x')+'</button></div><div class="sheet-body">'+html+'</div></section>';overlay.hidden=false;app.inert=true;overlay.querySelector('.sheet').focus();if(onMount)onMount();}
function closeSheet(){overlay.hidden=true;overlay.innerHTML='';app.inert=false;if(modalClose)modalClose();modalClose=null;}
function accountSheet(){sheet('选择账号','<div class="card"><button class="account-option" data-action="account-select" data-value="all"><span class="avatar">'+icon('users')+'</span><span><strong>全部账号</strong><small>'+activeAccounts().length+' 个账号的案件</small></span>'+(state.account==='all'?icon('check'):'')+'</button>'+activeAccounts().map(a=>'<button class="account-option" data-action="account-select" data-value="'+a.id+'"><span class="avatar">'+a.initials+'</span><span><strong>'+a.name+'</strong><small>'+a.person+' · '+a.email+'</small></span>'+(state.account===a.id?icon('check'):'')+'</button>').join('')+'</div><button class="secondary-button" style="margin-top:18px" data-action="connect">'+icon('plus')+'添加 USCIS 账号</button>');}
function manageAccounts(){sheet('账号管理','<p class="meta">每个 USCIS 账号使用独立会话。移除账号会清除本设备对应的会话、缓存和 widget 引用。</p><div class="card">'+activeAccounts().map(a=>'<div class="account-manage-row"><span class="avatar">'+a.initials+'</span><div><strong>'+a.name+'</strong><div class="meta">'+a.person+' · '+a.email+'</div></div><button data-action="remove-account" data-value="'+a.id+'" class="account-remove">移除</button></div>').join('')+'</div><button class="primary-button" style="margin-top:20px" data-action="connect">添加 USCIS 账号</button>');}
function loginSheet(reconnect=false){
 sheet(reconnect?'重新连接 USCIS':'连接 USCIS 账号','<span class="demo-label">'+icon('shield')+'模拟登录 · 请勿输入真实凭证</span><div class="login-origin">'+icon('lock')+'myaccount.uscis.gov</div><div class="official-preview"><span class="official-label">USCIS · 官方网站区域示意</span><h3>Sign in</h3><p>正式 App 将在此打开官方登录页面。<br>密码、MFA 与网站验证均在官网完成。</p><div class="skeleton"></div><div class="skeleton"></div></div><p class="meta">本原型没有登录表单，也不会连接你的真实 USCIS 账号。</p><button class="primary-button" data-action="login-challenge">模拟继续到网站验证</button><button class="secondary-button" style="margin-top:10px" data-action="login-mfa">模拟 MFA 验证</button>');
}
function loginChallenge(){sheet('完成网站验证','<div class="login-origin">'+icon('lock')+'myaccount.uscis.gov</div><div class="official-preview" style="text-align:center">'+icon('shield')+'<h3>Verify you are human</h3><p>请在官网完成所需验证。<br>此页面仅用于演示验证后的恢复流程。</p><label class="switch-row" style="background:var(--app-bg);border-radius:10px"><span>我已完成验证（模拟）</span><input id="challenge-done" class="native-switch" type="checkbox" role="switch" switch></label></div><button id="challenge-continue" class="primary-button" data-action="login-finish" disabled>继续并读取案件列表</button>');}
function mfaSheet(){sheet('USCIS 多因素验证','<div class="login-origin">'+icon('lock')+'myaccount.uscis.gov</div><div class="official-preview"><h3>Two-step verification</h3><p>正式登录中的验证码由 USCIS 官方页面接收。本原型不收集验证码。</p></div><button class="primary-button" data-action="login-finish">模拟 MFA 已完成</button>');}
async function finishLogin(){sheet('正在连接','<div class="state-checks"><div class="state-check">'+icon('checkcircle')+'官方网站登录已完成（模拟）</div><div class="skeleton"></div><div class="skeleton short"></div><p class="meta">读取账号案件列表，并分别获取案件详情。</p></div>');await new Promise(r=>setTimeout(r,900));state.scenario='normal';state.hiddenAccounts=[];state.account='all';document.getElementById('scenario').value='normal';closeSheet();state.tab='cases';render();toast('两个示例账号已连接，案件列表已恢复。');}
function profileSheet(){
 const p=state.profile;
 sheet('我的排期资料','<form id="profile-form"><label class="form-field"><span>移民类别</span><select name="category">'+Object.entries(categoryNames).filter(([k])=>!k.includes('REGIONAL')).map(([v,t])=>'<option value="'+v+'" '+(v===p.category?'selected':'')+'>'+t+'</option>').join('')+'</select></label><label class="form-field"><span>排期归属国家／地区</span><select name="country">'+['CN','IN','MX','PH','ROW'].map(v=>'<option value="'+v+'" '+(v===p.country?'selected':'')+'>'+countryNames[v]+'</option>').join('')+'</select></label><p class="tiny">通常按出生地确定，并非当前国籍；特殊归属情况需自行确认。</p><label class="form-field"><span>优先日期 · PD</span><input type="date" name="pd" value="'+p.pd+'" max="'+DEMO_TODAY+'" required></label><label class="form-field inline"><span>已经递交 I-485</span><input class="native-switch" type="checkbox" role="switch" switch name="filed" '+(p.filed?'checked':'')+'></label><p class="field-error" id="profile-error" role="alert"></p><button class="primary-button" type="submit">保存设置</button></form>');
}
function sourcesSheet(){const p=state.profile;sheet('数据来源','<div class="print-note">这是固定的设计评审快照，不会实时查询官网。案件、登录、回传均为模拟。</div><div class="section-label">公开排期数据</div><div class="card"><div class="list-row"><span>最新公告</span><span class="value">'+bulletin.latest+'</span></div><div class="list-row"><span>快照时间</span><span class="value">'+bulletin.snapshot+'</span></div><div class="list-row"><span>历史覆盖</span><span class="value">2015-10 至 2026-12</span></div><div class="list-row"><span>USCIS 12 月用表</span><span class="value">本快照未提供</span></div></div><p class="meta">A/B 表与 USCIS 用表规则分别维护。无法核验时不自动宣告“可以递交”。</p><a class="secondary-button" style="display:block;text-align:center;margin:10px 0" href="https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin.html" target="_blank" rel="noopener">打开国务院官方排期</a><a class="secondary-button" style="display:block;text-align:center;margin:10px 0" href="https://www.uscis.gov/visabulletininfo" target="_blank" rel="noopener">打开 USCIS 用表规则</a><a class="text-button" style="display:block;text-align:center" href="https://github.com/armanckeser/visa-bulletin-data" target="_blank" rel="noopener">GitHub 数据上游 · MIT / CC0</a>');}
function officialSheet(){sheet('从官网核验','<div class="login-origin">'+icon('lock')+'travel.state.gov / uscis.gov</div><p class="meta">正式 App 会读取公开排期与当月用表页面。遇到网站验证时，请在官网完成。</p><div class="official-preview"><span class="official-label">官方网站验证区域示意</span><h3>网站需要验证</h3><p>验证会话保留在本机。成功获取的公开排期内容可提交后台核验。</p></div><button class="primary-button" data-action="official-finish">模拟完成验证并获取排期</button><button class="text-button" style="width:100%" data-action="official-fail">模拟读取失败</button>');}
async function officialFinish(){sheet('正在核验','<div class="state-checks"><div class="state-check">'+icon('checkcircle')+'官网验证已完成（模拟）</div><div class="state-check">'+icon('checkcircle')+'取得公开排期内容（模拟）</div><div class="skeleton"></div></div>');await new Promise(r=>setTimeout(r,850));sheet('已取得官网内容','<div class="empty" style="padding:15px 10px 20px"><div class="empty-icon">'+icon('checkcircle')+'</div><h2>公开排期已获取</h2><p>模拟提交公开公告内容供后台核验。<br>当前演示不会上传任何数据。</p></div><div class="card"><div class="list-row"><span>排期月份</span><span class="value">2026-12</span></div><div class="list-row"><span>共享数据版本</span><span class="value">保持最近有效版本</span></div><div class="list-row"><span>USCIS 用表规则</span><span class="value">待独立核验</span></div></div><p class="meta">上传内容先作为候选数据，核验通过后才更新共享版本。</p><button class="primary-button" data-action="close-sheet">完成</button>');}
function pickSheet(type){let title='',values=[],current='',action='';
 if(type==='month'){title='选择公告月份';values=Object.keys(bulletin.months).sort().reverse().map(v=>[v,fmtMonth(v)]);current=state.dataMonth;action='month-select';}
 if(type==='country'){title='选择国家／地区';values=['CN','IN','MX','PH','ROW'].map(v=>[v,countryNames[v]]);current=state.dataCountry;action='country-select';}
 if(type==='category'){title='选择移民类别';values=Object.keys(bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{}).map(v=>[v,categoryNames[v]||v]);current=state.historyCategory;action='category-select';}
 if(type==='widget-case'){title='选择显示的案件';values=caseFixtures.filter(c=>!state.hiddenAccounts.includes(c.account)).map(c=>[c.id,c.form+' · '+c.person]);current=state.widgetCase;action='widget-case-select';}
 if(type==='widget-account'){title='选择账号范围';values=[['all','全部账号'],...activeAccounts().map(a=>[a.id,a.name])];current=state.widgetAccount;action='widget-account-select';}
 sheet(title,'<div class="card">'+values.map(([v,t])=>'<button class="list-row" style="width:100%;text-align:left" data-action="'+action+'" data-value="'+v+'"><span>'+esc(t)+'</span>'+(current===v?'<span style="color:var(--accent)">'+icon('check')+'</span>':'')+'</button>').join('')+'</div>');
}
function settingsSheet(){sheet('设置','<div class="section-label">账号与显示</div><div class="card"><button class="list-row" style="width:100%" data-action="manage-accounts"><span>USCIS 账号</span><span class="value blue">'+activeAccounts().length+' 个账号</span></button><button class="list-row" style="width:100%" data-action="theme"><span>外观</span><span class="value blue">'+(state.theme==='dark'?'深色':'浅色')+'</span></button><button class="list-row" style="width:100%" data-action="timezone"><span>事件显示时区</span><span class="value blue">'+state.timezone.replace('America/','')+'</span></button><button class="list-row" style="width:100%" data-action="profile"><span>我的排期资料</span><span class="value blue">编辑</span></button></div><div class="section-label">小组件</div><div class="card"><button class="list-row" style="width:100%" data-action="open-widgets"><span>Widget 预览与配置</span><span class="value blue">'+icon('chevron')+'</span></button></div><div class="section-label">关于</div><div class="card"><button class="list-row" style="width:100%" data-action="sources"><span>数据来源</span><span class="value blue">'+icon('chevron')+'</span></button><a class="list-row" href="spec.html" target="_blank"><span>产品与技术 Spec</span><span>v0.1 ↗</span></a><div class="list-row"><span>原型版本</span><span class="value">'+APP_VERSION+'</span></div></div><p class="source-footer">第一版不包含通知功能。<br>本产品与 USCIS、美国国务院无隶属关系。</p>');}
function timezoneSheet(){sheet('事件显示时区','<p class="meta">RD 与 PD 保持日历日期；事件时间按所选时区显示，并保留原始时间。</p><div class="card">'+[['America/Los_Angeles','太平洋时间'],['America/Denver','山地时间'],['America/Chicago','中部时间'],['America/New_York','东部时间'],['Pacific/Honolulu','夏威夷时间'],['UTC','UTC']].map(([v,t])=>'<button class="list-row" style="width:100%" data-action="timezone-select" data-value="'+v+'"><span>'+t+'</span><span class="value">'+(state.timezone===v?icon('check'):'')+'</span></button>').join('')+'</div>');}
function caseOptions(){const c=getCase(state.detail);sheet('案件选项','<form id="rename-form"><label class="form-field"><span>自定义名称</span><input name="alias" value="'+esc(c.name)+'" maxlength="40" required></label><button class="primary-button" type="submit">保存名称</button></form><button class="secondary-button" style="margin-top:12px" data-action="pin-case">'+(state.pins.includes(c.id)?'取消置顶':'在列表中置顶')+'</button>');}
function rawCase(){const c=getCase(state.detail);return {prototype:true,description:'Fictional demonstration. Not an actual USCIS API response.',data:{receiptNumber:c.receipt,formType:c.form,formName:c.name,applicantName:c.person,submissionDate:c.rd,updatedAtTimestamp:c.updated,currentActionCode:c.code,closed:false,actionRequired:false,ackedByAdjudicatorAndCms:true,isPremiumProcessed:false,elisChannelType:'Online',notices:[{type:'Receipt notice',generationDate:'2026-11-05'},{type:'Biometrics appointment notice',generationDate:'2026-11-12'}],evidenceRequests:[],events:caseEventFixtures(c).map(e=>({eventCode:e.eventCode,eventDateTime:e.eventDateTime,createdAtTimestamp:e.eventDateTime}))}};}
async function refresh(){
 if(busy)return;busy=true;render(true);await new Promise(r=>setTimeout(r,850));busy=false;render(true);
 if(state.scenario==='offline')toast('当前离线，保留上次成功同步的数据。');
 else if(state.scenario==='expired')toast('我的账号已同步；家庭账号需要重新登录。');
 else if(state.scenario==='failure')toast('部分案件刷新失败，原有内容已保留。');
 else toast(state.tab==='cases'?'示例案件已刷新。原型未调用 USCIS。':'排期快照已重新载入。可使用“从官网核验”演示验证流程。');
}
function download(name,text,type){const a=document.createElement('a'),url=URL.createObjectURL(new Blob([text],{type}));a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),500);}
async function action(name,value){
 switch(name){
 case 'tab':navigate(value);break;
 case 'case':state.detail=value;render();break;
 case 'back':state.detail=null;render();break;
 case 'accounts':accountSheet();break;
 case 'account-select':state.account=value;closeSheet();render();break;
 case 'manage-accounts':manageAccounts();break;
 case 'remove-account':sheet('移除此账号？','<p class="meta">正式 App 会删除这个账号在本设备的会话、案件缓存及关联 widget 数据。此处仅模拟移除。</p><button class="primary-button" style="background:var(--red)" data-action="confirm-remove" data-value="'+value+'">移除账号</button><button class="text-button" style="width:100%" data-action="manage-accounts">取消</button>');break;
 case 'confirm-remove':state.hiddenAccounts.push(value);if(state.widgetAccount===value)state.widgetAccount='all';if(getCase(state.widgetCase).account===value)state.widgetCase=caseFixtures.find(c=>!state.hiddenAccounts.includes(c.account))?.id||'485';if(state.account===value)state.account='all';closeSheet();render();toast('示例账号已从本次演示移除。');break;
 case 'connect':loginSheet();break;
 case 'reconnect':loginSheet(true);break;
 case 'login-challenge':loginChallenge();break;
 case 'login-mfa':mfaSheet();break;
 case 'login-finish':await finishLogin();break;
 case 'close-sheet':closeSheet();break;
 case 'refresh':await refresh();break;
 case 'retry':state.scenario='normal';document.getElementById('scenario').value='normal';await refresh();break;
 case 'open-updated':state.detail='765';render();break;
 case 'settings':settingsSheet();break;
 case 'theme':state.theme=state.theme==='light'?'dark':'light';persist();render(true);settingsSheet();break;
 case 'profile':profileSheet();break;
 case 'sources':sourcesSheet();break;
 case 'official':officialSheet();break;
 case 'official-finish':await officialFinish();break;
 case 'official-fail':closeSheet();toast('官网暂时无法读取，继续显示上次有效排期。');break;
 case 'profile-history':state.tab='data';state.detail=null;state.dataView='history';state.dataKind=state.profile.kind;state.dataCountry=state.profile.country;state.historyCategory=state.profile.category;state.dataMonth=bulletin.latest;render();break;
 case 'data-view':state.dataView=value;render();break;
 case 'kind':state.dataKind=value;state.historyCategory=value==='family'?'F1':'EB3';render(true);break;
 case 'chart':state.chart=value;render(true);break;
 case 'range':state.range=value;render(true);break;
 case 'month-picker':pickSheet('month');break;
 case 'country-picker':pickSheet('country');break;
 case 'category-picker':pickSheet('category');break;
 case 'month-select':state.dataMonth=value;state.selectedMonth=value;closeSheet();render(true);break;
 case 'country-select':state.dataCountry=value;closeSheet();render(true);break;
 case 'category-select':state.historyCategory=value;closeSheet();render(true);break;
 case 'row-history':state.historyCategory=value;state.dataView='history';state.selectedMonth=state.dataMonth;render();break;
 case 'select-month':state.selectedMonth=value;render(true);break;
 case 'timezone':timezoneSheet();break;
 case 'timezone-select':state.timezone=value;persist();closeSheet();render(true);toast('事件时区已更新；RD 和 PD 保持不变。');break;
 case 'case-options':caseOptions();break;
 case 'pin-case':if(state.pins.includes(state.detail))state.pins=state.pins.filter(x=>x!==state.detail);else state.pins.push(state.detail);closeSheet();toast('案件列表排序已更新。');break;
 case 'notice':sheet(value,'<div class="print-note">此处为虚构通知的详情示意。</div><div class="card" style="margin-top:16px"><div class="list-row"><span>案件</span><span class="value">'+getCase(state.detail).form+'</span></div><div class="list-row"><span>生成日期</span><span class="value">2026/11/05</span></div></div><p class="meta">正式 App 仅在已获取的信息包含对应文件链接和权限时提供文件入口。通知预约时间优先保留通知原文及明确时区。</p>');break;
 case 'raw':sheet('原始 JSON · 虚构示例','<p class="meta">保留原始字段，不把缺失字段解释为 false。</p><pre class="raw-json">'+esc(JSON.stringify(rawCase(),null,2))+'</pre><button class="secondary-button" data-action="copy-json">复制 JSON</button>');break;
 case 'copy-json':try{await navigator.clipboard.writeText(JSON.stringify(rawCase(),null,2));toast('示例 JSON 已复制。');}catch{toast('浏览器未允许复制，可使用导出。');}break;
 case 'export-json':download('uscis-demo-'+state.detail+'.json',JSON.stringify(rawCase(),null,2),'application/json');toast('已导出虚构示例 JSON。');break;
 case 'open-widgets':navigate('widgets');break;
 case 'back-widgets':navigate('cases');break;
 case 'widget-mode':state.widgetMode=value;render(true);break;
 case 'widget-size':state.widgetSize=value;render(true);break;
 case 'widget-case-picker':pickSheet('widget-case');break;
 case 'widget-account-picker':pickSheet('widget-account');break;
 case 'widget-case-select':state.widgetCase=value;closeSheet();render(true);break;
 case 'widget-account-select':state.widgetAccount=value;closeSheet();render(true);break;
 case 'widget-save':toast('配置已应用到预览。不会添加真实系统 widget。');break;
 case 'widget-open':if(state.widgetMode==='all'){state.tab='cases';state.detail=null;state.account=state.widgetAccount;}else{state.tab='cases';state.detail=state.widgetCase;}render();break;
 }
}
document.addEventListener('click',event=>{const target=event.target.closest('[data-action]');if(target)action(target.dataset.action,target.dataset.value);});
document.addEventListener('keydown',event=>{if(event.key==='Escape'&&!overlay.hidden){closeSheet();return;}if(!overlay.hidden&&event.key==='Tab'){const all=[...overlay.querySelectorAll('button,a,input,select,[tabindex="0"]')].filter(el=>!el.disabled);if(!all.length)return;const first=all[0],last=all.at(-1);if(event.shiftKey&&(document.activeElement===first||document.activeElement===overlay.querySelector('.sheet'))){event.preventDefault();last.focus();}else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}}if((event.key==='Enter'||event.key===' ')&&event.target.matches('tr[data-action],circle[role="button"]')){event.preventDefault();action(event.target.dataset.action,event.target.dataset.value);}});
overlay.addEventListener('click',event=>{if(event.target===overlay)closeSheet();});
document.addEventListener('change',event=>{
 const el=event.target;
 if(el.id==='challenge-done')document.getElementById('challenge-continue').disabled=!el.checked;
 if(el.id==='show-pd'){state.showPD=el.checked;render(true);}
 if(el.id==='widget-hide-name'){state.widgetHideName=el.checked;render(true);}
 if(el.id==='widget-n'){const n=Number(el.value);if(Number.isInteger(n)&&n>=1&&n<=3650){state.widgetN=n;render(true);}else{el.value=state.widgetN;toast('目标天数需为 1～3650 的整数。');}}
});
document.addEventListener('submit',event=>{
 if(event.target.id==='profile-form'){event.preventDefault();const fd=new FormData(event.target),pd=String(fd.get('pd')||''),category=String(fd.get('category'));if(!/^\d{4}-\d{2}-\d{2}$/.test(pd)||pd>DEMO_TODAY){document.getElementById('profile-error').textContent='请输入有效日期，PD 不应晚于演示日期 2026-12-02。';return;}state.profile={category,country:String(fd.get('country')),pd,filed:fd.get('filed')==='on',kind:category.startsWith('F')?'family':'employment'};persist();closeSheet();render(true);toast('排期资料已保存。');}
 if(event.target.id==='rename-form'){event.preventDefault();const v=String(new FormData(event.target).get('alias')||'').trim();if(!v){toast('名称不能为空。');return;}state.aliases[state.detail]=v;closeSheet();render(true);toast('案件名称已更新。');}
});
document.querySelectorAll('[data-nav]').forEach(b=>b.addEventListener('click',()=>navigate(b.dataset.nav)));
document.getElementById('scenario').addEventListener('change',event=>{state.scenario=event.target.value;state.tab='cases';state.detail=null;state.hiddenAccounts=[];state.account='all';closeSheet();render();});
document.getElementById('theme-toggle').addEventListener('click',()=>{state.theme=state.theme==='light'?'dark':'light';persist();render(true);});
document.getElementById('reset-demo').addEventListener('click',()=>{state=structuredClone(defaultState);persist();document.getElementById('scenario').value='normal';closeSheet();render();toast('原型已恢复初始状态。');});
let pullStart=null;
app.addEventListener('touchstart',event=>{const sc=event.target.closest('.page-scroll');pullStart=sc&&sc.scrollTop<=0?event.touches[0].clientY:null;},{passive:true});
app.addEventListener('touchend',event=>{if(pullStart!==null&&event.changedTouches[0].clientY-pullStart>85)refresh();pullStart=null;},{passive:true});
document.querySelectorAll('[data-icon]').forEach(el=>el.innerHTML=icon(el.dataset.icon));
render();
SnapshotRepository.load().then(data=>{bulletin=data;render();}).catch(()=>{app.innerHTML='<div class="page-scroll"><div class="empty"><h2>数据快照暂时无法载入</h2><p>请检查网络后重新打开原型。</p><button class="primary-button" onclick="location.reload()">重试</button></div></div>';});

const v01Api={action,getCase,rawCase};
