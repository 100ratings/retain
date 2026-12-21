function retainSend(type,value) {
  window.webkit.messageHandlers.retain.postMessage({type,value});
}
function retainSnapshot() {
  const byId = k => s.tricks.find(t=>t.id===k);
  const names = ids => ids.map(byId).filter(Boolean).map(t=>t.name);
  const m = ensureMission();
  const rotation = {id:'rotation',title:'Em rotação',names:names(s.rotation)};
  const show = active();
  const lists = [
    rotation,
    {id:'glance',title:show?.name || 'Em rotação',names:show?names(show.ids):rotation.names},
    {id:'mission',title:'Missão de hoje',names:names(m.ids.filter(k=>{const t=byId(k);return t&&!missionDone(t,m)}))},
    {id:'repertoire',title:'Repertório',names:s.tricks.map(t=>t.name)},
    ...s.shows.map(a=>({id:'show:'+a.id,title:a.name,names:names(a.ids)}))
  ];
  return {theme:s.theme,day:dayKey(),lists};
}
let retainStatus = 'Widget independente: edite sua lista na tela inicial';
window.retainWidgetStatus=function(value){
  retainStatus=value;
  const el=document.getElementById('retainWidgetStatus');
  if(el)el.textContent=value;
};
function retainPublish() {
  try { retainSend('snapshot',JSON.stringify(retainSnapshot())); } catch(e) { console.error(e); }
}
const retainOriginalRender=render;
render=function(){retainOriginalRender();window.retainWidgetStatus(retainStatus);retainPublish()};
function retainPackList(title,names) {
  const clean=x=>String(x).replace(/[\r\n]+/g,' ').trim().replace(/[\\;|]/g,c=>'\\'+c);
  return clean(title)+' | '+names.map(clean).filter(Boolean).join('; ');
}
function retainParseList(raw) {
  let title='', names=[], part='';
  const chars=Array.from(raw);
  for(let i=0;i<chars.length;i++){
    const c=chars[i];
    if(c==='\\'&&i+1<chars.length&&['\\',';','|'].includes(chars[i+1])){part+=chars[++i];continue}
    if(c==='|'&&!title&&!names.length&&part.trim()){title=part.trim();part='';continue}
    if(c===';'||c==='\n'||c==='\r'){if(part.trim())names.push(part.trim());part='';continue}
    part+=c;
  }
  if(part.trim())names.push(part.trim());
  return {title:title||'Minha lista',names};
}
function retainCopyList(source){
  const data=retainSnapshot().lists.find(x=>x.id===source);
  if(data)retainSend('copy',retainPackList(data.title,data.names));
}
let retainToastTimer;
window.retainListCopied=function(){
  let toast=document.getElementById('retainCopyToast');
  if(!toast){
    toast=document.createElement('div');
    toast.id='retainCopyToast';toast.setAttribute('role','status');
    toast.style.cssText='position:fixed;bottom:calc(96px + env(safe-area-inset-bottom));left:50%;transform:translateX(-50%);padding:12px 18px;background:var(--fg);color:var(--bg);border-radius:14px;z-index:100;white-space:nowrap;font-weight:600;pointer-events:none';
    document.body.appendChild(toast);
  }
  toast.textContent='Lista copiada ✓';clearTimeout(retainToastTimer);
  retainToastTimer=setTimeout(()=>toast.remove(),1900);
};
let retainGlanceSource=null;
window.retainOpen=function(source){
  if(modal.open)modal.close();
  if(source==='home'){retainGlanceSource=null;go('Hoje');window.scrollTo(0,0);return}
  if(source==='add'){retainGlanceSource=null;go('Repertório');trickForm();return}
  if(source==='mission'){retainGlanceSource=null;go('Hoje');requestAnimationFrame(()=>main.querySelector('.mission-card')?.scrollIntoView({block:'center'}));return}
  training=null;
  retainGlanceSource=source;
  const data=source.startsWith('manual:')?retainParseList(source.slice(7)):retainSnapshot().lists.find(x=>x.id===source);
  document.body.classList.add('peek');
  main.innerHTML='<div class="row"><button id="nativeBack">‹ Voltar</button></div><h2>'+esc(data?.title||'Vislumbre')+'</h2><div class="glance compact">'+(data?.names.length?data.names.map(n=>'<div style="padding:14px 10px;border-radius:12px;background:var(--panel);overflow-wrap:anywhere">'+esc(n)+'</div>').join(''):'<p>Nenhuma mágica nesta lista</p>')+'</div>';
  document.getElementById('nativeBack').onclick=()=>{retainGlanceSource=null;go(s.tab||'Hoje')};
  retainPublish();
};
window.retainRefresh=function(){
  if(retainGlanceSource)window.retainOpen(retainGlanceSource);
  else retainPublish();
};
