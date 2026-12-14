'use strict';
// Interactive design only. Shared state and localization are provided by app.js.

function stageIcon(c){return '<span class="case-state-icon '+stageStyles[c.stage].color+'" title="'+esc(c.stageLabel)+'">'+icon(stageStyles[c.stage].icon)+'</span>';}

function mainHeader(title){title=headingCase(title);return '<div class="app-header"><h1>'+title+'</h1><button class="header-settings" data-action="settings" aria-label="'+tr('Settings','设置')+'">'+icon('settings')+'</button></div>';}

function bar(){return '<nav class="tabbar" aria-label="'+tr('Main navigation','主导航')+'">'+[['cases','tray',tr('My cases','我的案件')],['priority','calendar',tr('Priority date','我的排期')],['data','grid',tr('Visa Bulletin','排期总览')],['history','chart',tr('History','历史走势')]].map(([id,ic,title])=>'<button data-action="tab" data-value="'+id+'" class="'+(state.tab===id?'active':'')+'" aria-current="'+(state.tab===id?'page':'false')+'">'+icon(ic)+'<span>'+headingCase(title)+'</span></button>').join('')+'</nav>';}

function displayReceipt(receipt){return state.hidePartialCaseNumber?receipt.slice(0,5)+'••••'+receipt.slice(-4):receipt;}

function receiptMarkup(c,button=false){
 const label=button?tr('Copy full case number','复制完整收件号'):tr('Long press to copy the full receipt number','长按复制完整收件号');
 return '<'+(button?'button':'span')+' class="receipt receipt-copy'+(button?' receipt-copy-button':'')+'" data-receipt-id="'+c.id+'" '+(button?'data-action="copy-receipt" data-value="'+c.id+'" type="button"':'')+' title="'+label+'" aria-label="'+esc(displayReceipt(c.receipt))+' · '+label+'">'+esc(displayReceipt(c.receipt))+(button?icon('copy'):'')+'</'+(button?'button':'span')+'>';
}

function receiptMenu(id){
 const c=getCase(id);
 sheet(tr('Receipt number','收件号'),'<div class="receipt-menu-number">'+esc(displayReceipt(c.receipt))+'</div><button class="secondary-button" data-action="copy-receipt" data-value="'+id+'">'+icon('copy')+tr('Copy full receipt number','复制完整收件号')+'</button>');
}

async function copyReceipt(id){
 const receipt=getCase(id).receipt;
 try{await navigator.clipboard.writeText(receipt);const button=app.querySelector('.receipt-heading .receipt-copy-button');if(button){let hint=button.parentElement.querySelector('.copied-hint');if(!hint){hint=document.createElement('span');hint.className='copied-hint';hint.setAttribute('role','status');button.after(hint);}hint.textContent=tr('Copied','已复制');setTimeout(()=>hint.remove(),2000);}else toast(tr('Copied','已复制'));}
 catch{sheet(tr('Copy receipt number','复制收件号'),'<p class="meta">'+tr('Select and copy the full number below.','请选择并复制下方完整号码。')+'</p><p class="receipt-manual-copy">'+esc(receipt)+'</p>');}
}

function statusPill(text,tone='neutral',dot=true){return '<span class="status-pill tone-'+tone+(dot?' with-dot':'')+'">'+esc(text)+'</span>';}

function eventStyle(code){
 if(['FTA0','FTA1','FSA0','FNB'].includes(code))return {label:tr('Bg Checks','背景检查'),tone:'purple'};
 if(['FJ','FI','IM'].includes(code))return {label:tr('Interview','面试'),tone:'blue'};
 if(code==='HG')return {label:tr('Post-Interview','面试后审理'),tone:'teal'};
 if(['SA','DA','IEA'].includes(code))return {label:tr('Approved','已批准'),tone:'green'};
 if(['EA','IFA'].includes(code))return {label:tr('Denied','未批准'),tone:'red'};
 if(['IKA','FBA','FBB'].includes(code))return {label:tr('RFE','补件'),tone:'amber'};
 if(code==='SILENT_UPDATE')return {label:tr('Record update','记录更新'),tone:'teal'};
 if(['RD','IAF'].includes(code))return {label:tr('Filed','已收件'),tone:'blue'};
 return {label:tr('Other event','其他事件'),tone:'neutral'};
}

