'use strict';

// v0.4: compact layouts and bilingual interaction design. Still a browser mock.
const tr = (en, zh) => currentLanguage()==='zh' ? zh : en;
const zhCategories={...categoryNames}, zhCountries={...countryNames};
const englishCategories={EB1:'EB-1',EB2:'EB-2',EB3:'EB-3 Skilled',EW:'Other workers',EB4:'EB-4',EB4_RW:'Religious workers',EB5_UNRESERVED:'EB-5 Unreserved',EB5_UNRESERVED_I5_R5:'EB-5 Unreserved',EB5_NON_REGIONAL_CENTER:'EB-5 Non-regional',EB5_REGIONAL_CENTER:'EB-5 Regional',EB5_TEA_REGIONAL_PILOT:'EB-5 TEA / Regional',EB5_RURAL:'EB-5 Rural',EB5_HIGH_UNEMPLOYMENT:'EB-5 High unemployment',EB5_INFRASTRUCTURE:'EB-5 Infrastructure',F1:'F1',F2A:'F2A',F2B:'F2B',F3:'F3',F4:'F4'};
const englishCountries={CN:'China · mainland born',IN:'India',MX:'Mexico',PH:'Philippines',ROW:'Rest of world',VN:'Vietnam',SV_GT_HN:'El Salvador / Guatemala / Honduras'};
const stageStyles={
 filed:{icon:'document',color:'blue',en:'Filed',zh:'已收件',code:'IAF'},
 checks:{icon:'shield',color:'blue',en:'Background checks',zh:'背景检查',code:'FTA0'},
 interview:{icon:'users',color:'blue',en:'Interview',zh:'面试',code:'FJ'},
 postInterview:{icon:'clock',color:'blue',en:'Post-interview',zh:'面试后审理',code:'HG'},
 approved:{icon:'checkcircle',color:'green',en:'Approved',zh:'已批准',code:'SA'},
 denied:{icon:'x',color:'red',en:'Denied',zh:'未批准',code:'EA'},
 rfe:{icon:'warning',color:'amber',en:'Evidence requested',zh:'需要补件',code:'IKA'}
};
const legacyAction=v01Api.action,legacyGetCase=v01Api.getCase,legacyRawCase=v01Api.rawCase;
const shortCountry=country=>country==='CN'?tr('China','中国大陆'):country==='ROW'?tr('Rest of world','其他国家'):countryNames[country]||country;
const accountName=id=>id==='all'?tr('All accounts','全部账号'):id==='self'?tr('My account','我的账号'):tr('Family account','家庭账号');
const locale=()=>currentLanguage()==='zh'?'zh-CN':'en-US';
const caseStages={'485':'checks','765':'filed','131':'filed','485j':'filed','family485':'interview','family765':'approved'};
Object.assign(defaultState,{hidePartialCaseNumber:false,language:'system',onboarded:false,onboarding:true,scenario:'empty',profileConfigured:false,historyLimit:12});
state={...state,...{hidePartialCaseNumber:false,language:'system',onboarded:false,onboarding:true,scenario:'empty',profileConfigured:false,historyLimit:12}};
try{const saved=JSON.parse(localStorage.getItem('uscis-design-v02')||'null');if(saved){state={...state,...saved,profile:{...defaultState.profile,...saved.profile},onboarding:!saved.onboarded,scenario:saved.connected?'normal':'empty'};}}
catch{}
function currentLanguage(){
 if(state.language==='en'||state.language==='zh')return state.language;
 const langs=navigator.languages?.length?navigator.languages:[navigator.language||'en'];
 return String(langs[0]||'en').toLowerCase().startsWith('zh')?'zh':'en';
}
function localizeResources(){
 Object.assign(categoryNames,currentLanguage()==='zh'?zhCategories:englishCategories);
 Object.assign(countryNames,currentLanguage()==='zh'?zhCountries:englishCountries);
 accounts.forEach(a=>a.name=accountName(a.id));
 document.documentElement.lang=locale();
 document.getElementById('theme-toggle').setAttribute('aria-label',tr('Toggle appearance','切换外观'));document.getElementById('reset-demo').setAttribute('aria-label',tr('Restart prototype','重置原型'));
}
function activeAccounts(){return state.scenario==='empty'?[]:accounts.filter(a=>!state.hiddenAccounts.includes(a.id));}
function persist(){try{localStorage.setItem('uscis-design-v02',JSON.stringify({theme:state.theme,language:state.language,hidePartialCaseNumber:state.hidePartialCaseNumber,profile:state.profile,profileConfigured:state.profileConfigured,timezone:state.timezone,onboarded:state.onboarded,connected:state.scenario!=='empty'}));}catch{}}
function fmtDate(value,short=false){
 if(value==='C')return tr('Current','无排期限制');if(value==='U')return tr('Unavailable','不可用');if(!value)return tr('Not provided','未提供');
 const [y,m,d]=value.slice(0,10).split('-');
 if(currentLanguage()==='zh')return short?y+'/'+m+'/'+d:y+'年'+Number(m)+'月'+Number(d)+'日';
 return new Intl.DateTimeFormat('en-US',{year:'numeric',month:'short',day:'numeric',timeZone:'UTC'}).format(new Date(value.slice(0,10)+'T12:00:00Z'));
}
function fmtTime(value){return new Intl.DateTimeFormat(locale(),{timeZone:state.timezone,month:'short',day:'numeric',hour:'numeric',minute:'2-digit',hourCycle:'h23'}).format(new Date(value));}
function fmtMonth(value){if(currentLanguage()==='zh')return value.slice(0,4)+'年'+Number(value.slice(5,7))+'月';return new Intl.DateTimeFormat('en-US',{month:'long',year:'numeric',timeZone:'UTC'}).format(new Date(value+'-01T12:00:00Z'));}
function validDate(value){if(!/^\d{4}-\d{2}-\d{2}$/.test(value))return false;const d=new Date(value+'T12:00:00Z');return Number.isFinite(d.getTime())&&d.toISOString().slice(0,10)===value;}
function earlier(pd,date){return !!pd&&(date==='C'||(!!date&&date!=='U'&&pd<date));}
function movement(month,kind,chart,cat,country){
 const now=cutoff(month,kind,chart,cat,country),prev=cutoff(monthBefore(month),kind,chart,cat,country);
 if(now==null||prev==null)return {text:tr('No comparison','无可比数据'),cls:''};
 if(now===prev)return {text:tr('Unchanged','无变化'),cls:''};
 if(now==='C')return {text:tr('Now current','转为无排期'),cls:'advance'};
 if(now==='U')return {text:tr('Now unavailable','转为不可用'),cls:'retrogress'};
 if(prev==='C'||prev==='U')return {text:tr('From '+prev,'由 '+prev+' 转为日期'),cls:''};
 const delta=days(prev,now);return {text:(delta>0?'+':'−')+Math.abs(delta)+tr(' days',' 天'),cls:delta>0?'advance':'retrogress'};
}
function filingRule(month,kind,category,country){return bulletin.uscisChartExceptions?.[month]?.[kind]?.[category]?.[country]??bulletin.uscisCharts?.[month]?.[kind];}
function pdStatus(){
 const p=state.profile,month=DEMO_TODAY.slice(0,7),a=cutoff(month,p.kind,'a',p.category,p.country),b=cutoff(month,p.kind,'b',p.category,p.country),rule=filingRule(month,p.kind,p.category,p.country);
 if(!state.profileConfigured||!validDate(p.pd||''))return {text:tr('Set Up Your Priority Date','设置优先日期'),detail:tr('Add your profile in Settings.','在设置中填写排期资料。'),tone:'blue'};
 if(earlier(p.pd,a))return {text:tr(earlier(p.pd,b)?'Tables A and B Are Current':'Table A Is Current',earlier(p.pd,b)?'表 A、B 都已排到':'表 A 已排到'),detail:tr('Your date meets the final action cutoff. Filing and approval can proceed when all other requirements are met.','已满足最终裁定日期条件；满足其他要求后，可递交并可获审批。'),tone:'green'};
 if(earlier(p.pd,b)){
  if(rule==='dates_for_filing')return {text:tr('Table B Is Current','表 B 已排到'),detail:tr('Table B is open this month. You can submit Form I-485 if you meet the other requirements; approval awaits Table A.','本月表 B 开放，满足其他条件即可递交 I-485；审批仍需等待表 A。'),tone:'blue'};
  if(rule==='final_action')return {text:tr('Table B Is Current, but Closed for Filing','表 B 已排到，但本月不开放'),detail:tr('Table B does not allow a new I-485 filing this month. Already-filed applications can remain pending.','本月不能依据表 B 新递交 I-485；已递交的申请可继续等待审理。'),tone:'blue'};
  return {text:tr('Table B Is Current · Filing Rule Unconfirmed','表 B 已排到 · 用表规则未确认'),detail:tr('Confirm the current USCIS filing-chart rule before filing.','递交前请确认本月 USCIS 用表规则。'),tone:'blue'};
 }
 return {text:tr(!a||!b||a==='U'||b==='U'?'Dates Are Not Available':'Your Priority Date Is Not Current',!a||!b||a==='U'||b==='U'?'排期数据暂不可用':'优先日尚未排到'),detail:tr('Wait for the applicable cutoff dates to advance.','请等待适用截止日期前进。'),tone:'amber'};
}

