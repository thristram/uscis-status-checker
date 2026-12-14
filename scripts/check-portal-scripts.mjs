// Offline adapter regression tests. No website, credential store or real account is used.
import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
const source=fs.readFileSync(new URL('../apps/ios/USCISTracker/Infrastructure/PortalScripts.swift',import.meta.url),'utf8');
const script=name=>source.match(new RegExp('static let '+name+' = #"""\\n([\\s\\S]*?)\\n\\s*"""#'))[1].replace(/\\#\((\w+)\)/g,(_,dependency)=>script(dependency));
let checks=0;
const test=(name,fn)=>{fn();checks++;console.log('PASS '+name)};
const url=new URL('https://my.uscis.gov/account/applicant');
function environment({origin=url.origin,password=false,code=200,statusCode=code,html=false,htmlBody='<title>Just a moment...</title><p>Verify you are human</p>',finalURL=null,empty=false,cardStatus='',multiple=false,mismatch=false}={}){
 const receipt='TST0000000001', calls=[];
 const statusNode={innerText:cardStatus};
 const link={href:`${url.origin}/account/case/${receipt}`,innerText:'View case',closest(){return{querySelector(){return cardStatus?statusNode:null}}}};
 const secretInput={get value(){throw new Error('Credentials must never be read')},getClientRects(){return[{}]}};
 const body={innerText:empty?'':receipt+(multiple?' TST0000000002':'')};
 const document={title:'USCIS',body,documentElement:{},querySelector(q){return q==='input[type=password]'&&password?secretInput:null},querySelectorAll(q){if(q==='a[href]')return empty?[]:[link];if(q==='button')return[];return password?[secretInput]:[]}};
 return {URL,JSON,Set,Error,Promise,AbortController,location:{origin,pathname:url.pathname,href:origin+url.pathname},document,calls,
   getComputedStyle(){return{visibility:'visible'}},setTimeout(fn){fn();return 1},clearTimeout(){},MutationObserver:class{observe(){}disconnect(){}},
   async fetch(path,options){calls.push({path,options});const statusEndpoint=path.includes('/case_status/'),http=statusEndpoint?statusCode:code;return{status:http,ok:http>=200&&http<300,url:finalURL||url.origin+path,headers:{get(){return html?'text/html':'application/json'}},async text(){if(html)return htmlBody;return JSON.stringify({data:statusEndpoint?{receiptNumber:mismatch?'TST0000000009':receipt,statusTitle:'USCIS Is currently Processing the Case',statusText:'As of November 30, 2026, processing your case. <a href="https://www.uscis.gov/addresschange">Address change</a>',jurisdiction:'NSC',jurisdictionDescription:'NEBRASKA SERVICE CENTER'}:{receiptNumber:receipt,formType:'I-765',closed:false,events:[]}})}}}};
}
async function runCases(env){return JSON.parse(await vm.runInNewContext('(async()=>{'+script('cases')+'})()',env))}
let env=environment({origin:'https://untrusted.example'});let result=await runCases(env);
test('external origin is rejected without API calls',()=>{assert.equal(result.error,'invalidPayload');assert.equal(env.calls.length,0)});
env=environment({password:true});result=await runCases(env);
test('password page waits without reading input values',()=>{assert.equal(result.error,'signIn');assert.equal(env.calls.length,0)});
env=environment({cardStatus:'Case Is Being Actively Reviewed'});result=await runCases(env);
test('adapter reads exact receipt API with same-origin credentials',()=>{assert.equal(result.records[0].data.formType,'I-765');assert.equal(result.records[0].data.closed,false);assert.equal(env.calls[0].path,'/account/case-service/api/cases/TST0000000001');assert.equal(env.calls[0].options.credentials,'same-origin')});
test('explicit status node stays separate from original API payload',()=>{assert.equal(result.portalStatuses.TST0000000001,'Case Is Being Actively Reviewed');assert.equal(result.records[0].data.statusTitle,undefined);assert.equal(result.sourceURL,url.origin+url.pathname)});
test('case details and official status start together in the same account session',()=>{assert.equal(env.calls.length,2);assert.ok(env.calls[1].path.includes('/case_status/TST0000000001'));assert.equal(env.calls[1].options.credentials,'same-origin');assert.equal(result.caseStatuses.TST0000000001.data.jurisdiction,'NSC');assert.ok(result.caseStatuses.TST0000000001.data.statusText.includes('Address change'));});
for(const [code,statusCode] of [[401,200],[200,401],[200,403]]) {
 const expired=environment({code,statusCode,multiple:true});const denied=await runCases(expired);
 test('either endpoint blocks the remaining case requests after '+code+'/'+statusCode,()=>{assert.equal(denied.error,statusCode===403?'invalidPayload':'signIn');assert.equal(expired.calls.length,2);assert.ok(expired.calls.every(c=>c.options.signal.aborted));assert.equal(denied.records,undefined)});
}
const optionalUnavailable=await runCases(environment({statusCode:404}));
test('optional status endpoint failure does not discard successful case records',()=>{assert.equal(optionalUnavailable.records.length,1);assert.equal(Object.keys(optionalUnavailable.caseStatuses).length,0)});
await assert.rejects(()=>runCases(environment({mismatch:true})),/Unexpected status response/);checks++;console.log('PASS another receipt status cannot be attached to the requested case');
for(const [code,error] of [[401,'signIn'],[403,'invalidPayload']]){env=environment({code});result=await runCases(env);test('HTTP '+code+' has a typed response outcome',()=>assert.equal(result.error,error))}
env=environment({html:true});result=await runCases(env);test('HTML challenge never becomes malformed case JSON',()=>assert.equal(result.error,'verification'));
await assert.rejects(()=>runCases(environment({code:500})),/USCIS HTTP 500/);checks++;console.log('PASS server failure is not classified as login expiration');
env=environment({empty:true});result=await runCases(env);test('empty page never fabricates an account or case',()=>{assert.equal(result.error,'noCases');assert.equal(env.calls.length,0)});
env=environment({password:true});const probe=JSON.parse(vm.runInNewContext(script('probe'),env));test('routing probe reports verification without accessing password or OTP values',()=>assert.equal(probe.blocked,true));
let clicked=false;
const anchor={href:'https://myaccount.uscis.gov/sso/myuscis',target:'_blank',click(){clicked=true}};
const clickContext={URL,location:{origin:'https://myaccount.uscis.gov',pathname:'/account'},targetURL:anchor.href,document:{title:'Account',querySelectorAll(q){return q==='a[href]'?[anchor]:[]}}};
const opened=await vm.runInNewContext('(async()=>{'+script('openObservedLink')+'})()',clickContext);
test('SSO uses the observed site click handler in the same WebView',()=>{assert.equal(opened,true);assert.equal(clicked,true);assert.equal(anchor.target,'_self')});
for(const pathname of ['/auth','/auth/','/auth/verify','/AUTH','/%61uth','/mfa']) {
 clicked=false;clickContext.location.pathname=pathname;
 const pending=await vm.runInNewContext('(async()=>{'+script('openObservedLink')+'})()',clickContext);
 test('SSO cannot click through pending MFA at '+pathname,()=>{assert.equal(pending,false);assert.equal(clicked,false)});
 const pendingEnv=environment();pendingEnv.location.origin='https://myaccount.uscis.gov';pendingEnv.location.pathname=pathname;
 const observed=JSON.parse(vm.runInNewContext(script('probe'),pendingEnv));
 test('routing probe blocks MFA without relying on a rendered code input at '+pathname,()=>assert.equal(observed.blocked,true));
}
const mfaCases=environment();mfaCases.location.pathname='/auth';const mfaResult=await runCases(mfaCases);
test('MFA page cannot read case APIs even when receipt text is present',()=>{assert.equal(mfaResult.error,'signIn');assert.equal(mfaCases.calls.length,0)});
clickContext.location.pathname='/account';clicked=false;
const completed=await vm.runInNewContext('(async()=>{'+script('openObservedLink')+'})()',clickContext);
test('leaving MFA for the account dashboard resumes the observed SSO click',()=>{assert.equal(completed,true);assert.equal(clicked,true)});
let assigned=null;
const fallbackContext={URL,location:{origin:'https://myaccount.uscis.gov',pathname:'/auth',assign(url){assigned=url}},targetURL:'https://my.uscis.gov/account/applicant',document:{title:'Account',querySelector(){return{}},querySelectorAll(){return[]}}};
let fallbackOpened=await vm.runInNewContext('(async()=>{'+script('openObservedLink')+'})()',fallbackContext);
test('signed-in dashboard fallback cannot skip MFA even without an SSO link',()=>{assert.equal(fallbackOpened,false);assert.equal(assigned,null)});
fallbackContext.location.pathname='/account';
fallbackOpened=await vm.runInNewContext('(async()=>{'+script('openObservedLink')+'})()',fallbackContext);
test('dashboard fallback resumes only after leaving the MFA route',()=>{assert.equal(fallbackOpened,true);assert.equal(assigned,'https://my.uscis.gov/account/applicant')});
const localizedCases=environment({empty:true});
localizedCases.location.pathname='/';
localizedCases.document.querySelectorAll=q=>q==='a[href]'?[{href:'https://my.uscis.gov/account/applicant',innerText:'查看案件'}]:[];
const localizedProbe=JSON.parse(vm.runInNewContext(script('probe'),localizedCases));
test('applicant link is recognized by route regardless of localized link text',()=>assert.equal(localizedProbe.casesHref,'https://my.uscis.gov/account/applicant'));

for(const code of [200,403]) {
 const temporary=await runCases(environment({code,html:true,htmlBody:'<title>Service unavailable</title><p>Try later</p>',multiple:true}));
 test('generic HTTP '+code+' HTML is not an expired session or MFA challenge',()=>assert.equal(temporary.error,'invalidPayload'));
 const challengeEnv=environment({code,html:true,multiple:true}), challenge=await runCases(challengeEnv);
 test('identified HTTP '+code+' challenge stops the batch without calling later receipts',()=>{assert.equal(challenge.error,'verification');assert.equal(challengeEnv.calls.length,2);assert.ok(challengeEnv.calls.every(c=>c.options.signal.aborted));});
}
for(const path of ['/sign-in','/auth','/mfa']){
 const redirected=await runCases(environment({finalURL:'https://myaccount.uscis.gov'+path,multiple:true}));
 test('actual identity-provider '+path+' redirect requires sign-in',()=>assert.equal(redirected.error,'signIn'));
}
const unknownRedirect=await runCases(environment({finalURL:'https://untrusted.example/auth'}));
test('unexpected redirect is rejected without marking the account expired',()=>assert.equal(unknownRedirect.error,'invalidPayload'));
for(const htmlBody of ['<form><input type="password"></form>','<input autocomplete="one-time-code">']) {
 const login=await runCases(environment({html:true,htmlBody}));
 test('an actual credential or MFA form in an HTML API response requires sign-in',()=>assert.equal(login.error,'signIn'));
}
const passive=await runCases(environment({html:true,htmlBody:'<title>Maintenance</title><script src="/cdn-cgi/challenge-platform/passive.js"></script>'}));
test('a passive Cloudflare script does not invent an interactive verification requirement',()=>assert.equal(passive.error,'invalidPayload'));
for(const title of ['Just a moment…','Security Verification']) {
 const challenged=environment();challenged.document.title=title;
 const result=await runCases(challenged);
 test('visible challenge '+title+' does not become expired authentication',()=>{assert.equal(result.error,'verification');assert.equal(challenged.calls.length,0)});
}
console.log(checks+' official-page adapter checks passed');
