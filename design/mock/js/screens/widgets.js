'use strict';
// Design previews only; real widget configuration stays in the system gallery.
const widgetModesBySize={small:['elapsed','countdown'],medium:['elapsed','countdown','single'],large:['description','all'],extra:['all']};
function widgetsPage(){
 const previous={mode:state.widgetMode,size:state.widgetSize};
 const tiles=Object.entries(widgetModesBySize).flatMap(([size,modes])=>modes.map(mode=>{state.widgetSize=size;state.widgetMode=mode;return '<section class="widget-gallery-example"><h3>'+({small:'2×2',medium:'2×4',large:'4×4',extra:'4×6'}[size])+' · '+({elapsed:tr('Days Since Filing','受理后已过'),countdown:tr('Countdown','倒计时'),single:tr('Case Status','案件状态'),description:tr('Case Status','案件状态'),all:tr('All Cases','全部案件')}[mode])+'</h3>'+widgetMarkup(getCase(state.widgetCase))+'</section>';})).join('');
 state.widgetMode=previous.mode;state.widgetSize=previous.size;
 return mainHeader(tr('Widgets','小组件'))+'<p class="meta">'+tr('Add and edit widgets in the system widget gallery. These are design previews.','请在系统小组件库中添加和编辑；下方仅为设计预览。')+'</p>'+tiles;
}
function widgetMarkup(c){
 const size=state.widgetSize,mode=state.widgetMode;
 if(!widgetModesBySize[size]?.includes(mode))return '<div class="widget-preview '+size+' unavailable">'+tr('Unavailable at This Size','此尺寸不提供该选项')+'</div>';
 let content='',calendar=mode==='elapsed'||mode==='countdown';
 if(calendar){
  const targetDays=Math.max(1,Math.min(3650,Number(state.widgetN)||180)),left=targetDays-days(c.rd),number=mode==='elapsed'?days(c.rd):Math.abs(left),label=mode==='elapsed'?tr('Days Since Filing','受理后已过'):left>0?tr('Days to Target','距目标日还有'):left===0?tr('Target Reached Today','今天已达目标日'):tr('Days Past Target','已超过目标日');
  const date=new Date(c.rd+'T12:00:00Z');if(mode==='countdown')date.setUTCDate(date.getUTCDate()+targetDays);
  const footer=(mode==='elapsed'?tr('Since ','自 '):tr('Target: ','目标日期：'))+new Intl.DateTimeFormat(locale(),{year:'numeric',month:'short',day:'numeric',timeZone:'UTC'}).format(date);
  content='<div class="widget-calendar-header">'+esc(c.form+' · '+label)+'</div><div class="widget-calendar-paper"><strong>'+number+'</strong><time>'+footer+'</time></div>';
 }else if(mode==='single'||mode==='description'){
  content=caseStatusCardMarkup(c,{description:mode==='description'?tr('We are currently processing your application. You do not need to send us anything at this time. We will contact you if additional information is needed for your case. If you move, update your mailing address with USCIS so that notices and documents can reach you. You can review the latest status and available notices in your USCIS account. The filing date, recorded activity and case status shown here come from the saved case record. This is a fictional design example, and no USCIS request is sent by this preview.','我们正在处理此申请。如需更多信息，我们会联系你。'): ''});
 }else{
  const records=caseFixtures.filter(x=>!state.hiddenAccounts.includes(x.account)&&(state.widgetAccount==='all'||x.account===state.widgetAccount)),limit=size==='large'?3:4;
  content='<div class="widget-case-list">'+records.slice(0,limit).map(raw=>'<div class="widget-case-item">'+caseStatusCardMarkup(getCase(raw.id),{showDates:false,showProgress:false})+'</div>').join('')+'</div><div class="widget-see-all">'+tr('See All','查看全部')+'</div>';

 }
 return '<button class="widget-preview '+size+(calendar?' calendar-widget':' case-widget')+'" data-action="widget-open" aria-label="'+tr('Open related case','打开对应案件')+'">'+content+'</button>';
}

// Mirror WidgetKit's ViewThatFits candidates without clipping long official text.
function fitWidgetPreviews(){
 app.querySelectorAll('.case-widget').forEach(widget=>{
  for(const fit of ['', 'widget-fit-body', 'widget-fit-compact']){
   widget.classList.toggle('widget-fit-body',fit==='widget-fit-body');
   widget.classList.toggle('widget-fit-compact',fit==='widget-fit-compact');
   const rows=[...widget.querySelectorAll('.widget-case-item')];
   if(widget.scrollHeight<=widget.clientHeight+1&&rows.every(row=>row.scrollHeight<=row.clientHeight+1))break;
  }
 });
}