function getCase(id){
 const c=legacyGetCase(id);let stage=caseStages[c.id]||'filed';
 if(state.scenario==='rfe'&&c.id==='485')stage='rfe';
 if(state.scenario==='stages'){if(c.id==='131')stage='postInterview';if(c.id==='485j')stage='denied';}
 const status=stageStyles[stage],statusText={
 filed:tr('Case was received','申请已收到'),
 checks:tr('Case is being actively reviewed','案件正在处理中'),
 interview:tr('Interview was scheduled','面试已安排'),
 postInterview:tr('Interview completed; review continues','面试已完成，等待决定'),
 approved:tr('Case was approved','案件已批准'),
 denied:tr('Case was denied','案件未获批准'),
 rfe:tr('Request for initial evidence was sent','已发出初次补件请求')
 }[stage];
 return {...c,stage,code:status.code,status:statusText,english:statusText,name:({ 'I-485':tr('Adjustment of status','调整身份申请'),'I-765':tr('Employment authorization','工作许可申请'),'I-131':tr('Travel document','旅行文件申请'),'I-485J':tr('Job offer confirmation','工作确认申请')}[c.form]||c.name),stageLabel:tr(status.en,status.zh)};
}













function kindSheet(){
 sheet(tr('Immigration type','移民类型'),'<div class="card">'+[['employment',tr('Employment','职业移民')],['family',tr('Family','亲属移民')]].map(([v,label])=>'<button class="list-row" style="width:100%" data-action="kind-select" data-value="'+v+'"><span>'+label+'</span>'+(state.dataKind===v?icon('check'):'')+'</button>').join('')+'</div>');
}






















