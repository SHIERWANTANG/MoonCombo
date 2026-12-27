function download(data,file,type='text/plain;charset=utf-8'){
  const blob=data instanceof Blob?data:new Blob([data],{type});
  const url=URL.createObjectURL(blob), a=document.createElement('a');
  a.href=url;a.download=file;document.body.appendChild(a);a.click();a.remove();
  setTimeout(()=>URL.revokeObjectURL(url),30000);
}
function safeField(value){
  let raw=String(value??'');
  // Spreadsheet formulas, including leading whitespace and fullwidth variants.
  if(typeof value==='string'&&/^[\s\u0000-\u001f]*[=+\-@＝＋－＠]/u.test(raw))raw="'"+raw;
  return '"'+raw.replaceAll('"','""')+'"';
}
function csvBytes(rows){
  return '\uFEFF'+rows.map(row=>row.map(safeField).join(',')).join('\r\n')+'\r\n';
}
function csvGroups(){
  const cols=['group','cell','time','plate','drug1','drug2','mode','coordinates','rel_ic50_uM','abs_ic50_uM','check_log_linear_uM','check_isotonic_uM','observed_peak_pct','log10_auc','normalized_auc_pct','fit_bottom','fit_top','hill','r_squared','rmse_pp','flags'];
  const rows=[cols];
  for(const s of ui.report.groups){
    const d=s.id,c=s.curve,f=c?.fit;
    rows.push([d.block,d.cell,d.time,d.plate,d.drug1,d.drug2,ui.report.mode,s.points.length,f?.relative_ok?f.midpoint:null,f?.absolute50,c?.checks?.linear50,c?.checks?.isotonic50,c?.peak,c?.log_auc,c?.normalized_auc,f?.bottom,f?.top,f?.hill,f?.r2,f?.rmse,quality(s).join(' | ')]);
  }
  return csvBytes(rows);
}
function csvDetails(){
  const cols=['group','cell','time','plate','drug1','drug2','conc1_uM','conc2_uM','record','rep','well','role','mode','input','inhibition_pct','n','mean_pct','sd_pp','ref_hsa_pct','ref_bliss_pct','delta_hsa_pp','delta_bliss_pp','rank_obs','rank_hsa','rank_bliss','omit_record_mean_pct','omit_record_rank_obs','omit_record_delta_hsa_pp','omit_record_rank_hsa','omit_record_delta_bliss_pp','omit_record_rank_bliss','omit_dose_rel_ic50_uM','omit_dose_abs_ic50_uM','masked_linear_pct','masked_gb3_pct','residual_pp','validation_p90_pp','review_flag'];
  const rows=[];
  for(const s of ui.report.groups){
    const d=s.id;
    for(const p of s.points)p.records.forEach((record,i)=>{
      const score=p.scores,prev=p.omit[i]?.score,r=ui.review?p.review:null;
      rows.push([d.block,d.cell,d.time,d.plate,d.drug1,d.drug2,p.a,combo(s)?p.b:null,record.rec,record.rep,record.well,'sample',ui.report.mode,record.input,record.inhibition,p.records.length,p.avg,p.sd,p.ref_hsa,p.ref_bliss,score?.hsa?.value,score?.bliss?.value,score?.observed.rank,score?.hsa?.rank,score?.bliss?.rank,prev?.observed.value,prev?.observed.rank,prev?.hsa?.value,prev?.hsa?.rank,prev?.bliss?.value,prev?.bliss?.rank,p.omit_dose?.relative,p.omit_dose?.absolute,r?.linear,r?.predicted,r?p.avg-r.predicted:null,r?.reference_p90,r?Number(p.alert):null]);
    });
  }
  for(const plate of ui.report.plates)for(const r of plate.controls){
    const v=['','','',plate.id,'','','','',r.rec,'',r.well,r.role,ui.report.mode,r.input];
    rows.push(v.concat(Array(cols.length-v.length).fill(null)));
  }
  rows.sort((a,b)=>a[8]-b[8]);
  return csvBytes([cols,...rows]);
}
function exportImage(){
  const svg=$('mainChart').cloneNode(true);
  const {width:w,height:h}=svg.viewBox.baseVal;
  svg.removeAttribute('style');
  svg.querySelectorAll('[data-do]').forEach(e=>['tabindex','data-do','data-index','role','aria-pressed'].forEach(k=>e.removeAttribute(k)));
  const group=G(),dual=combo(group);
  const legend=dual?`${metricLabel(ui.metric)} (${ui.metric==='observed'?'%':'pp'})    |    灰色轴为实测抑制率 (%)`:
    '单药 · 平均抑制率 ± SD     |    4PL 拟合或均值连线';
  const entries=dual?[]:joined(group);
  const footerNote=ui.review&&group.alerts?'橙色标记供复核  ·  ':'';
  const fullHeight=h+119+entries.length*21;
  let foot='';
  for(const [i,g] of entries.entries()){
    foot+=`<circle cx="32" cy="${h+88+21*i}" r="4.5" fill="${palette[i]}"/>`+textAt(45,h+92+21*i,short(groupLabel(g),60),12,'text-anchor="start"');
  }
  const content=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w+40} ${fullHeight}" width="${w+40}" height="${fullHeight}" fill="#163d40" font-family="Segoe UI,Microsoft YaHei,sans-serif">
  <rect width="100%" height="100%" fill="white"/>${textAt(27,29,short(groupLabel(group),49),17,'font-weight="600"')}
  ${textAt(27,52,legend,13)}
  <g transform="translate(20,66)" text-anchor="middle">${svg.innerHTML}</g>
  ${foot}${textAt(27,fullHeight-13,footerNote+'MoonCombo 0.1.0  ·  '+short(ui.payload.name,32)+'  ·  仅供体外研究',11,'fill="#536e72"')}</svg>`;
  const xml=new DOMParser().parseFromString(content,'image/svg+xml');
  if(xml.querySelector('parsererror'))throw new Error('图表包含无法写入 SVG 的字符');
  return {content,w:w+40,h:fullHeight};
}
async function saveImage(kind){
  const {content,w,h}=exportImage();
  if(kind==='svg'){download(content,'MoonCombo.svg','image/svg+xml;charset=utf-8');return}
  const url=URL.createObjectURL(new Blob([content],{type:'image/svg+xml;charset=utf-8'}));
  try{
    const img=new Image();
    img.src=url;await img.decode();
    const canvas=document.createElement('canvas');
    const scale=Math.min(3,4800/Math.max(w,h));
    canvas.width=Math.round(w*scale);canvas.height=Math.round(h*scale);
    const ctx=canvas.getContext('2d');ctx.drawImage(img,0,0,canvas.width,canvas.height);
    const result=await new Promise(resolve=>canvas.toBlob(resolve,'image/png'));
    if(!result)throw new Error('PNG 编码失败');
    download(result,'MoonCombo.png');
  }finally{URL.revokeObjectURL(url)}
}
function snapshot(){
  const tag='<script id="session" type="application/json">';
  const at=pristine.indexOf(tag),end=pristine.indexOf('<'+'/script>',at);
  if(at<0||end<0)throw new Error('缺少报告模板');
  const {payload,group,sel,metric,omit,compare,review,tab}=ui;
  const json=JSON.stringify({payload,group,sel,metric,omit,compare,review,tab})
    .replaceAll('<','\\u003c').replaceAll('>','\\u003e').replaceAll('&','\\u0026');
  download(pristine.slice(0,at+tag.length)+json+pristine.slice(end),'MoonCombo-report.html','text/html;charset=utf-8');
}
function exportPane(){
  const opts=[
    ['audit','table','逐条核查 CSV','所有组的读数、参考值、排名与敏感性，包含对照'],
    ['summary','file','分组汇总 CSV','各组拟合、面积与质量提示'],
    ['json','file','完整分析 JSON','完整输出，包含全部模型复核结果'],
    ...($('mainChart')?[['svg','image','当前图表 SVG','可缩放的矢量图'],['png','image','当前图表 PNG','适合放入汇报或课件']]:[]),
    ['session','save','可交互离线报告 HTML','包含当前原始表格、视图和模型，分享前请检查隐私']
  ];
  openPane('导出结果',`<div class="choices">${opts.map(([k,ic,name,desc])=>`<button data-do="download" data-type="${k}">${icon(ic,21)}<span><b>${name}</b><small>${desc}</small></span>${icon('export',16)}</button>`).join('')}</div><p class="subtle padded">移除预览不改写原始表格。CSV 对可能触发公式的文字字段加单引号。关闭复核时 CSV 隐藏模型列的值。</p>`,'small');
}
async function saveFile(kind){
  try{
    if(kind==='session')snapshot();
    else if(kind==='svg'||kind==='png')await saveImage(kind);
    else if(kind==='json')download(JSON.stringify(ui.report),'MoonCombo.json','application/json');
    else if(kind==='summary')download(csvGroups(),'MoonCombo-groups.csv','text/csv;charset=utf-8');
    else if(kind==='audit')download(csvDetails(),'MoonCombo-audit.csv','text/csv;charset=utf-8');
    closePane();showNotice('已生成导出文件');
  }catch(e){showNotice(e.message||'导出失败，请重试',5000)}
}
function importPane(raw=false){
  const source=raw?ui.payload:null;
  draftName=source?.name||'粘贴的数据';
  const main=`<div class="form">
  <div class="droparea"><input id="filePick" type="file" accept=".csv,.tsv,.txt,text/csv,text/tab-separated-values" hidden>
  <button class="light" data-do="browse">${icon('upload')}选择文件</button><span id="picked">${source?esc(source.name):'或拖入 CSV / TSV，使用 UTF-8 编码'}</span></div>
  <div class="formline"><label for="csvInput">表格内容</label><select id="readout" aria-label="读数类型">${Object.entries(modeName).map(([v,l])=>`<option value="${v}" ${source?.mode===v?'selected':''}>${l}</option>`).join('')}</select></div>
  <textarea id="csvInput" spellcheck="false" placeholder="直接粘贴带表头的表格，例如&#10;drug,dose,unit,inhibition&#10;A,0.1,uM,23.4&#10;A,1,uM,65.8"></textarea>
  <div class="templates"><span>下载示例</span> ${Object.entries(samples).map(([k,item])=>`<button data-do="template" data-key="${k}">${esc(item.name)}</button>`).join('')}</div>
  <p class="subtle">每行一个读数，百分数请写 85 而非 0.85。原始信号需包含同板对照。浓度支持 pM、nM、µM、mM、M。最多 20,000 条。分析成功后只保留最近一份本地导入。</p>
  <div role="alert" id="inputError" hidden></div>
  <div class="formline actions"><span>${icon('lock',15)}仅在本机分析</span><button class="primary" id="go" data-do="analyze">开始分析 ${icon('arrow')}</button></div>
  </div>`;
  openPane(raw?'原始数据与重新分析':'导入数据',main,'wide');
  $('csvInput').value=source?.text||'';
  $('filePick').onchange=e=>readFile(e.target.files[0]);
  $('csvInput').addEventListener('input',()=>{$('inputError').hidden=true;if(source&&$('csvInput').value!==source.text){draftName='编辑的数据';$('picked').textContent=draftName}});
}
function inputError(message){
  const el=$('modal').open&&$('inputError')?$('inputError'):$('failure');
  el.hidden=false;el.textContent=message;el.scrollIntoView({block:'nearest'});
}
async function readFile(file){
  if(!file)return;
  if(!$('modal').open||!$('csvInput'))importPane();
  const dest=$('csvInput');
  if(file.size>24000000||!/\.(csv|tsv|txt)$/i.test(file.name)){
    inputError('请选择 UTF-8 的 CSV、TSV 或 TXT 文件，文件最大 24 MB。');return;
  }
  try{
    const txt=new TextDecoder('utf-8',{fatal:true}).decode(await file.arrayBuffer());
    if(dest!==$('csvInput')||!$('modal').open)return;
    dest.value=txt;draftName=file.name;$('picked').textContent=draftName;
    $('inputError').hidden=true;$('readout').value='auto';
  }catch{inputError('文件无法按 UTF-8 读取，请另存为 CSV UTF-8 或贴入表格内容。')}
}
function bindIO(){
  const files=e=>Array.from(e.dataTransfer?.types||[]).includes('Files');
  document.addEventListener('dragover',e=>{if(files(e)){e.preventDefault();$('dropHint').hidden=false}});
  document.addEventListener('dragleave',e=>{if(!e.relatedTarget)$('dropHint').hidden=true});
  document.addEventListener('drop',e=>{
    $('dropHint').hidden=true;if(!files(e))return;e.preventDefault();
    if(e.dataTransfer.files.length!==1){showNotice('请每次只拖入一个表格');return} readFile(e.dataTransfer.files[0]);
  });
}
