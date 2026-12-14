'use strict';
// Public-data transport shared by the mock. Never attach USCIS cookies here.
// Same-origin Site auth is required for this private preview; cross-origin
// public CDN requests omit browser credentials automatically. Native adapters
// use a separate cookie-free public session, as described in the architecture.
const HttpClient = Object.freeze({
 async getJSON(url){
  const response=await fetch(url,{method:'GET',credentials:'same-origin',headers:{Accept:'application/json'},cache:'default'});
  if(!response.ok)throw new Error('HTTP '+response.status);
  return response.json();
 }
});
const SnapshotRepository = Object.freeze({
 load(){return HttpClient.getJSON('data/bulletins.json');}
});