function accountSheet(){sheet(tr('Account filter','账号筛选'),'<div class="card">'+[['all',tr('All accounts','全部账号')],...activeAccounts().map(a=>[a.id,accountName(a.id)])].map(([v,label])=>'<button class="list-row" style="width:100%" data-action="account-select" data-value="'+v+'"><span>'+label+'</span>'+(state.account===v?icon('check'):'')+'</button>').join('')+'</div>');}
function manageAccounts(){sheet(tr('USCIS accounts','USCIS 账号'),'<div class="card">'+activeAccounts().map(a=>'<div class="account-manage-row"><span class="avatar">'+a.initials+'</span><div><strong>'+accountName(a.id)+'</strong><div class="meta">'+a.person+' · '+a.email+'</div></div><button class="account-remove" data-action="remove-account" data-value="'+a.id+'">'+tr('Remove','移除')+'</button></div>').join('')+'</div><button class="primary-button" style="margin-top:16px" data-action="connect">'+tr('Add USCIS account','添加 USCIS 账号')+'</button>');}
function languageSheet(){sheet(tr('Language','语言'),'<div class="card">'+[['system',tr('Follow system','跟随系统')],['en','English'],['zh','简体中文']].map(([v,label])=>'<button class="list-row" style="width:100%" data-action="language-select" data-value="'+v+'"><span>'+label+'</span>'+(state.language===v?icon('check'):'')+'</button>').join('')+'</div><p class="meta">'+tr('English is used when your system language isn’t supported.','系统语言未受支持时使用英文。')+'</p>');}
function settingsSheet(focus=false){
 const row=(label,value,action)=>'<button class="list-row" style="width:100%" data-action="'+action+'"><span>'+label+'</span><span class="value blue">'+value+'</span></button>';
 sheet(tr('Settings','设置'),'<div class="section-label">'+tr('Accounts','账号')+'</div><div class="card">'+row(tr('Show Cases From','案件显示范围'),accountName(state.account),'accounts')+row(tr('USCIS Accounts','USCIS 账号'),activeAccounts().length+'','manage-accounts')+'</div><div class="section-label" id="priority-settings-heading">'+tr('Priority Profile','排期资料')+'</div><div class="card inline-priority-profile">'+profileForm(false)+'</div><div class="section-label">'+tr('Preferences','偏好')+'</div><div class="card">'+row(tr('Language','语言'),state.language==='system'?tr('System','跟随系统'):state.language==='en'?'English':'简体中文','language-picker')+row(tr('Time Zone','时区'),state.timezone.replace('America/',''),'timezone')+'<label class="switch-row"><span>'+tr('Hide Partial Case Number','部分隐藏收件号')+'</span>'+switchMarkup({id:'hide-partial-case-number',label:tr('Hide Partial Case Number','部分隐藏收件号'),checked:state.hidePartialCaseNumber})+'</label></div><div class="section-label">'+tr('Widgets','小组件')+'</div><p class="meta">'+tr('Add and configure widgets from the Home Screen or Lock Screen widget gallery.','请在主屏幕或锁屏的小组件库中添加和配置小组件。')+'</p>');
 if(focus)document.getElementById('priority-settings-heading')?.scrollIntoView({block:'start'});
}

