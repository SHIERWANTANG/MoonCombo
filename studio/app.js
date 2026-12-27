function dataLink(key,x){
  return `<button class="dataset ${classIf(key===ui.key)}" data-do="sample" data-key="${key}" aria-pressed="${key===ui.key}">${icon(x.icon,19)}
  <span><b>${esc(x.name)}</b><small>${esc(x.desc)}</small></span></button>`;
}
function paintNav(){
  $('examples').innerHTML=Object.entries(samples).map(([k,x])=>dataLink(k,x)).join('');
  $('recent').hidden=!ui.personal;
  if(ui.personal)$('recent').innerHTML='<h2 class="railTitle">本地数据</h2>'+dataLink('mine',{icon:'file',name:ui.personal.name,desc:'本次会话'});
  document.querySelectorAll('[data-hasreport]').forEach(el=>el.disabled=!ui.report);
}
function header(g){
  const id=g.id,entries=ui.report.groups;
  const fields=[id.cell,id.time,id.plate,id.block?'组 '+id.block:'',combo(g)?`${g.xs.length-1} × ${g.ys.length-1} 双药格`:`${g.xs.filter(v=>v>0).length} 个正浓度`,count(g.points.reduce((n,p)=>n+p.records.length,0))+' 条样本记录'];
  const pick=entries.length<2?'':`<select id="groupSelect" aria-label="选择分析组">${entries.map((s,i)=>`<option value="${i}" ${i===ui.group?'selected':''}>${i+1} · ${esc(short(groupLabel(s),65))}</option>`).join('')}</select>`;
  const n=quality(g).length;
  return `<div class="summary">
    <div class="min0"><div class="suptitle">${chip(samples[ui.key]?.tag||'本地数据',ui.key==='plate'||ui.key==='partial'?'warm':'')}<span>${combo(g)?'双药联用':'单药分析'}</span></div>
    <h1>${esc(label(g))}</h1><div class="context">${fields.filter(Boolean).map(t=>`<span>${esc(t)}</span>`).join('')}</div></div>
    <div class="groupActions">${pick}
    ${n?`<button data-do="qc" class="qcBtn">${icon('flag',16)}${n} 项质量提示 ${icon('chevron',14)}</button>`:''}
    ${plateFor(g)?`<button data-do="plate" class="light">${icon('plate')}查看孔板</button>`:''}</div>
    </div>`;
}
function redraw(options={}){
  const g=G(),p=P(),box=$('plotbox');
  const scroll=options.keepScroll?[box?.scrollLeft||0,box?.scrollTop||0]:[0,0];
  const scroller=$('bottom')?.querySelector('.scroller');
  const dataScroll=options.keepScroll?scroller?.scrollLeft||0:0;
  const caption=ui.payload.name;
  $('crumb').textContent=caption;document.title='MoonCombo · '+short(caption,55);
  $('workspace').innerHTML=header(g)+`<div class="panels">${chartCard(g)}${combo(g)?matrixDetail(g,p):fitBlock(g,p)}</div>
    ${reviewBand(g,p)}<section class="card bottom" id="bottom"></section>
    <p class="citation">${esc(samples[ui.key]?.origin||'仅处理本地导入的表格。请核对读数类型、单位、分组与对照。')}</p>`;
  renderBottom();paintNav();
  if($('plotbox')){$('plotbox').scrollLeft=scroll[0];$('plotbox').scrollTop=scroll[1]}
  const ds=$('bottom').querySelector('.scroller');if(ds)ds.scrollLeft=dataScroll;
  if($('groupSelect'))$('groupSelect').onchange=e=>switchGroup(Number(e.target.value));
  if(options.top)window.scrollTo(0,0);
}
function switchGroup(idx,selected=null,showPlate=false){
  if(!ui.report.groups[idx])return;
  ui.group=idx;
  const g=G();
  if(combo(g)&&!g.points.some(p=>valid(datum(p,ui.metric))))ui.metric='observed';
  ui.sel=Number.isInteger(selected)&&g.points[selected]?selected:choosePoint(g);ui.omit=0;
  ui.tab=showPlate?'plate':'data';ui.page=Math.floor(ui.sel/16);
  redraw({top:!showPlate});
}
function selectCell(index,focus=false,fromTable=false){
  const g=G();if(!g.points[index])return;
  ui.sel=index;ui.omit=0;ui.page=Math.floor(index/16);
  redraw({keepScroll:true});
  if(focus)$('mainChart')?.querySelector('[aria-pressed=true]')?.focus({preventScroll:true});
  if(fromTable)document.querySelector('.inspector').scrollIntoView({block:'nearest'});
}
function errorStop(message){
  ui.processing=false;
  if($('go')){$('go').disabled=false;$('go').textContent='重新分析'}
  $('workspace').setAttribute('aria-busy','false');
  if(!ui.report)$('workspace').innerHTML='';
  inputError(message);
}
function startWorker(){
  if(worker)worker.terminate();
  if(workerUrl)URL.revokeObjectURL(workerUrl);
  workerUrl=URL.createObjectURL(new Blob([pack.worker],{type:'text/javascript'}));
  worker=new Worker(workerUrl);
  booted=false;
  worker.onerror=()=>{worker.terminate();worker=null;errorStop('无法启动本地分析引擎。请用支持 Web Worker 的新版浏览器打开完整 HTML 文件。')};
  worker.onmessage=({data})=>{
    if(data.seq!==ui.seq)return;
    if(data.sheet){
      closePane();
      if(!data.csv){showNotice('未能导出，请重新分析后再试。');return}
      download(data.csv,data.sheet==='audit'?'MoonCombo-audit.csv':'MoonCombo-groups.csv','text/csv;charset=utf-8');
      showNotice('已生成导出文件');return;
    }
    if(data.error){errorStop(data.error);return}
    const {payload,view}=queued;
    ui.processing=false;ui.report=data;ui.payload=payload;ui.key=payload.key;
    if(ui.key==='mine')ui.personal=payload;
    ui.group=Number.isInteger(view.group)&&data.groups[view.group]?view.group:0;
    ui.metric=Object.keys(metrics).includes(view.metric)?view.metric:'bliss';
    ui.compare=view.compare??(payload.key==='gdsc');ui.review=view.review??true;
    if(combo(G())&&!G().points.some(p=>valid(datum(p,ui.metric))))ui.metric='observed';
    ui.sel=Number.isInteger(view.sel)&&G().points[view.sel]?view.sel:choosePoint(G());
    ui.omit=P().omit.some(v=>v.rec===view.omit)?view.omit:0;
    ui.tab=['data','qc','plate','method'].includes(view.tab)?view.tab:ui.key==='plate'?'plate':'data';
    ui.page=Math.floor(ui.sel/16);
    $('failure').hidden=true;$('workspace').setAttribute('aria-busy','false');
    closePane();drawer(false);$('notice').hidden=true;redraw({top:true});
  };
}
function request(payload,view={}){
  if(!payload||typeof payload.text!=='string'||typeof payload.name!=='string'){errorStop('无效的输入表格。');return}
  if(ui.processing&&worker){worker.terminate();worker=null}
  if($('go')&&$('modal').open){$('go').textContent='分析中…';$('go').disabled=true;$('inputError').hidden=true}
  ui.processing=true;$('workspace').setAttribute('aria-busy','true');
  queued={payload,view};ui.seq++;
  try{
    if(!worker)startWorker();
    worker.postMessage({seq:ui.seq,text:payload.text,mode:payload.mode,weights:booted?'':pack.weights});
    booted=true;
  }catch{errorStop('浏览器阻止了本地分析引擎。请确认使用完整的离线 HTML。')}
}
function sample(key){
  if(key==='mine')return ui.personal;
  return {key,name:samples[key].name,text:pack.examples[key],mode:'auto'};
}
function activate(node,keyboard=false){
  const act=node.dataset.do,key=node.dataset.key,idx=Number(node.dataset.index);
  switch(act){
    case 'drawer':drawer(!document.body.classList.contains('drawer'));break;
    case 'sample':drawer(false);request(sample(key));break;
    case 'cell':selectCell(idx,keyboard,node.closest('#bottom,.reviewBand')!=null);break;
    case 'peak':selectCell(choosePoint(G()));break; case 'metric':ui.metric=node.dataset.metric;ui.omit=0;redraw({keepScroll:true});break;
    case 'compare':ui.compare=!ui.compare;redraw({keepScroll:true});break;
    case 'review':ui.review=!ui.review;redraw({keepScroll:true});break;
    case 'omit':ui.omit=ui.omit===idx?0:idx;redraw({keepScroll:true});break;
    case 'tab':setTab(node.dataset.tab);break;
    case 'page':ui.page=idx;renderBottom();$('bottom').scrollIntoView({block:'nearest'});break;
    case 'well':switchGroup(Number(node.dataset.group),idx,true);showNotice('当前记录：'+gView());break;
    case 'control':$('controls').open=true;showNotice(node.title);break;
    case 'selectgroup':switchGroup(idx);break;
    case 'plate':case 'qc':setTab(act);$('bottom').scrollIntoView({block:'start'});break;
    case 'benchmark':benchPane(ui.report?G().kind:'mono');break;
    case 'benchTask':benchPane(key);break;
    case 'help':helpPane();break;
    case 'export':exportPane();break;
    case 'download':saveFile(node.dataset.type);break;
    case 'template':download('\uFEFF'+pack.examples[key],'MoonCombo-'+key+'.csv','text/csv;charset=utf-8');break;
    case 'raw':importPane(true);break;
    case 'import':importPane();break;
    case 'browse':$('filePick').click();break;
    case 'analyze':{
      const text=$('csvInput').value,mode=$('readout').value;
      if(!text.trim())return inputError('请先选择文件，或粘贴带表头的表格。');
      if(ui.payload&&ui.payload.text===text&&ui.payload.mode===mode){closePane();return}
      request({key:'mine',name:draftName,text,mode});break;
    }
    case 'close':closePane();break;
  }
}
function bootstrap(){
  pristine='<!doctype html>\n'+document.documentElement.outerHTML;
  document.querySelectorAll('[data-symbol]').forEach(e=>e.innerHTML=icon(e.dataset.symbol));
  document.addEventListener('click',e=>{
    const btn=e.target.closest('[data-do]');
    if(btn&&!btn.disabled)activate(btn,e.detail===0);
  });
  document.addEventListener('keydown',e=>{
    if(e.key==='Escape')drawer(false);
    if(e.target.matches('g[data-do="cell"]')&&(e.key==='Enter'||e.key===' ')){
      e.preventDefault();activate(e.target,true);
    }
  });
  $('modal').addEventListener('click',e=>{
    if(e.target!==$('modal'))return;
    const r=$('modal').getBoundingClientRect();
    if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)closePane();
  });
  $('modal').addEventListener('close',()=>{$('modalbody').replaceChildren()});
  bindIO();paintNav();
  let view;
  try{view=JSON.parse($('session').textContent)}catch{}
  if(view?.payload&&typeof view.payload.text==='string'){
    const q=view.payload,source=Object.keys(samples).includes(q.key)&&pack.examples[q.key]===q.text?sample(q.key):
      {key:'mine',text:q.text,name:String(q.name||'本地报告'),mode:String(q.mode||'auto')};
    request(source,view);
  }else request(sample('oneil'));
}
document.addEventListener('DOMContentLoaded',bootstrap,{once:true});
