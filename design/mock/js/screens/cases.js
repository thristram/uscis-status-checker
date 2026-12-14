'use strict';
// Interactive design only. Shared state and localization are provided by app.js.

function casesPage(){
 let s=mainHeader(tr('My cases','我的案件')).replace('<h1>','<button class="header-settings sort-button" data-action="case-sort" aria-label="'+tr('Sort Cases','案件排序')+'">'+icon('sort')+'</button><h1>');
 if(state.scenario==='empty'||!activeAccounts().length)return s+'<section class="signed-out"><div class="signed-out-art">'+icon('tray')+'<span class="mini-lock">'+icon('lock')+'</span></div><h2>'+tr('Your cases, together.','你的案件，尽在这里。')+'</h2><p>'+tr('Connect your USCIS account to see<br>your applications and every update.','连接 USCIS 账号，查看申请状态<br>与每一次案件更新。')+'</p><button class="primary-button" data-action="connect">'+tr('Sign in to USCIS','登录 USCIS 账号')+'</button><span class="signin-privacy">'+icon('lock')+tr('Sign in on the official USCIS website','在 USCIS 官方网站完成登录')+'</span></section><div class="signed-out-bottom"><span>'+tr('No account needed for visa dates','查询排期无需登录')+'</span><button data-action="browse-bulletin">'+tr('Browse the visa bulletin','查看排期数据')+icon('chevron')+'</button></div>';
 if(state.scenario==='expired')s+=banner('lock',tr('Family account needs sign-in','家庭账号需要重新登录'),tr('Sync is paused until you sign in again. Saved cases are still available.','同步已暂停，请重新登录。仍可查看已保存案件。'),'reconnect',tr('Reconnect','重新连接'));
 if(state.scenario==='offline')s+=banner('wifi',tr('You’re offline','当前离线'),tr('Showing the last saved update.','显示上次成功同步的数据。'),'retry',tr('Try again','重试'));
 if(state.scenario==='failure')s+=banner('warning',tr('One case couldn’t refresh','一个案件刷新失败'),tr('Other cases are up to date.','其他案件已同步。'),'retry',tr('Retry this case','重试此案件'));
 s+='<div class="compact-cases">'+visibleCases().map(raw=>{const c=getCase(raw.id);return '<button class="case-status-host widget-fit-compact" data-action="case" data-value="'+c.id+'" aria-label="'+esc(c.form+' '+displayReceipt(c.receipt)+' '+c.status)+'">'+caseStatusCardMarkup(c,{copyable:true})+'</button>';}).join('')+'</div><div class="compact-sync">'+tr('Synced 09:41 · Pull down to refresh','同步于 09:41 · 下拉刷新')+'</div>';

 return s;
}

function caseEventFixtures(c){
 const records=[{eventCode:'RD',eventDateTime:c.rd+'T00:00:00Z',title:tr('Application received','申请已收到'),description:tr('Receipt date stays the same in every time zone.','受理日期不随时区变化。'),explanation:tr('Calendar date from the receipt record.','收件记录中的日历日期。')},{eventCode:'IAF',eventDateTime:'2026-11-05T17:30:00Z',title:tr('Receipt Letter Emailed','收件通知已通过邮件发送'),description:tr('The receipt notice was generated and emailed.','收件通知已生成并通过邮件发送。'),explanation:tr('Original event code: IAF.','原始事件代码：IAF。')}];
 if(c.code!=='IAF')records.push({eventCode:c.code,eventDateTime:c.updated,title:c.stage==='checks'?tr('Database Checks Received','数据库检查结果已接收'):c.status,description:c.stage==='checks'?tr('This event alone does not confirm that every background check is complete.','仅凭此事件不能确认所有背景检查已完成。'):tr('Demonstration event; view the official notice for details.','虚构示例事件，具体信息以正式通知为准。'),explanation:tr('The raw event and the app’s interpretation are shown separately.','原始事件与应用解读分开展示。')});
 return records;
}