function loginSheet(reconnect=false){sheet(reconnect?tr('Reconnect USCIS','重新连接 USCIS'):tr('Sign in to USCIS','登录 USCIS'),'<span class="demo-label">'+icon('lock')+tr('Prototype · Don’t enter real credentials','原型演示 · 请勿输入真实凭证')+'</span><div class="login-origin">'+icon('lock')+'myaccount.uscis.gov/sign-in</div><div class="official-preview"><span class="official-label">USCIS</span><h3>Sign in</h3><p>'+tr('Complete sign-in and verification on the official USCIS page. The app then opens My USCIS and syncs your cases automatically.','在 USCIS 官网完成登录与验证后，App 自动进入 My USCIS 并同步案件。')+'</p></div><p class="meta">'+tr('The app reuses this account’s saved browser profile. USCIS may still require sign-in or verification.','App 会复用此账号保存的浏览器状态；USCIS 仍可能要求登录或验证。')+'</p><button class="primary-button" data-action="login-mfa">'+tr('Simulate sign-in & MFA','模拟登录与 MFA')+'</button><button class="secondary-button" style="margin-top:10px" data-action="login-challenge">'+tr('Simulate website challenge','模拟网站验证')+'</button>');}
function loginChallenge(){sheet(tr('Website verification','网站验证'),'<div class="login-origin">'+icon('lock')+'myaccount.uscis.gov</div><div class="official-preview"><h3>Verify you are human</h3><p>'+tr('This is a simulated challenge flow. No verification is sent to USCIS.','此处仅演示流程，不会向 USCIS 提交验证。')+'</p><label class="switch-row"><span>'+tr('Completed (simulation)','已完成（模拟）')+'</span>'+switchMarkup({id:'challenge-done',label:tr('Completed (simulation)','已完成（模拟）')})+'</label></div><button class="primary-button" id="challenge-continue" data-action="login-finish" disabled>'+tr('Continue','继续')+'</button>');}
function mfaSheet(){sheet(tr('Two-step verification','多因素验证'),'<div class="login-origin">'+icon('lock')+'myaccount.uscis.gov/auth</div><div class="official-preview"><h3>Two-step verification</h3><p>'+tr('Finish MFA on this USCIS page before My USCIS opens. This prototype does not collect a code.','请先在此 USCIS 页面完成 MFA，完成后才进入 My USCIS。本原型不收集验证码。')+'</p></div><button class="primary-button" data-action="login-finish">'+tr('Simulate completed MFA','模拟 MFA 已完成')+'</button>');}
async function finishLogin(){sheet(tr('Connecting','正在连接'),'<p class="meta">'+tr('Opening your My USCIS case list and syncing demonstration cases automatically…','正在自动进入 My USCIS 案件列表并同步示例案件…')+'</p><div class="skeleton"></div>');await new Promise(r=>setTimeout(r,550));state.scenario='normal';state.hiddenAccounts=[];state.account='all';state.tab='cases';persist();closeSheet();render();toast(tr('Demo account connected.','示例账号已连接。'));}
function sourcesSheet(){sheet(tr('Data sources','数据来源'),'<p class="meta">'+tr('Fixed design snapshot. Cases and authentication are simulated.','固定设计快照。案件与登录均为模拟。')+'</p><div class="card">'+[[tr('Bulletin month','排期月份'),bulletin.latest],[tr('Snapshot date','快照日期'),bulletin.snapshot],[tr('History coverage','历史覆盖'),'2015-10 — 2026-12'],[tr('USCIS filing chart','USCIS 用表'),tr('December not included','缺少 12 月规则')]].map(([k,v])=>'<div class="list-row"><span>'+k+'</span><span class="value">'+v+'</span></div>').join('')+'</div><a class="text-button" style="display:block" href="https://travel.state.gov/content/travel/en/legal/visa-law0/visa-bulletin.html" target="_blank" rel="noopener">'+tr('Department of State · Visa Bulletin','国务院官方排期')+'</a><a class="text-button" style="display:block" href="https://www.uscis.gov/visabulletininfo" target="_blank" rel="noopener">'+tr('USCIS · Filing chart selection','USCIS 当月用表')+'</a><a class="text-button" style="display:block" href="https://github.com/armanckeser/visa-bulletin-data" target="_blank" rel="noopener">armanckeser/visa-bulletin-data · CC0</a>');}
function officialSheet(){sheet(tr('Verify Official Website','验证官方网站'),'<div class="login-origin">'+icon('lock')+'travel.state.gov / uscis.gov</div><div class="print-note">'+tr('Design simulation. No website is loaded here.','设计演示，此处不会加载官网。')+'</div><div class="official-preview"><h3>'+tr('Complete the Website Verification','请完成网站验证')+'</h3><p>'+tr('Opening this browser does not cancel the refresh. After verification, all three date tabs share the saved update, even before R2 catches up.','弹出浏览器不会取消刷新。验证完成后，三个排期 Tab 共用保存的更新，不必等待 R2 同步。')+'</p></div><button class="primary-button" data-action="official-finish">'+tr('Simulate completed verification','模拟完成官网核验')+'</button><button class="text-button" data-action="official-fail">'+tr('Simulate Website Block','模拟网站封锁')+'</button>');}
async function officialFinish(){closeSheet();toast(tr('Simulation complete. No data was downloaded or uploaded.','演示已完成，没有下载或上传数据。'));}
function timezoneSheet(){sheet(tr('Event time zone','事件显示时区'),'<div class="card">'+[['America/Los_Angeles',tr('Pacific time','太平洋时间')],['America/Denver',tr('Mountain time','山地时间')],['America/Chicago',tr('Central time','中部时间')],['America/New_York',tr('Eastern time','东部时间')],['Pacific/Honolulu',tr('Hawaii time','夏威夷时间')],['UTC','UTC']].map(([v,label])=>'<button class="list-row" style="width:100%" data-action="timezone-select" data-value="'+v+'"><span>'+label+'</span>'+(state.timezone===v?icon('check'):'')+'</button>').join('')+'</div><p class="meta">'+tr('Receipt and priority dates do not shift with time zones.','RD 与 PD 不随时区变化。')+'</p>');}

