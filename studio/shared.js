// All imported labels and attributes go through esc(). No imported HTML is trusted.
const $ = id => document.getElementById(id);
const esc = x => String(x ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const pack = JSON.parse($('bundle').textContent);
const samples = {
  oneil: {name:'O’Neil 联用筛选',desc:'OCUBM · 4 × 4',icon:'matrix',tag:'公开数据',origin:'O’Neil • SynergyFinder 示例第 1 块。重复标签依每个坐标的出现次序生成，不能据此推断独立生物学重复。'},
  gdsc: {name:'GDSC 单药曲线',desc:'3 个细胞模型',icon:'curve',tag:'公开数据',origin:'GDSC1 • DrugComb 1.5，来自开发样本的三个区块。用作交互演示，未用作独立验证。'},
  plate:{name:'孔板质控',desc:'96 孔 · 原始信号',icon:'plate',tag:'模拟数据',origin:'模拟的同板空白、溶剂对照和样本信号。有一条偏离较大的记录，可查看孔位和对均值的影响。'},
  partial:{name:'部分响应',desc:'相对与绝对 IC₅₀',icon:'curve',tag:'模拟数据',origin:'模拟的存活率读数。响应有清晰的相对中点，但最高抑制率未达 50%。'},
};
const metrics={observed:'实测抑制率',hsa:'ΔHSA',bliss:'ΔBliss'};
const modeName={auto:'根据表头识别',inhibition:'抑制率 %',viability:'存活率 %',signal:'原始信号'};
const palette=['#087d74','#cc6237','#536bb1','#99548d','#8b781d','#297499'];
const ui={payload:null, personal:null, group:0, key:'', sel:0, omit:0, metric:'bliss', tab:'data', page:0, compare:true, review:true, seq:0, processing:false, report:null};
let pristine, worker, workerUrl, booted=false, queued, toastId, draftName='粘贴的数据';
const icons={
  menu:'M3 6h18M3 12h18M3 18h18',
  upload:'M12 16V3m-5 5 5-5 5 5M4 14v5a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-5',
  export:'M12 3v13m-5-5 5 5 5-5M4 15v4a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-4',
  table:'M3 5a1 1 0 0 1 1-1h16a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1ZM3 9h18M3 14.5h18M9 9v11',
  matrix:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  curve:'M3 3v18h18M6 17c12 0 3-11 15-11',
  plate:'M3 4h18v16H3zM7.5 9h.1m4.4 0h.1m4.4 0h.1M7.5 15h.1m4.4 0h.1m4.4 0h.1',
  chart:'M4 20V11m5 9V5m6 15v-8m5 8V3',
  book:'M12 6C9 4 6 3 2 4v15q5-1 10 2 5-3 10-2V4q-5-1-10 2v15',
  down:'m6 9 6 6 6-6',chevron:'m9 6 6 6-6 6',close:'m6 6 12 12m0-12L6 18',
  info:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 11v5m0-9v.3',
  flag:'M3 20 12 4l9 16ZM12 10v4m0 2.5v.1',
  focus:'M3 9V4h5m8 0h5v5M3 15v5h5m8 0h5v-5M16 12a4 4 0 1 1-8 0 4 4 0 1 1 8 0',
  arrow:'M4 12h16m-6-6 6 6-6 6',
  file:'M5 3h9l5 5v13H5zM14 3v5h5M8 12h8m-8 4h5',
  save:'M4 3h12l4 4v14H4zM8 3v6h7V3M8 21v-7h8v7',
  image:'M3 4h18v16H3zM3 17l6-6 4 4 3-3 5 5M17 8a1 1 0 1 0-2 0 1 1 0 1 0 2 0',
  lock:'M7 11V7a5 5 0 1 1 10 0v4M4 11h16v10H4zM12 15v2',
  layers:'m3 7 9-4 9 4-9 4zM3 12l9 4 9-4M3 17l9 4 9-4',
  back:'M3 12h18M9 6l-6 6 6 6',
};
function icon(k,n=17){return `<svg class="ic" width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${k==='plate'?2.4:1.75}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${icons[k]||icons.info}"/></svg>`}
const valid = Number.isFinite;
const fmt=(v,d=2)=>valid(v)?(Math.abs(v)<0.5*10**(-d)?'0.'+'0'.repeat(d):v.toFixed(d)).replace(/\.$/,''):'—';
const signed=(v,d=2)=>valid(v)?(v>=0.5*10**(-d)?'+':'')+fmt(v,d):'—';
const dose=(x,n=4)=>valid(x)?String(Number(x.toPrecision(n))):'—';
const pct=(x,d=2)=>valid(x)?fmt(x,d)+'%':'—';
const count=n=>Number(n).toLocaleString('en-US');
const G=()=>ui.report.groups[ui.group], P=()=>G().points[ui.sel], combo=g=>g.kind==='combo';
const metricLabel=m=>metrics[m]||'实测抑制率';
const datum=(p,m=ui.metric)=>m==='observed'?p?.avg:p?.scores?.[m]?.value;
const scoreText=(v,m=ui.metric,d=2)=>m==='observed'?pct(v,d):signed(v,d);
const label=g=>g.id.drug1+(combo(g)?' × '+g.id.drug2:'');
const groupLabel=g=>[label(g),g.id.cell,g.id.time,g.id.plate,g.id.block&&'组 '+g.id.block].filter(Boolean).join(' · ');
const classIf=(yes,cls='active')=>yes?cls:'';
const featureMark=p=>ui.review&&p.alert;
function findPoint(g,i,j=0){return g.points.findIndex(p=>p.i===i&&p.j===j)}
function setTab(tab){ui.tab=tab; ui.page=0; renderBottom()}
function showNotice(text,delay=3200){
  clearTimeout(toastId);$('notice').textContent=text;$('notice').hidden=false;
  toastId=setTimeout(()=>$('notice').hidden=true,delay);
}
function openPane(title,html,size=''){
  const dialog=$('modal');
  $('modaltitle').textContent=title; $('modalbody').innerHTML=html;
  dialog.className=size; if(!dialog.open)dialog.showModal(); $('modalbody').scrollTop=0;
  drawer(false);
}
function closePane(){if($('modal').open)$('modal').close()}
function drawer(on){document.body.classList.toggle('drawer',on)}
function toggle(action,text,on){
  return `<button data-do="${action}" class="toggle" role="switch" aria-checked="${on}"><span></span>${text}</button>`;
}
function markupTable(head,body,cls=''){
  return `<div class="scroller"><table class="${cls}"><thead><tr>${head.map(s=>`<th scope="col">${s}</th>`).join('')}</tr></thead><tbody>${body}</tbody></table></div>`;
}
function tr(values,cls='',props=''){return `<tr class="${cls}" ${props}>${values.map(v=>`<td>${v}</td>`).join('')}</tr>`}
function pagination(page,len,n,action){
  const last=Math.ceil(len/n)-1;
  if(last<1)return '';
  return `<div class="paginate"><span>第 ${page+1} / ${last+1} 页 · ${count(len)} 条</span>
    <button class="light" data-do="${action}" data-index="${page-1}" ${page===0?'disabled':''}>上一页</button>
    <button class="light" data-do="${action}" data-index="${page+1}" ${page>=last?'disabled':''}>下一页</button></div>`;
}
function limits(arr){
  let min=Infinity,max=-Infinity;
  for(const n of arr){if(valid(n)){min=Math.min(n,min);max=Math.max(max,n)}}
  return [min,max];
}
function onRow(p){return p.a>0&&p.b>0}
function choosePoint(g){
  const hits=g.points.map((p,k)=>({p,k}));
  if(combo(g)){
    const best=hits.find(({p})=>p.scores?.[ui.metric]?.rank===1);
    return best?.k ?? hits.find(({p})=>onRow(p))?.k ?? 0;
  }
  return hits.find(({p})=>featureMark(p))?.k ?? Math.floor(hits.length/2);
}
function short(s,n){return String(s).length>n?Array.from(String(s)).slice(0,n-1).join('')+'…':String(s)}
function arrminmax(nums,format=dose){if(!nums.length)return '—';const [a,b]=limits(nums);return format(a)+(a===b?'':' – '+format(b))}
function clickAttrs(k,text){
  return `data-do="cell" data-index="${k}" tabindex="0" role="button" aria-pressed="${k===ui.sel}" aria-label="${esc(text)}"`;
}