function movementMarkup(value,stable=false){
 if(stable)return '<span class="movement-badge stable-movement '+(value.cls||'neutral')+'">'+esc(value.text)+'</span>';
 return /^[+−-]\d/.test(value.text)?'<span class="movement-badge '+value.cls+'">'+esc(value.text)+'</span>':'<span class="delta '+value.cls+'">'+esc(value.text)+'</span>';
}

function compactMonth(value){return currentLanguage()==='zh'?value.replace('-',' / '):new Intl.DateTimeFormat('en-US',{month:'short',year:'numeric',timeZone:'UTC'}).format(new Date(value+'-01T12:00:00Z'));}

function bulletinFilters(history=false){
 return '<div class="bulletin-controls unified-controls">'+chartSelector()+'<div class="filter-row compact-filters unified-filters">'+kindSelector()+(history?'':'<button class="filter-select" data-action="month-picker" aria-label="'+tr('Bulletin month: ','公告月份：')+fmtMonth(state.dataMonth)+'"><span>'+compactMonth(state.dataMonth)+'</span>'+icon('down')+'</button>')+'<button class="filter-select" data-action="country-picker" aria-label="'+tr('Country: ','国家：')+countryNames[state.dataCountry]+'"><span>'+shortCountry(state.dataCountry)+'</span>'+icon('down')+'</button></div></div>';
}

function kindSelector(){const label=state.dataKind==='employment'?tr('Employment','职业移民'):tr('Family','亲属移民');return '<button class="filter-select" data-action="kind-picker" aria-label="'+tr('Immigration type: ','移民类型：')+label+'"><span>'+label+'</span>'+icon('down')+'</button>';}

function chartSelector(){return '<div class="segmented chart-control">'+[['a',tr('A · Final action','表 A · 最终裁定'),tr('A · Final','表 A')],['b',tr('B · Filing dates','表 B · 递交申请'),tr('B · Filing','表 B')]].map(([v,label,short])=>'<button data-action="chart" data-value="'+v+'" class="'+(state.chart===v?'active':'')+'" aria-label="'+label+'"><span class="chart-label-full">'+label+'</span><span class="chart-label-short">'+short+'</span></button>').join('')+'</div>';}

function timelineItem(time,code,title,description,extra){
 const style=eventStyle(code),codeText=code==='SILENT_UPDATE'?tr('Silent update','静默更新'):code;
 return '<article class="timeline-item"><span class="timeline-dot"></span><div class="event-top"><h3>'+title+'</h3><span class="event-code '+(code==='SILENT_UPDATE'?'silent':'')+'">'+codeText+'</span></div><div class="event-tag-row">'+statusPill(style.label,style.tone,false)+'<span class="event-time">'+(code==='RD'?fmtDate(time):fmtTime(time))+'</span></div><p>'+description+'</p></article>';
}

function stageProgress(c){
 const order=['filed','checks','interview','postInterview','decision'],index=c.stage==='rfe'?1:c.stage==='approved'||c.stage==='denied'?4:order.indexOf(c.stage);
 return '<div class="case-progress '+(c.stage==='rfe'?'attention':c.stage==='denied'?'denied':c.stage==='approved'?'approved':'')+'" style="--stage-progress:'+Math.max(0,index)*.25+';--progress-color:var('+(c.stage==='rfe'?'--attention':c.stage==='denied'?'--red':c.stage==='approved'?'--green':'--accent')+')" aria-label="'+tr('Recorded case stages, not a completion estimate','已记录阶段，不表示完成比例')+'">'+order.map((st,i)=>'<div style="--step-index:'+i+'" class="'+(i<index?'done':i===index?'current':'')+'">'+(c.stage==='rfe'&&i===index?'<i class="attention-node">'+icon('warning')+'</i>':'<i></i>')+'<span>'+([tr('Filed','收件'),tr('Checks','背景检查'),tr('Interview','面试'),tr('Review','面试后'),tr('Decision','决定')][i])+'</span></div>').join('')+'</div>';
}