function pickSheet(type){
 let title='',values=[],current='',action='';
 if(type==='month'){title=tr('Bulletin month','公告月份');values=Object.keys(bulletin.months).sort().reverse().map(v=>[v,fmtMonth(v)]);current=state.dataMonth;action='month-select';}
 if(type==='country'){title=tr('Country / chargeability','国家／归属地');values=['CN','IN','MX','PH','ROW'].map(v=>[v,countryNames[v]]);current=state.dataCountry;action='country-select';}
 if(type==='category'){title=tr('Visa category','签证类别');values=sortedCategories(bulletin.months[state.dataMonth]?.[state.dataKind+'_'+state.chart]||{}).map(v=>[v,categoryNames[v]||v]);current=state.historyCategory;action='category-select';}
 if(type==='widget-case'){title=tr('Select case','选择案件');values=caseFixtures.filter(c=>!state.hiddenAccounts.includes(c.account)).map(c=>[c.id,c.form+' · '+c.person]);current=state.widgetCase;action='widget-case-select';}
 if(type==='widget-account'){title=tr('Account filter','账号范围');values=[['all',accountName('all')],...activeAccounts().map(a=>[a.id,accountName(a.id)])];current=state.widgetAccount;action='widget-account-select';}
 sheet(title,'<div class="card">'+values.map(([v,label])=>'<button class="list-row" style="width:100%;text-align:left" data-action="'+action+'" data-value="'+v+'"><span>'+esc(label)+'</span>'+(current===v?icon('check'):'')+'</button>').join('')+'</div>');
}


