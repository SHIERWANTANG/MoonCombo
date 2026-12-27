function chip(s,cls=''){return `<span class="tag ${cls}">${esc(s)}</span>`}
function readRows(p,metric){
  const omit=p.omit.length>0&&p.scores?.[metric],compact=ui.report.mode==='inhibition';
  const rows=p.records.map((r,i)=>{
    const alt=p.omit[i]?.score?.[metric],picked=r.rec===ui.omit;
    const display=esc((r.well?r.well+' · ':'')+'#'+r.rec);
    const raw=`<span class="barval"><i style="width:${Math.max(0,Math.min(100,r.inhibition))}%"></i><b>${fmt(r.inhibition)}</b></span>`;
    return `<${omit?'button':'div'} class="obsrow ${classIf(picked)}" ${omit?`data-do="omit" data-index="${r.rec}" aria-pressed="${picked}"`:''} title="${esc((r.rep?'重复 '+r.rep+' · ':'')+'读数 '+r.input)}">
     <span>${display}</span>${compact?'':'<span>'+dose(r.input,5)+'</span>'}${raw}
     ${omit?`<span>${scoreText(alt.value,metric,2)}</span><strong>${alt.rank}</strong>`:''}
     </${omit?'button':'div'}>`;
  }).join('');
  const cols='minmax(48px,1fr) '+(compact?'':'minmax(51px,.9fr) ')+'minmax(69px,1.3fr) '+(omit?'minmax(70px,1fr) 38px':'');
  const subset=p.omit.find(v=>v.rec===ui.omit)?.score?.[metric];
  return `<div class="readings" style="--cols:${cols}">
    <div class="obsrow headers"><span>记录号</span>${compact?'':'<span>原读数</span>'}<span>抑制率 %</span>${omit?'<span>移除后值</span><span>排名</span>':''}</div>
    <div class="scrollrecords">${rows}</div></div>
    ${omit?subset?`<div class="preview" id="preview"><div>暂不计入 #${ui.omit}，${metricLabel(metric)} 变为 <b>${scoreText(subset.value,metric)}</b>，排名从 ${p.scores[metric].rank} 变为 <b>${subset.rank}</b>。</div><button class="link" data-do="omit" data-index="0">还原</button></div>`:
      '<p class="subtle">点击一条记录，预览仅移除该条后的变化。原数据始终保留。</p>':''}`;
}
function matrixDetail(g,p){
  const axis=!onRow(p), m=axis?'observed':ui.metric, adj=datum(p,m), score=p.scores?.[m];
  const ref=m==='bliss'?p.ref_bliss:p.ref_hsa;
  const chipRank=score?`<span class="rank">第 <b>${score.rank}</b> / ${score.total} 名</span>`:chip(axis?'单药轴 / 对照':'缺少单药轴','warm');
  const stats=`<div class="readhead"><b>${p.omit.length&&score?'逐条移除的影响':'原始记录'}</b><span>n = ${p.records.length} · SD ${fmt(p.sd)} pp</span></div>`;
  const ia=findPoint(g,p.i,0), ib=findPoint(g,0,p.j);
  const axisLinks=axis?'':[[ia,g.id.drug1],[ib,g.id.drug2]].map(([k,name])=>
    `<button class="axislink" data-do="cell" data-index="${k}" ${k<0?'disabled':''} title="${esc(name)}"><span>${esc(short(name,16))}</span><b>${k>=0?pct(g.points[k].avg):'缺测'}</b></button>`).join('');
  return `<section class="card inspector">
    <div class="cardhead"><h2>${icon('focus',19)}选中剂量</h2>${chipRank}</div>
    <div class="pairline">${esc(short(g.id.drug1,23))} <b>${dose(p.a,6)}</b> × ${esc(short(g.id.drug2,23))} <b>${dose(p.b,6)}</b> µM</div>
    <div class="primaryStat"><div><strong id="primaryValue">${m==='observed'?fmt(adj):signed(adj)}</strong><em>${m==='observed'?'%':'pp'}</em></div>
      <div><b>${metricLabel(m)}</b><small>${axis?'零浓度轴上的实测均值':m==='observed'?'该格全部读数的均值':!valid(adj)?'缺少同剂量单药读数':'实测 '+pct(p.avg)+' − 参照 '+pct(ref)}</small></div>
    </div>
    ${axis?'':`<div class="axislist">${axisLinks}</div>`}
    ${stats}${readRows(p,m)}
    ${!axis&&p.records.length===1?'<p class="subtle">只有一条记录，无法做逐条移除分析。</p>':''}
    </section>`;
}
function fitBlock(g,p){
  const c=g.curve,f=c.fit;
  const r=f?.relative_ok?dose(f.midpoint):'—',a=dose(f?.absolute50);
  const tip=f?.flags[0]||(!f?'至少需要 5 个正浓度。':'');
  const validGroup=f&&f.relative_ok;
  return `<section class="card inspector">
    <div class="cardhead"><h2>单药拟合</h2>${chip(f?'4PL · '+(validGroup?'已拟合':'需复核'):'仅描述',validGroup?'':'warm')}</div>
    <div class="halves"><div><small>相对 IC₅₀ · µM</small><b id="rel50">${r}</b></div><div><small>绝对 IC₅₀ · µM</small><b id="abs50">${a}</b></div></div>
    ${tip?`<p class="miniWarn">${icon('info',15)}${esc(tip)}</p>`:''}
    <details class="auditHelp"><summary>交叉核对 50% 交点</summary><p class="subtle">对数线性插值 ${dose(c.checks?.linear50)} µM，保序后插值 ${dose(c.checks?.isotonic50)} µM。按各自端点跨越条件找首个上穿，仅供核对，不补填 4PL 缺值。</p></details>
    <dl class="fitgrid">${[['最高实测均值',pct(c.peak)],['归一化 AUC',pct(c.normalized_auc)],['Hill 斜率',fmt(f?.hill)],['R²',fmt(f?.r2,3)],['下 / 上平台',fmt(f?.bottom,1)+' / '+fmt(f?.top,1)],['RMSE',fmt(f?.rmse)+' pp']].map(([k,v])=>`<div><dt>${k}</dt><dd>${v}</dd></div>`).join('')}</dl>
    <div class="readhead"><b>${dose(p.a,6)} µM · ${pct(p.avg)}</b><span>n = ${p.records.length} · SD ${fmt(p.sd)}</span></div>
    ${readRows(p,'observed')}
    ${p.omit_dose?`<p class="subtle">遮住这个浓度后，相对 IC₅₀ 为 ${dose(p.omit_dose.relative)}，绝对 IC₅₀ 为 ${dose(p.omit_dose.absolute)} µM。横线表示无法可靠报告。</p>`:''}
  </section>`;
}
function reviewBand(g,p){
  const r=p.review;
  const list=g.points.map((v,i)=>[v,i]).filter(([v])=>v.review).sort(([a],[b])=>Math.abs(b.avg-b.review.predicted)-Math.abs(a.avg-a.review.predicted));
  const step=`<button data-do="cell" data-index="${list[0]?.[1]}" class="link">定位偏差最大点 ${icon('arrow',14)}</button>`;
  const modelSwitch=toggle('review','显示复核',ui.review);
  const note=combo(g)?'需要完整的单药轴和双药格，每轴至少 3 个正浓度。':'需要至少 7 个不同的正浓度。';
  let panel='';
  if(!ui.review){
    panel='<span class="subtle">已隐藏遮挡预测和相关标记，实测数据、拟合与排名保持不变。</span>';
  }else if(!list.length){
    panel=`<span class="subtle">当前组没有可复核的内点。${note}</span>`;
  }else if(r){
    panel=`<div class="modelvalues">
    ${[['实测',pct(p.avg)],['邻点插值',pct(r.linear)],['模型预测',pct(r.predicted)],['实测 − 预测',signed(p.avg-r.predicted)+' pp'],['验证集 P90',fmt(r.reference_p90)+' pp']].map(([k,v])=>`<div><small>${k}</small><b>${v}</b></div>`).join('')}</div>
    <p class="subtle">${p.alert?'此点偏差超过原验证集的 P90。':'此点偏差在原验证集的 P90 以内。'}预测不参与排名。不同平台偏差可能很大，标记只供回查。</p>`;
  }else{
    panel=`<span class="subtle">当前点缺少两侧相邻正浓度，模型不外推。${g.reviewed} 个可复核内点中有 ${g.alerts} 个超过原验证集 P90。</span>`;
  }
  return `<section class="card reviewBand"><div class="cardhead"><h2>${icon('layers',18)}遮挡复核</h2>${ui.review&&list.length?step:''}${modelSwitch}</div><div class="inner">${panel}</div></section>`;
}
function plateFor(g){return ui.report.plates.find(p=>p.id===g.id.plate)}
function platePanel(pc){
  const cols=pc.size===384?24:12, rows=pc.size/cols;
  const occupied=new Map();
  const view=gView();
  for(const c of pc.controls)if(c.well)occupied.set(c.well,{c});
  ui.report.groups.forEach((s,group)=>{
    if(s.id.plate!==pc.id)return;
    s.points.forEach((p,k)=>p.records.forEach(r=>{if(r.well)occupied.set(r.well,{group,k,r})}));
  });
  let grid='<i></i>';
  for(let j=1;j<=cols;j++)grid+=`<small>${j}</small>`;
  for(let i=0;i<rows;i++){
    const letter=String.fromCharCode(65+i);grid+=`<small>${letter}</small>`;
    for(let j=1;j<=cols;j++){
      const well=letter+j,hit=occupied.get(well);
      if(!hit){grid+='<i class="emptyWell"></i>';continue}
      const {r,c,group,k}=hit;
      const selected=group===ui.group&&k===ui.sel;
      const color=c?(c.role==='blank'?'#bcc7d0':'#ffbd71'):shade(r.inhibition,'observed',100)[0];
      let caption=c?`${well} · ${c.role==='blank'?'空白':'溶剂对照'} · ${c.input}`:`${well} · #${r.rec} · 抑制率 ${pct(r.inhibition)}`;
      grid+=`<button data-do="${c?'control':'well'}" data-group="${group??-1}" data-index="${k??c.rec}" class="well ${classIf(selected)}" style="background:${color}" title="${caption}" aria-label="${caption}"></button>`;
    }
  }
  const controls=pc.controls.map(r=>tr(['#'+r.rec,esc(r.well||'—'),r.role==='blank'?'空白':'溶剂对照',dose(r.input,7)])).join('');
  return `<div class="platebody"><div class="line wrap"><b>${esc(pc.id||'当前板')} · ${pc.size} 孔</b>${chip(pc.wells+' 个已定位孔')}${valid(pc.blank)?`<span>空白均值 ${dose(pc.blank,6)} · 溶剂对照均值 ${dose(pc.vehicle,6)}</span>`:''}</div>
  <div class="scroller"><div class="plategrid" style="grid-template-columns:24px repeat(${cols},1fr);min-width:${cols*26}px">${grid}</div></div>
  <p class="subtle">深绿表示抑制率较高，红色表示负值，轮廓线标出当前坐标。${controls?'蓝灰为空白，橙色为溶剂对照。':''}空心孔没有数据。当前选择 ${esc(view)}。</p>
  ${controls?`<details id="controls"><summary>对照原始值（${pc.controls.length}）</summary>${markupTable(['记录','孔位','类型','信号'],controls)}</details>`:''}</div>`;
}
function gView(){return P().records.slice(0,12).map(r=>r.well||'#'+r.rec).join('、')}
function quality(g){
  const pc=plateFor(g);
  return [...g.flags.filter(s=>ui.review||!s.includes('P90')),...(pc?.flags||[])];
}
function detailsPanel(g){
  const flags=quality(g);
  const sens=g.points.filter(p=>p.omit_dose);
  const extra=sens.length?`<p>每次暂时移除整个浓度后，${sens.length} 次重拟合中有 ${sens.filter(p=>valid(p.omit_dose.absolute)).length} 次可报告绝对 IC₅₀，范围为 ${arrminmax(sens.map(p=>p.omit_dose.absolute).filter(valid))} µM。该范围仅描述敏感性。</p>`:'';
  const alerts=g.points.map((p,k)=>({p,k})).filter(o=>featureMark(o.p));
  return `<div class="qualityBody"><ul>${flags.length?flags.map(f=>`<li>${esc(f)}</li>`).join(''):'<li>当前规则未触发额外提示，仍需核对实验设计和记录独立性。</li>'}</ul>
  ${extra}${alerts.length?`<div class="line wrap">${alerts.map(({p,k})=>`<button class="light" data-do="cell" data-index="${k}">${dose(p.a)} ${combo(g)?' × '+dose(p.b):''} µM · ${signed(p.avg-p.review.predicted)} pp</button>`).join('')}</div>`:''}
  <p class="subtle">提示用于发现值得回看的数据。重复记录之间可能相关，SD 不等同于独立样本的置信区间。负读数和超过 100% 的读数保留原值。</p></div>`;
}
function dataPanel(g){
  const paired=combo(g);
  const head=[esc(short(g.id.drug1,20))+' µM',...(paired?[esc(short(g.id.drug2,20))+' µM']:[]),'记录数','抑制率 %','SD (pp)',...(paired?['ΔHSA','ΔBliss']:['移除此浓度后绝对 IC₅₀ (µM)']),...(ui.review?['预测 %','偏差 (pp)']:[]),'记录号'];
  const n=16,start=ui.page*n;
  const rows=g.points.slice(start,start+n).map((p,j)=>{
    const k=j+start;
    return tr([`<button class="link" data-do="cell" data-index="${k}">${dose(p.a,7)}</button>`,...(paired?[dose(p.b,7)]:[]),p.records.length,fmt(p.avg),fmt(p.sd),
    ...(paired?[signed(datum(p,'hsa')),signed(datum(p,'bliss'))]:[dose(p.omit_dose?.absolute)]),
    ...(ui.review?[fmt(p.review?.predicted),p.review?`<span class="${featureMark(p)?'warn':''}">${signed(p.avg-p.review.predicted)}</span>`:'—']:[]),
    esc(p.records.slice(0,5).map(r=>r.rec).join(', ')+(p.records.length>5?'…':''))],
    classIf(k===ui.sel),`data-do="cell" data-index="${k}"`);
  }).join('');
  return markupTable(head,rows,'dataTbl')+pagination(ui.page,g.points.length,n,'page');
}
function renderBottom(){
  const g=G(), pc=plateFor(g), flags=quality(g);
  const tabs=[['data','坐标明细',g.points.length],['qc','质量提示',flags.length],...(pc?[['plate','孔板布局',pc.size]]:[]),['method','计算说明','']];
  if(!tabs.some(t=>t[0]===ui.tab))ui.tab='data';
  const content=ui.tab==='data'?dataPanel(g):ui.tab==='qc'?detailsPanel(g):ui.tab==='plate'?platePanel(pc):methods(g);
  $('bottom').innerHTML=`<div class="tabs">${tabs.map(([tab,name,n])=>`<button data-do="tab" data-tab="${tab}" aria-pressed="${ui.tab===tab}" class="${classIf(ui.tab===tab)}">${name} ${n!==''?`<small class="${tab==='qc'&&n?'warn':''}">${n}</small>`:''}</button>`).join('')}</div>${content}`;
}