// Browser approximation only. Native screens use NavigationStack/UINavigationBar.
function installPreviewNavigation(){
 const scroll=app.querySelector('.page-scroll');
 const heading=scroll?.querySelector('.app-header h1,.receipt-heading h1');
 if(!heading||state.onboarding)return;
 const title=heading.textContent;
 const action=scroll.querySelector('[data-action="settings"],[data-action="case-options"]')?.outerHTML||'';
 const nav=document.createElement('nav');nav.className='preview-navigation';nav.setAttribute('aria-label',tr('Page navigation','页面导航'));
 nav.innerHTML=(state.detail?'<button class="preview-back" data-action="back" aria-label="'+tr('Back','返回')+'">'+icon('back')+'</button>':'<span class="preview-navigation-spacer"></span>')+'<span class="preview-navigation-title">'+esc(title)+'</span>'+action;
 app.prepend(nav);
 const update=()=>{const collapsed=scroll.scrollTop>heading.offsetTop+heading.offsetHeight-56;nav.classList.toggle('is-collapsed',collapsed);nav.querySelector('.preview-navigation-title').setAttribute('aria-hidden',String(!collapsed));};
 scroll.addEventListener('scroll',update,{passive:true});update();
}

function headingCase(text){
 if(currentLanguage()==='zh')return text;
 const minor=new Set(['a','an','the','and','but','or','nor','for','of','to','at','by','in','on','per','with','from']);
 return text.split(' ').map((word,i,all)=>minor.has(word.toLowerCase())&&i>0&&i<all.length-1?word.toLowerCase():word.charAt(0).toUpperCase()+word.slice(1)).join(' ');
}
function numericMockDate(value){return value?new Intl.DateTimeFormat(locale(),{year:'numeric',month:'2-digit',day:'2-digit',timeZone:'UTC'}).format(new Date(value.slice(0,10)+'T12:00:00Z')):tr('Not provided','未提供');}
function uscisPublishedOn(month){return bulletin.historyMetadata?.months?.[month]?.uscis?.publishedOn||(typeof previewUscisDates!=='undefined'?previewUscisDates[month]:undefined);}
function publishedLabel(month){const date=uscisPublishedOn(month);return tr('USCIS Published: ','USCIS 发布于：')+(date?numericMockDate(date):tr('Not provided','未提供'));}


// The approved case-status card is reused in widgets, My Cases and detail.
function caseStatusCardMarkup(c,{showDates=true,showProgress=true,description='',copyable=false,copyButton=false}={}){
 const tint={blue:'--accent',green:'--green',red:'--red',amber:'--attention'}[stageStyles[c.stage].color]||'--accent';
 return '<div class="widget-summary reference-status combined-status'+(showDates?'':' without-dates')+'" style="--reference-color:var('+tint+')"><div class="combined-status-top">'+stageIcon(c)+'<div><span class="widget-receipt">'+(copyable?receiptMarkup(c):esc(displayReceipt(c.receipt)))+(copyButton?'<button class="detail-receipt-copy" data-action="copy-receipt" data-value="'+c.id+'" aria-label="'+tr('Copy full case number','复制完整收件号')+'">'+icon('copy')+'</button>':'')+'</span><div class="widget-primary-line"><strong>'+esc(c.form)+'</strong><em class="widget-days">'+days(c.rd)+' '+tr('Days','天')+'</em></div><span class="widget-current-status">'+esc(c.status)+'</span></div></div>'+(showProgress?stageProgress(c):'')+(showDates?'<div class="widget-date-facts"><span>'+tr('Filed: ','受理：')+'<b>'+fmtDate(c.rd,true)+'</b></span><span>'+tr('Updated: ','更新：')+'<b>'+fmtDate(c.updated,true)+'</b></span></div>':'')+(description?'<p class="widget-official-description">'+esc(description)+'</p>':'')+'</div>';
}