function rawCase(){const c=getCase(state.detail);return {prototype:true,description:'Fictional demonstration',data:{receiptNumber:c.receipt,formType:c.form,formName:c.name,applicantName:c.person,submissionDate:c.rd,updatedAtTimestamp:c.updated,currentActionCode:c.code,closed:['approved','denied'].includes(c.stage),actionRequired:c.stage==='rfe',ackedByAdjudicatorAndCms:true,isPremiumProcessed:false,elisChannelType:'Online',notices:[{type:'Receipt notice',generationDate:'2026-11-05'}],evidenceRequests:c.stage==='rfe'?[{type:'Initial evidence',status:'Pending'}]:[],events:caseEventFixtures(c).map(e=>({eventCode:e.eventCode,eventDateTime:e.eventDateTime,createdAtTimestamp:e.eventDateTime}))}};}
const toastTranslations={'原型已恢复初始状态。':'Prototype reset.','示例 JSON 已复制。':'Demo JSON copied.','浏览器未允许复制，可使用导出。':'Clipboard unavailable. Use Export JSON.','已导出虚构示例 JSON。':'Fictional JSON exported.','案件列表排序已更新。':'Case order updated.','事件时区已更新；RD 和 PD 保持不变。':'Time zone updated. RD and PD stay unchanged.','配置已应用到预览。不会添加真实系统 widget。':'Preview saved. No system widget was added.','目标天数需为 1～3650 的整数。':'Enter a whole number from 1 to 3650.','示例账号已从本次演示移除。':'Demo account removed.','官网暂时无法读取，继续显示上次有效排期。':'Official source unavailable. Keeping the last valid snapshot.'};
const originalToast=toast;
function localizedToast(text){return originalToast(currentLanguage()==='en'?(toastTranslations[text]||text):text);}
toast=localizedToast;
async function refresh(){if(busy||state.onboarding)return;if(state.scenario==='expired'){loginSheet(true);return;}busy=true;render(true);await new Promise(r=>setTimeout(r,650));busy=false;render(true);toast(state.scenario==='offline'?tr('Offline. Keeping your saved data.','当前离线，保留上次数据。'):tr('Demo refreshed. No USCIS request was sent.','演示已刷新，未向 USCIS 发送请求。'));}
function render(keepScroll=false){
 const scroll=keepScroll?app.querySelector('.page-scroll')?.scrollTop||0:0;localizeResources();
 document.querySelector('.device').classList.toggle('dark',state.theme==='dark');
 document.getElementById('theme-toggle').innerHTML=icon(state.theme==='dark'?'sun':'moon');
 const screen=state.onboarding?'onboarding':state.detail?'detail':state.tab;
 let content='';
 if(!bulletin)content='<div class="skeleton big"></div><div class="skeleton"></div>';
 else if(state.onboarding)content=onboardingPage();
 else if(state.detail)content=detailPage();
 else content=({cases:casesPage,priority:priorityPage,data:dataPage,history:historyPage,widgets:widgetsPage}[state.tab]||casesPage)();
 app.innerHTML='<div class="page-scroll page-'+screen+'" id="page-scroll">'+(busy?'<div class="loading-bar" role="progressbar" aria-label="'+tr('Refreshing','正在刷新')+'"></div>':'')+content+'</div>'+(!state.onboarding&&state.tab!=='widgets'?bar():'');
 if(currentLanguage()==='en')app.querySelectorAll('h1,h2,h3,.section-label').forEach(el=>{el.textContent=headingCase(el.textContent);});
 if(keepScroll)app.querySelector('.page-scroll').scrollTop=scroll;
 installPreviewNavigation();
 if(screen==='widgets')fitWidgetPreviews();
 document.querySelectorAll('[data-nav]').forEach(b=>{b.classList.toggle('selected',state.onboarding?b.dataset.nav==='onboarding':b.dataset.nav===state.tab);});
 const navNames={cases:tr('My cases','我的案件'),priority:tr('My priority date','我的排期'),data:tr('Visa Bulletin','排期总览'),history:tr('History','历史走势'),widgets:tr('Widgets','小组件'),onboarding:tr('First launch','首次使用')};
 document.querySelectorAll('[data-nav] .nav-label').forEach(el=>{el.textContent=navNames[el.parentElement.dataset.nav];});
 const caption=document.getElementById('stage-caption');if(caption)caption.textContent=tr('Readable iOS interaction preview','易读 iOS 交互预览');
 const notes={cases:[tr('Only what matters.','只留重要信息。'),tr('Larger text, generous insets and a clear case status. Account filters live in Settings.','更大的字体、充足留白与清晰的案件状态。账号筛选放在设置。')],priority:[tr('Your dates, clearly.','你的排期，清晰呈现。'),tr('Your profile, A/B dates and filing-chart status with room to read.','个人资料、A/B 表日期与用表状态，保留阅读空间。')],data:[tr('The table comes first.','先看到排期表。'),tr('Readable filters and cutoff dates. Scroll to see every category.','清晰的筛选与截止日期，滚动查看所有类别。')],history:[tr('History gets its own space.','历史走势独立呈现。'),tr('A dedicated tab with inherited category and country defaults.','独立 Tab，自动带入个人类别和国家。')],widgets:[tr('A glance at your progress.','一眼看到进展。'),tr('System widget sizes and case-specific configurations.','系统尺寸和按案件配置。')]};
 const note=state.onboarding?[tr('Set it once. Use it everywhere.','填写一次，全局适用。'),tr('Visa category and birthplace become the defaults for priority dates, bulletin and history.','签证类别和出生地用于个人排期、总览和历史默认值。')]:notes[state.tab]||notes.cases;
 document.getElementById('review-title').textContent=note[0];document.getElementById('review-copy').textContent=note[1];
 const scenarioEl=document.getElementById('scenario');if(scenarioEl)scenarioEl.value=state.scenario;
}
function navigate(tab){closeSheet();if(tab==='onboarding'){state.onboarding=true;}else{state.onboarding=false;state.tab=tab;state.detail=null;}render();}
async function action(name,value){
 switch(name){
 case 'case-sort':caseSortSheet();return;
 case 'profile':settingsSheet(true);return;
 case 'refresh-dates':officialSheet();return;
 case 'official-fail':sheet(tr('Official Website Unavailable','官方网站暂不可用'),'<p class="meta">'+tr('The website blocked this connection. Your saved dates are unchanged. Try later or pull to refresh in Visa Bulletin to load the public dataset.','网站阻止了此次连接，已保存的排期未更改。请稍后重试，或在签证公告页下拉刷新以加载公开数据集。')+'</p><button class="primary-button" data-action="close-sheet">'+tr('Done','完成')+'</button>');return;
 case 'case-sort-select':{const current=state.caseSort||'rd-desc',field=value.split('-')[0],selected=current.split('-')[0]===field;state.caseSort=field+'-'+(selected?(current.endsWith('asc')?'desc':'asc'):field==='stage'?'asc':'desc');closeSheet();render();return;}
 case 'back':previewForwardCase=state.detail;state.detail=null;render();return;
 case 'case':previewForwardCase=null;state.detail=value;render();return;
 case 'tab':navigate(value);return;
 case 'kind-picker':kindSheet();return;
 case 'kind-select':state.dataKind=value;state.historyCategory=value==='family'?'F1':'EB3';state.historyLimit=12;closeSheet();render(true);return;
 case 'receipt-menu':receiptMenu(value);return;
 case 'copy-receipt':await copyReceipt(value);return;
 case 'replay-onboarding':state.onboarding=true;state.detail=null;closeSheet();render();return;
 case 'skip-onboarding':state.onboarding=false;state.onboarded=true;state.profileConfigured=false;state.profile.pd=null;state.scenario='empty';state.tab='cases';persist();render();return;
 case 'browse-bulletin':navigate('data');return;
 case 'language-picker':languageSheet();return;
 case 'language-select':state.language=value;persist();closeSheet();render(true);if(!state.onboarding)settingsSheet();return;
 case 'profile-history':state.tab='history';state.detail=null;state.dataKind=state.profile.kind;state.dataCountry=state.profile.country;state.historyCategory=state.profile.category;state.dataMonth=bulletin.latest;state.historyLimit=12;render();return;
 case 'row-history':state.tab='history';state.historyCategory=value;state.selectedMonth=state.dataMonth;state.historyLimit=12;render();return;
 case 'history-more':state.historyLimit+=24;render(true);return;
 case 'account-select':state.account=value;closeSheet();render();toast(tr('Account filter updated.','账号筛选已更新。'));return;
 case 'remove-account':sheet(tr('Remove account?','移除此账号？'),'<p class="meta">'+tr('Its local session, saved cases and widget references will be removed. Other accounts stay connected.','将移除此账号本机会话、缓存和 widget 引用，其他账号不受影响。')+'</p><button class="primary-button" style="background:var(--red)" data-action="confirm-remove" data-value="'+value+'">'+tr('Remove account','移除账号')+'</button>');return;
 case 'notice':sheet(tr('Receipt notice','收件通知'),'<p class="meta">'+tr('Fictional notice. Real documents open only when the official account provides an authorized link.','虚构通知。正式版仅在官方账号提供授权链接时打开文件。')+'</p>');return;
 case 'raw':sheet(tr('Raw JSON · Demo','原始 JSON · 示例'),'<pre class="raw-json">'+esc(JSON.stringify(rawCase(),null,2))+'</pre><button class="secondary-button" data-action="copy-json">'+tr('Copy JSON','复制 JSON')+'</button>');return;
 case 'confirm-remove':await legacyAction(name,value);persist();return;
 case 'month-select':state.historyLimit=12;await legacyAction(name,value);return;
 default:return legacyAction(name,value);
 }
}
document.addEventListener('submit',event=>{
 if(!['onboarding-form','profile-form'].includes(event.target.id))return;
 // Stop the v0.1 form listener. This handler is registered in capture phase.
 event.preventDefault();event.stopImmediatePropagation();
 const fd=new FormData(event.target),pd=String(fd.get('pd')||''),category=String(fd.get('category')||'EB3');
 if(pd&&(!validDate(pd)||pd>DEMO_TODAY)){document.getElementById('profile-error').textContent=tr('Enter a valid priority date on or before Dec 3, 2026.','请输入不晚于 2026-12-03 的有效日期。');return;}
 applyProfile({category,country:String(fd.get('country')),pd:pd||null,kind:category.startsWith('F')?'family':'employment'});
 if(event.target.id==='onboarding-form'){state.onboarding=false;state.onboarded=true;state.tab='cases';state.scenario='empty';persist();}
 if(event.target.id==='profile-form')settingsSheet(true);else closeSheet();render();toast(tr('Profile saved across your visa date views.','排期页面的默认资料已同步。'));
},true);
document.getElementById('scenario').addEventListener('change',event=>{
 state.onboarding=false;state.onboarded=true;state.scenario=event.target.value;if(state.scenario==='rfe'){state.detail='485';state.tab='cases';}state.profileConfigured=true;if(!state.profile.pd)state.profile.pd='2022-06-15';persist();render();
});
document.getElementById('reset-demo').addEventListener('click',event=>{
 state=structuredClone(defaultState);localStorage.removeItem('uscis-design-v02');closeSheet();render();
});
let mousePull=null,pullPreview=false;
app.addEventListener('pointerdown',event=>{const sc=event.target.closest('.page-scroll');if(event.pointerType==='mouse'&&sc?.scrollTop===0&&!event.target.closest('button,a,input,select,summary,.history-chart'))mousePull={x:event.clientX,y:event.clientY};});
app.addEventListener('pointermove',event=>{if(!mousePull)return;if(event.clientY-mousePull.y>25){pullPreview=true;app.classList.add('pull-ready');}});
app.addEventListener('pointerup',event=>{if(mousePull&&event.clientY-mousePull.y>75&&Math.abs(event.clientX-mousePull.x)<100)refresh();mousePull=null;pullPreview=false;app.classList.remove('pull-ready');});
app.addEventListener('pointerleave',()=>{mousePull=null;app.classList.remove('pull-ready');});
render();

