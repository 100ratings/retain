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
let retainGlanceSource=null;
window.retainOpen=function(source){
  if(modal.open)modal.close();
  if(source==='add'){retainGlanceSource=null;go('Repertório');trickForm();return}
  if(source==='mission'){retainGlanceSource=null;go('Hoje');requestAnimationFrame(()=>main.querySelector('.mission-card')?.scrollIntoView({block:'center'}));return}
  training=null;
  retainGlanceSource=source;
  const data=source.startsWith('manual:')?{title:'Minha lista',names:source.slice(7).split(';').map(n=>n.trim()).filter(Boolean).slice(0,20)}:retainSnapshot().lists.find(x=>x.id===source);
  document.body.classList.add('peek');
  main.innerHTML='<div class="row"><button id="nativeBack">‹ Voltar</button></div><h2>'+esc(data?.title||'Vislumbre')+'</h2><div class="glance compact">'+(data?.names.length?data.names.map(n=>'<div style="padding:14px 10px;border-radius:12px;background:var(--panel);overflow-wrap:anywhere">'+esc(n)+'</div>').join(''):'<p>Nenhuma mágica nesta lista</p>')+'</div>';
  document.getElementById('nativeBack').onclick=()=>{retainGlanceSource=null;go(s.tab||'Hoje')};
  retainPublish();
};
window.retainRefresh=function(){
  if(retainGlanceSource)window.retainOpen(retainGlanceSource);
  else retainPublish();
};