function detailPage(){
 const c=getCase(state.detail),ev=caseEventFixtures(c).reverse();
 if(c.stage==='checks')ev.push({eventCode:'SILENT_UPDATE',eventDateTime:'2026-11-25T18:00:00Z',title:tr('Case record updated','案件记录更新时间变化'),description:tr('App observation, not a USCIS event code. The update timestamp changed without a new visible event; this does not confirm officer review.','更新时间发生变化，但没有新增可见事件；不能据此确认人工审理。'),explanation:tr('Detected by comparing saved snapshots, not a USCIS event code.','由两次快照对比发现，并非 USCIS 原始事件代码。')});
 ev.sort((a,b)=>b.eventDateTime.localeCompare(a.eventDateTime));
 let html='<div class="detail-navigation"><button data-action="back" aria-label="'+tr('Back','返回')+'">'+icon('back')+'</button><button class="header-settings" data-action="case-options" aria-label="'+tr('Case options','案件选项')+'">'+icon('more')+'</button></div>';
 html+='<div class="case-status-detail"><div class="case-status-host widget-fit-compact">'+caseStatusCardMarkup(c,{copyable:true,copyButton:true})+'</div><details class="case-status-disclosure"><summary>'+tr('Case Status','案件状态')+'</summary><section class="official-description-text"><p>'+esc(tr('We are processing this application. We will contact you if additional information is needed.','我们正在处理此申请。如需更多信息，我们会联系你。'))+'</p></section><section><h3>'+tr('Explanation','状态解读')+'</h3><p>'+caseExplanation(c)+'</p></section></details></div>';


 html+='<div class="compact-section-heading timeline-heading"><h2>'+tr('Timeline','事件时间线')+'</h2></div><div class="card timeline">'+ev.map(e=>timelineItem(e.eventDateTime,e.eventCode,e.title,e.description,e.explanation)).join('')+'</div>';
 const rows=values=>'<div class="card">'+values.map(([k,v])=>'<div class="list-row"><span>'+headingCase(k)+'</span><span class="value">'+v+'</span></div>').join('')+'</div>';
 html+='<div class="compact-section-heading"><h2>'+tr('Application information','申请资料')+'</h2></div>'+rows([[tr('Receipt number','收件号'),receiptMarkup(c,true)],[tr('Form type','表格类型'),statusPill(c.form,'blue',false)],[tr('Form name','表格名称'),esc(c.name)],[tr('Applicant name','申请人'),c.person],[tr('Filed','受理日期'),fmtDate(c.rd)],[tr('Last updated','最后更新'),fmtTime(c.updated)],[tr('Filing channel','提交渠道'),tr('Online','在线')],[tr('App synced','App 同步时间'),tr('Dec 2, 09:41','12/02 09:41')]]);
 // Design-only office examples; native values come exclusively from case_status.
 html+='<div class="compact-section-heading"><h2>'+tr('Jurisdiction','案件管辖机构')+'</h2></div><div class="card jurisdiction-card"><div class="list-row"><span>'+tr('Office Code','机构代码')+'</span><span class="value">'+(c.form==='I-765'?'NSC':'NBC')+'</span></div><div class="list-row"><span>'+tr('Office','机构')+'</span><span class="value">'+(c.form==='I-765'?'NEBRASKA SERVICE CENTER':'NATIONAL BENEFITS CENTER')+'</span></div><div class="list-row"><span>'+tr('Last Checked','上次获取')+'</span><span class="value">'+fmtTime(c.updated)+'</span></div></div>';
 html+='<div class="compact-section-heading"><h2>'+tr('Case flags & status','案件标记与状态')+'</h2></div>'+rows([
 [tr('Case status','案件状态'),statusPill(c.stage==='denied'?tr('Closed · Denied','关闭 · 未批准'):c.stage==='approved'?tr('Closed · Approved','关闭 · 已批准'):tr('Open & active','开放／处理中'),c.stage==='denied'?'red':'green')],
 [tr('Adjudicator status','审理系统确认'),statusPill(tr('Ack’d by adjudicator & CMS','已由审理系统确认'),'amber')],
 [tr('Processing type','处理类型'),statusPill(tr('Standard processing','普通处理'),'neutral')],
 [tr('Group status','组状态'),statusPill(tr('Not provided','未提供'),'neutral')],
 [tr('Action required','是否需要操作'),statusPill(c.stage==='rfe'?tr('Response required','需要回复补件'):tr('No action needed','无需操作'),c.stage==='rfe'?'amber':'green')],
 [tr('Evidence requests','补件请求'),statusPill(c.stage==='rfe'?tr('Pending','待回复'):tr('None pending','无待回复'),c.stage==='rfe'?'amber':'green')],
 ]);
 html+='<div class="compact-section-heading"><h2>'+tr('Notices','通知')+'</h2></div><div class="card"><button class="notice-row" style="width:100%" data-action="notice" data-value="Receipt notice"><div class="notice-top"><span class="case-state-icon blue">'+icon('mail')+'</span><div class="notice-identity"><strong>'+tr('Receipt Notice','收件通知')+'</strong><time>'+fmtDate('2026-11-05')+'</time></div></div><div class="notice-meta">'+tr('Letter ID: DEMO-001','通知编号：DEMO-001')+'</div></button></div><div class="detail-actions"><button class="secondary-button" data-action="raw">'+tr('View JSON','查看 JSON')+'</button><button class="secondary-button" data-action="export-json">'+tr('Export JSON','导出 JSON')+'</button></div><p class="compact-disclaimer">'+tr('Demonstration case. Stages describe records, not approval probability.','虚构案件。阶段仅整理现有记录，不表示批准概率。')+'</p>';
 return html;
}

function caseOptions(){sheet(tr('Case options','案件选项'),'<button class="secondary-button" data-action="pin-case">'+tr(state.pins.includes(state.detail)?'Unpin case':'Pin case',state.pins.includes(state.detail)?'取消置顶':'置顶案件')+'</button><p class="meta">'+tr('Form type is the title. Long press the receipt number to copy it.','表格类型为标题，长按收件号即可复制。')+'</p>');}

function caseExplanation(c){return c.stage==='rfe'?tr('An evidence request needs attention. Review the official notice for the response requirements and deadline.','补件请求需要处理。请查阅正式通知，确认材料要求与截止时间。'):tr('Stages organize recorded activity and do not predict approval. Check USCIS for the current decision.','阶段用于整理已记录活动，不预测批准结果。当前决定请以 USCIS 为准。');}
function caseSortSheet(){const current=state.caseSort||'rd-desc';sheet(tr('Sort Cases','案件排序'),'<div class="card">'+[['rd',tr('Receive Date','受理日期')],['update',tr('Last Update','最后更新')],['stage',tr('Status','状态')]].map(([v,t])=>'<button class="list-row" data-action="case-sort-select" data-value="'+v+'"><span>'+t+'</span><span class="sort-direction">'+(current.startsWith(v)?(current.endsWith('asc')?'↑':'↓'):'')+'</span></button>').join('')+'</div>');}