const untranslatedSheet=sheet;
sheet=function(title,html,onMount){untranslatedSheet(title,html,onMount);const close=overlay.querySelector('.sheet-close');if(close)close.setAttribute('aria-label',tr('Close','关闭'));};


// Long press or context-click a receipt. Presentation masking never mutates its value.
let receiptPress=null,receiptTimer=null,suppressReceiptClickUntil=0;
function cancelReceiptPress(){clearTimeout(receiptTimer);receiptTimer=null;receiptPress=null;}
document.addEventListener('pointerdown',event=>{
 const target=event.target.closest('[data-receipt-id]');if(!target||event.button>0)return;
 receiptPress={id:target.dataset.receiptId,x:event.clientX,y:event.clientY};
 receiptTimer=setTimeout(()=>{const id=receiptPress?.id;if(!id)return;suppressReceiptClickUntil=Date.now()+900;cancelReceiptPress();receiptMenu(id);},500);
},true);
document.addEventListener('pointermove',event=>{if(receiptPress&&Math.hypot(event.clientX-receiptPress.x,event.clientY-receiptPress.y)>10)cancelReceiptPress();},true);
document.addEventListener('pointerup',cancelReceiptPress,true);
document.addEventListener('pointercancel',cancelReceiptPress,true);
document.addEventListener('contextmenu',event=>{const target=event.target.closest('[data-receipt-id]');if(target){event.preventDefault();cancelReceiptPress();suppressReceiptClickUntil=Date.now()+900;receiptMenu(target.dataset.receiptId);}},true);
document.addEventListener('click',event=>{if(Date.now()<suppressReceiptClickUntil&&event.target.closest('[data-receipt-id]')){event.preventDefault();event.stopImmediatePropagation();}},true);
document.addEventListener('change',event=>{if(event.target.id==='hide-partial-case-number'){state.hidePartialCaseNumber=event.target.checked;persist();render(true);}});

