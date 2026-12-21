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


/* Local insights; legacy counters are retained without inventing dated events. */
function insightEvents(){if(!Array.isArray(s.activityLog))s.activityLog=[];return s.activityLog}
function insightAdd(type,t,show){insightEvents().push({type,id:t.id,at:Date.now(),show:show||null});}
const insightPerformed=performed;
performed=function(t){insightAdd('performance',t,active()?.id);insightPerformed(t)};
const insightEvoke=finishEvocation;
finishEvocation=function(){if(training?.stage==='reveal')for(const k of training.scenario.ids){const t=s.tricks.find(t=>t.id===k);if(t)insightAdd('recall',t)}insightEvoke()};
const insightVisual=finishVisualization;
finishVisualization=function(review){const t=s.tricks.find(t=>t.id===training?.ids?.[training.index]);if(t)insightAdd('visual',t);insightVisual(review)};
function insightStats(t){const r=s.trainingStats?.[t.id]||{};return {train:(r.recallAttempts||0)+(r.visualizations||0),last:Math.max(r.lastRecall||0,r.lastVisualized||0),shows:t.count||0}}
function insightOpen(kind){
 if(modal.open)modal.close();
 const close='<div class="actions"><button data-act="close">Fechar</button></div>';
 if(kind==='stats'){
 const events=insightEvents().filter(e=>e.at>=Date.now()-30*DAY);
 const rows=s.tricks.map(t=>({t,...insightStats(t)}));
 const section=(title,list)=>'<h3>'+title+'</h3>'+(list.length?list.slice(0,20).map(x=>'<div class="row"><strong>'+esc(x.t.name)+'</strong><small>'+x.train+' treinos · '+x.shows+' apresentações</small></div>').join(''):'<p>Nenhuma mágica neste grupo</p>');
 modal.innerHTML='<h2>Estatísticas</h2><p>Últimos 30 dias (registros a partir desta versão)</p><div class="card"><strong>'+events.filter(e=>e.type!=='performance').length+' treinos · '+events.filter(e=>e.type==='performance').length+' apresentações</strong></div>'+section('Muito treinadas, pouco apresentadas',rows.filter(x=>x.train>=3&&x.shows<=1).sort((a,b)=>b.train-a.train))+section('Apresentadas, sem revisão recente',rows.filter(x=>x.shows>=3&&(!x.last||Date.now()-x.last>30*DAY)).sort((a,b)=>b.shows-a.shows))+'<small>Os grupos usam os contadores históricos disponíveis, não uma avaliação de domínio.</small>'+close;
 }else{
 rotationInit();
 const rows=s.tricks.map(t=>({t,...insightStats(t)}));
 const add=rows.filter(x=>!s.rotation.includes(x.t.id)&&(x.t.review||x.train>=3||days(x.t)>=30)).sort((a,b)=>Number(!!b.t.review)-Number(!!a.t.review)||days(b.t)-days(a.t)).slice(0,8);
 const remove=rows.filter(x=>s.rotation.includes(x.t.id)&&!x.t.review&&x.shows>=5&&x.last&&Date.now()-x.last<14*DAY&&x.t.last&&Date.now()-x.t.last<14*DAY).slice(0,8);
 const row=(x,adding)=>'<div class="card"><strong>'+esc(x.t.name)+'</strong><p>'+ (adding?(x.t.review?'Marcada para revisão':x.train>=3?'Treino registrado, fora da rotação':'Sem apresentação recente'):'Apresentações e treino recentes; considere liberar espaço')+'</p><button data-insight="'+(adding?'add':'remove')+'" data-key="'+esc(x.t.id)+'">'+(adding?'Incluir':'Retirar da rotação')+'</button></div>';
 modal.innerHTML='<h2>Rotação inteligente</h2><p>Sugestões opcionais, nenhuma alteração automática</p><h3>Incluir</h3>'+(add.map(x=>row(x,true)).join('')||'<p>Sem sugestões</p>')+'<h3>Retirar</h3>'+(remove.map(x=>row(x,false)).join('')||'<p>Sem sugestões</p>')+close;
 }
 modal.showModal();
}
function insightPost(show){
 if(!show)return;
 const list=show.done.map(k=>s.tricks.find(t=>t.id===k)).filter(Boolean);
 if(!list.length){alert('Marque as mágicas apresentadas no Vislumbre antes de avaliar');return}
 if(modal.open)modal.close();
 modal.innerHTML='<h2>Pós-show</h2><p>'+esc(show.name)+'</p><form id="insightPostForm">'+list.map((t,i)=>'<div class="card"><strong>'+esc(t.name)+'</strong><select name="rating'+i+'"><option value="">Não avaliar</option><option value="great">Ótima</option><option value="good">Boa</option><option value="review">Revisar</option></select></div>').join('')+'<label>Observações opcionais</label><textarea name="notes"></textarea><div class="actions"><button class="primary">Salvar avaliação</button><button type="button" data-act="close">Cancelar</button></div></form>';
 modal.showModal();
 document.getElementById('insightPostForm').onsubmit=e=>{e.preventDefault();const f=new FormData(e.target);const ratings=list.map((t,i)=>({id:t.id,rating:f.get('rating'+i)})).filter(x=>x.rating);if(!Array.isArray(s.postShows))s.postShows=[];s.postShows.push({id:id(),show:show.id,name:show.name,at:Date.now(),ratings,notes:String(f.get('notes')||'')});for(const x of ratings)if(x.rating==='review'){const t=s.tricks.find(t=>t.id===x.id);if(t){t.review=true;t.remind=Date.now()+DAY}}save();modal.close();render();alert('Avaliação salva')};
}
const insightRender=render;
render=function(){insightRender();if(s.peek||retainGlanceSource||training)return;
 if(s.tab==='Repertório'){const target=main.querySelector('.actions');if(target)target.insertAdjacentHTML('beforeend','<button data-insight="stats">Estatísticas</button>')}
 if(s.tab==='Hoje'){const target=main.querySelector('[data-act="rotationedit"]')?.closest('.card');if(target)target.insertAdjacentHTML('beforeend','<div class="actions"><button data-insight="rotation">Sugestões de rotação</button></div>')}
 if(s.tab==='Shows'){for(const b of main.querySelectorAll('[data-act="open"]')){const a=s.shows.find(x=>x.id===b.dataset.id);if(a)b.parentElement.insertAdjacentHTML('beforeend','<button data-insight="post" data-key="'+esc(a.id)+'">Pós-show</button>')}if(s.postShows?.length)main.insertAdjacentHTML('beforeend','<details class="card"><summary>Avaliações anteriores</summary>'+s.postShows.slice().reverse().map(p=>'<div class="card"><strong>'+esc(p.name)+'</strong><small> '+new Date(p.at).toLocaleDateString('pt-BR')+'</small>'+p.ratings.map(r=>'<p>'+esc(s.tricks.find(t=>t.id===r.id)?.name||'Mágica removida')+': '+esc(({great:'Ótima',good:'Boa',review:'Revisar'})[r.rating]||r.rating)+'</p>').join('')+'<p>'+esc(p.notes)+'</p></div>').join('')+'</details>')}
};
document.addEventListener('click',e=>{const b=e.target.closest('[data-insight]');if(!b)return;const k=b.dataset.insight;if(k==='stats'||k==='rotation')insightOpen(k);else if(k==='post')insightPost(s.shows.find(a=>a.id===b.dataset.key));else if(k==='add'||k==='remove'){rotationInit();const t=s.tricks.find(t=>t.id===b.dataset.key);if(!t)return;if(k==='add'&&!s.rotation.includes(t.id))s.rotation.push(t.id);if(k==='remove')s.rotation=s.rotation.filter(x=>x!==t.id);save();render();insightOpen('rotation')}});
/* Undo the corresponding dated show event when a performance is unchecked. */
document.addEventListener('click',e=>{const b=e.target.closest('[data-act="toggle"]');const a=active();if(!b||!a?.done.includes(b.dataset.id))return;const log=insightEvents();for(let i=log.length-1;i>=0;i--)if(log[i].type==='performance'&&log[i].id===b.dataset.id&&log[i].show===a.id){log.splice(i,1);break}},true);

let retainDriveMessage='Google Drive desconectado';
window.retainDriveStatus=function(message){retainDriveMessage=String(message);const el=document.getElementById('retainDriveStatus');if(el)el.textContent=retainDriveMessage};
window.retainDriveRestore=function(raw){
  const x=JSON.parse(raw);
  if(!Array.isArray(x.tricks)||!Array.isArray(x.shows))throw Error('Backup inválido');
  training=null;retainGlanceSource=null;if(modal.open)modal.close();
  s={tricks:[],shows:[],theme:'dark',active:null,compact:false,...x,tab:'Configurações',peek:false};rotationInit();save();render();
};
const retainDriveRender=render;
render=function(){retainDriveRender();if(s.peek||retainGlanceSource||training||s.tab!=='Configurações')return;
  const card=document.createElement('div');card.className='card';
  card.innerHTML='<strong>Backup automático Google Drive</strong><p id="retainDriveStatus"></p><div class="actions"><button id="retainDriveOpen">Gerenciar backup</button></div>';
  main.appendChild(card);window.retainDriveStatus(retainDriveMessage);
  document.getElementById('retainDriveOpen').onclick=()=>retainSend('driveMenu','');
};
