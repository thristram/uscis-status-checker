import Foundation

// Read only official-page routing state. Never read password/OTP input values.
enum PortalScripts {
    // Shared by probing, SSO clicking and API reads. Never inspect credential values.
    static let authenticationRequired = #"""
    (() => {
      const path=decodeURIComponent(location.pathname).toLowerCase();
      if(path.split('/').some(s=>['auth','mfa','authentication','two-factor','otp'].includes(s)) || /sign-in|sign_in|login|two_factor|verify|challenge|password/.test(path)) return true;
      const visible=e=>!!e && e.getClientRects().length>0 && getComputedStyle(e).visibility!=='hidden';
      return [...document.querySelectorAll('input[type="password"],input[autocomplete="one-time-code"],input[name*="otp" i],input[name*="verification_code" i],input[name*="authentication_code" i]')].some(visible);
    })()
    """#
    static let authenticationPending = #"""
    (() => \#(authenticationRequired) || /just a moment|verify you are human|security verification|access denied/i.test(document.title))()
    """#
    static let probe = #"""
    (() => {
      const origin=location.origin;
      if(!['https://myaccount.uscis.gov','https://my.uscis.gov'].includes(origin)) return JSON.stringify({origin,path:location.pathname,blocked:true,signedIn:false,receipts:0});
      const blocked=\#(authenticationPending);
      const links=[...document.querySelectorAll('a[href]')];
      const safe=a=>{try{const u=new URL(a.href,location.href);return u.protocol==='https:'&&['myaccount.uscis.gov','my.uscis.gov'].includes(u.hostname)}catch{return false}};
      const portal=links.find(a=>safe(a) && (new URL(a.href).hostname==='my.uscis.gov' || /^my\s*uscis\b/i.test((a.innerText||'').trim())));
      const cases=links.find(a=>safe(a) && new URL(a.href).hostname==='my.uscis.gov' && new URL(a.href).pathname.replace(/\/$/,'')==='/account/applicant') || links.find(a=>safe(a) && new URL(a.href).hostname==='my.uscis.gov' && /^(my cases|view (my )?cases|your cases)$/i.test((a.innerText||'').trim()));
      const signedIn=!!document.querySelector('a[href*="sign-out"],a[href*="sign_out"],a[href*="logout"],form[action*="sign_out"]') || [...document.querySelectorAll('button')].some(e=>/^sign out$|^log out$/i.test((e.innerText||'').trim()));
      const receipts=((document.body?.innerText||'')+' '+links.map(a=>a.href).join(' ')).match(/\b[A-Z]{3}\d{10}\b/g)||[];
      return JSON.stringify({origin,path:location.pathname,blocked,signedIn,portalHref:portal?.href,casesHref:cases?.href,receipts:new Set(receipts).size});
    })()
    """#
    static let openObservedLink = #"""
    if(location.origin!=='https://myaccount.uscis.gov' || \#(authenticationPending)) return false;
    const link=[...document.querySelectorAll('a[href]')].find(a=>a.href===targetURL);
    if(!link) {
      // Preserve the authenticated-dashboard fallback, inside the same live MFA guard.
      const signedIn=!!document.querySelector('a[href*="sign-out"],a[href*="sign_out"],a[href*="logout"],form[action*="sign_out"]') || [...document.querySelectorAll('button')].some(e=>/^sign out$|^log out$/i.test((e.innerText||'').trim()));
      if(targetURL==='https://my.uscis.gov/account/applicant' && signedIn) { location.assign(targetURL);return true; }
      return false;
    }
    const target=new URL(link.href);
    if(target.protocol!=='https:'||!['myaccount.uscis.gov','my.uscis.gov'].includes(target.hostname)) return false;
    link.target='_self';link.click();return true;
    """#
    static let cases = #"""
    if(location.origin !== 'https://my.uscis.gov') return JSON.stringify({error:'invalidPayload'});
    if(\#(authenticationRequired)) return JSON.stringify({error:'signIn'});
    if(\#(authenticationPending)) return JSON.stringify({error:'verification'});
    const findNumbers=()=>[...new Set(((document.body?.innerText||'')+' '+[...document.querySelectorAll('a[href]')].map(a=>a.href).join(' ')).match(/\b[A-Z]{3}\d{10}\b/g)||[])];
    let numbers=findNumbers();
    if(!numbers.length) {
      await new Promise(resolve=>{const observer=new MutationObserver(()=>{if(findNumbers().length){observer.disconnect();clearTimeout(timer);resolve()}});const timer=setTimeout(()=>{observer.disconnect();resolve()},12000);observer.observe(document.documentElement,{subtree:true,childList:true,characterData:true})});
      numbers=findNumbers();
    }
    if(!numbers.length) return JSON.stringify({error:'noCases'});
    let stable=0, previous=numbers.join(',');
    for(let attempt=0;attempt<16 && stable<3;attempt++) {
      await new Promise(resolve=>setTimeout(resolve,250));
      const next=findNumbers(), key=next.join(',');stable=key===previous?stable+1:0;previous=key;numbers=next;
    }
    if(numbers.length>50) return JSON.stringify({error:'tooManyCases'});
    const records=[],portalStatuses={},caseStatuses={};
    const controller=new AbortController();let sessionError=null;
    const suspend=error=>{sessionError=sessionError||error;controller.abort();return null};
    const read=async path=>{
      if(sessionError) return null;
      if(\#(authenticationRequired)) return suspend('signIn');
      if(\#(authenticationPending)) return suspend('verification');
      const response=await fetch(path,{credentials:'same-origin',headers:{Accept:'application/json'},signal:controller.signal});
      const finalURL=new URL(response.url,location.href);
      const official=finalURL.protocol==='https:'&&['my.uscis.gov','myaccount.uscis.gov'].includes(finalURL.hostname);
      if(!official) return suspend('invalidPayload');
      if([401,419,440].includes(response.status)||finalURL.hostname==='myaccount.uscis.gov'&&/\/(sign-in|sign_in|auth|mfa|login)(\/|$)/i.test(finalURL.pathname)) return suspend('signIn');
      // A generic 403, maintenance HTML or proxy error does not invalidate the
      // persistent browser profile. Only an identified challenge opens verification.
      if(response.status===403 || response.ok&&response.status!==204&&!(response.headers.get('content-type')||'').includes('json')) {
        const html=await response.text();
        if(html.length>2000000) throw new Error('Response too large');
        if(/<input\b[^>]*\b(?:type\s*=\s*["']?password|autocomplete\s*=\s*["']?one-time-code)/i.test(html)) return suspend('signIn');
        if(/<title[^>]*>[^<]*(just a moment|attention required)|verify you are human|id=["'](?:challenge-form|cf-chl-widget)/i.test(html)) return suspend('verification');
        return suspend('invalidPayload');
      }
      if(!response.ok) throw new Error('USCIS HTTP '+response.status);
      if(response.status===204) return null;
      const text=await response.text();if(text.length>2000000) throw new Error('Response too large');
      return JSON.parse(text);
    };
    for(const receipt of numbers) {
      // At most one pair is in flight. An expired session aborts its companion
      // request and prevents all requests for the remaining receipts.
      const pair=await Promise.allSettled([
        read('/account/case-service/api/cases/'+encodeURIComponent(receipt)),
        read('/account/case-service/api/case_status/'+encodeURIComponent(receipt))
      ]);
      if(sessionError) return JSON.stringify({error:sessionError});
      if(pair[0].status==='rejected') throw pair[0].reason;
      const body=pair[0].value;
      if(body?.data?.receiptNumber!==receipt) throw new Error('Unexpected response');
      records.push(body);
      // A transient failure of the optional status endpoint retains its cached
      // snapshot. A successful response with missing fields remains explicit.
      if(pair[1].status==='fulfilled'&&pair[1].value) {
        const status=pair[1].value;
        if(status.data?.receiptNumber!==receipt) throw new Error('Unexpected status response');
        caseStatuses[receipt]=status;
      }
      // Only explicit status nodes inside this receipt's own card can enrich a headline.
      const links=[...document.querySelectorAll('a[href]')].filter(a=>a.href.includes(receipt));
      for(const link of links) {
        const card=link.closest('[data-testid="case-card"],.case-card,.caseCard,article,[role="article"]');
        const node=card?.querySelector('[data-testid="case-status"],[data-testid="caseStatus"],.case-status,.caseStatus');
        const value=(node?.innerText||'').trim();if(value&&value.length<500){portalStatuses[receipt]=value;break}
      }
    }
    return JSON.stringify({records,portalStatuses,caseStatuses,sourceURL:location.origin+location.pathname});
    """#
}