// Mirror the native tab and case history gestures; charts/controls own their drags.
let previewSwipe=null,previewForwardCase=null;
app.addEventListener('pointerdown',event=>{
 if(state.onboarding||overlay.classList.contains('open')||event.target.closest('button,a,input,select,summary,.history-chart'))return;
 previewSwipe={x:event.clientX,y:event.clientY};
});
app.addEventListener('pointerup',event=>{
 if(!previewSwipe)return;
 const start=previewSwipe;previewSwipe=null;
 const dx=event.clientX-start.x,dy=event.clientY-start.y,bounds=app.getBoundingClientRect();
 if(Math.abs(dx)<85||Math.abs(dx)<Math.abs(dy)*2)return;
 if(state.detail){if(dx>0)action('back');return;}
 if(state.tab==='cases'&&dx<0&&start.x>bounds.right-32&&previewForwardCase){state.detail=previewForwardCase;previewForwardCase=null;render();return;}
 const tabs=['cases','priority','data','history'],index=tabs.indexOf(state.tab);
 if(index>=0)navigate(tabs[Math.max(0,Math.min(3,index+(dx<0?1:-1)))]);
});
app.addEventListener('pointercancel',()=>{previewSwipe=null;});

function visibleCases(){
 const stages={filed:0,checks:1,rfe:1,interview:2,postInterview:3,approved:4,denied:4},sort=state.caseSort||'rd-desc',direction=sort.endsWith('asc')?1:-1;
 return caseFixtures.filter(c=>activeAccounts().some(a=>a.id===c.account)&&(state.account==='all'||state.account===c.account)).map((c,index)=>({c,index,p:getCase(c.id)})).sort((a,b)=>Number(state.pins.includes(b.c.id))-Number(state.pins.includes(a.c.id))||(sort.startsWith('stage')?(stages[a.p.stage]-stages[b.p.stage])*direction:String(sort.startsWith('update')?a.c.updated:a.c.rd).localeCompare(String(sort.startsWith('update')?b.c.updated:b.c.rd))*direction)||a.index-b.index).map(v=>v.c);
}

document.addEventListener('change',event=>{if(event.target.id==='record-year'){state.recordYear=event.target.value;render(true);}});
let chartDrag=null;
function inspectChart(event){if(!chartDrag)return;const t=(event.clientX-chartDrag.left)/chartDrag.width*328,index=Math.max(0,Math.min(chartDrag.months.length-1,Math.round((t-54)/262*(chartDrag.months.length-1))));const month=chartDrag.months[index];if(month&&state.selectedMonth!==month){state.selectedMonth=month;render(true);}}
app.addEventListener('pointerdown',event=>{const chart=event.target.closest('.history-chart');if(!chart)return;const bounds=chart.getBoundingClientRect();chartDrag={left:bounds.left,width:bounds.width,months:historyMonths()};app.setPointerCapture?.(event.pointerId);inspectChart(event);});
app.addEventListener('pointermove',inspectChart);
app.addEventListener('pointerup',()=>{chartDrag=null;});
app.addEventListener('pointercancel',()=>{chartDrag=null;});
