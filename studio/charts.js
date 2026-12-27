function mix(a,b,f){
  return 'rgb('+a.map((v,i)=>Math.round(v+(b[i]-v)*Math.max(0,Math.min(1,f)))).join(',')+')';
}
function shade(v,mode,scale){
  const t=Math.min(1,Math.abs(v)/scale);
  const zero=[241,246,244], mid=v>=0?[137,211,192]:[252,186,141], high=v>=0?[2,102,100]:[170,64,38];
  const c=t<.47?mix(zero,mid,t/.47):mix(mid,high,(t-.47)/.53);
  return [c,t>.79?'#ffffff':'#102f34'];
}
function svgStart(w,h,title){
  return `<svg id="mainChart" class="mainChart ${w<=610?'phone':'wideplot'}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" font-family="Segoe UI, Microsoft YaHei, Arial, sans-serif" fill="#22474b" role="group" aria-label="${esc(title)}" text-anchor="middle" style="min-width:${w<=610?0:Math.round(w*.79)}px;${h>510||w>690?'max-height:none':''}"><title>${esc(title)}</title>`;
}
function textAt(x,y,t,size=13,extra=''){
  return `<text x="${x}" y="${y}" font-size="${size}" ${extra}>${esc(t)}</text>`;
}
function matrixChart(g){
  const nx=g.xs.length,ny=g.ys.length, gap=4;
  const left=92,top=60, w=Math.max(600,left+ny*73+12);
  const cw=(w-left-12)/ny,ch=nx>6?47:Math.min(78,310/nx),h=Math.ceil(top+nx*ch+12);
  const labelA=short(g.id.drug1,Math.max(9,Math.floor(nx*ch/9)-5))+'  (µM)';
  const labelB=short(g.id.drug2,35)+'  (µM)';
  const m=ui.metric,rel=m!=='observed';
  const vs=g.points.filter(onRow).map(p=>datum(p,m)).filter(valid);
  const [a,b]=vs.length?limits(vs):[0,0];
  const limit=rel?Math.max(10,Math.ceil(Math.max(Math.abs(a),Math.abs(b))/10)*10):100;
  const map=new Map(g.points.map((p,k)=>[p.i*ny+p.j,k]));
  let out=svgStart(w,h,groupLabel(g)+' · '+metricLabel(m));
  out+=textAt(left+ny*cw/2,18,labelB,14,'font-weight="600"');
  out+=textAt(0,0,labelA,14,`font-weight="600" transform="translate(17,${top+nx*ch/2}) rotate(-90)"`);
  for(let j=0;j<ny;j++){
    out+=textAt(left+(j+.5)*cw,47,dose(g.ys[j],5),13.5,'fill="#466366"');
  }
  for(let i=0;i<nx;i++){
    const cy=top+(i+.5)*ch;
    out+=textAt(left-12,cy+5,dose(g.xs[i],5),13.5,'text-anchor="end" fill="#466366"');
    for(let j=0;j<ny;j++){
      const k=map.get(i*ny+j), p=g.points[k],selected=k===ui.sel,axis=i===0||j===0;
      const val=axis?p?.avg:datum(p),real=valid(val);
      const [bg,ink]=!real?['#fafbfb','#849596']:axis?['#eef1f3','#465f68']:shade(val,m,limit);
      const x=left+j*cw+gap/2,y=top+i*ch+gap/2, rw=cw-gap,rh=ch-gap;
      const s=!p?'缺测':!real?'缺轴':axis?pct(val,1):rel?signed(val,1):fmt(val,1);
      const title=`${g.id.drug1} ${dose(g.xs[i])} µM，${g.id.drug2} ${dose(g.ys[j])} µM，${axis?'实测抑制率':metricLabel(m)} ${s}${p?', n='+p.records.length:''}`;
      const fs=Math.min(axis?14:17,Math.max(9,(rw-13)/Math.max(3,s.length)*1.68));
      out+=`<g transform="translate(${x},${y})" ${p?clickAttrs(k,title):''}>
      <title>${esc(title)}</title><rect class="tile" width="${rw}" height="${rh}" rx="6" fill="${bg}" ${!real?'stroke="#c7d7d7" stroke-dasharray="3 3"':''}/>
      ${textAt(rw/2,rh/2+fs*.35,s,fs,`fill="${ink}" font-weight="${axis?500:650}"`)}
      ${p&&featureMark(p)?`<circle cx="${rw-10}" cy="10" r="4" fill="#ffad48" stroke="white" stroke-width="1.3"/>`:''}
      ${selected?`<rect x="1" y="1" width="${rw-2}" height="${rh-2}" rx="6" stroke="#123e43" stroke-width="3" fill="none"/><rect x="3.2" y="3.2" width="${rw-6.4}" height="${rh-6.4}" rx="4" stroke="#fff" stroke-width="1.75" fill="none"/>`:''}</g>`;
    }
  }
  out+='</svg>';
  const markNeg=rel||a<0;
  const legend=`<div class="scale"><span>${markNeg?'−'+limit:'0'}</span><i class="${markNeg?'diverge':''}"></i><span>${rel?'+':''}${limit}${rel?' pp':'%'}</span></div>`;
  return `<div class="plotbox" id="plotbox">${out}</div>
    <div class="legend">${legend}<span><i class="graybox"></i>单药轴与对照显示实测 %</span>${vs.length?'<button data-do="peak" class="link">定位最高值</button>':''}</div>
    <p class="chartnote">${rel?'差值 = 实测抑制率 − '+(m==='hsa'?'HSA':'Bliss')+' 参照值，单位为百分点（pp）。':'每格为原始记录的抑制率均值，超出色阶的值仍按原数显示。'}点击格子查看记录。</p>`;
}
function joined(g){
  const rest=ui.report.groups.filter(o=>o!==g&&!combo(o));
  return [g,...(ui.compare?rest.slice(0,5):[])];
}
function curveChart(g){
  const sets=joined(g), current=P();
  const w=610,h=365,l=65,r=w-23,t=25,b=h-56;
  const vals=[0,100],xs=[];
  for(const item of sets){
    for(const p of item.points)if(p.a>0){
      xs.push(Math.log10(p.a));
      vals.push(p.avg+(p.sd||0),p.avg-(p.sd||0));
      for(const rr of p.records)vals.push(rr.inhibition)
    }
    for(const q of item.curve.path)vals.push(q[1])
  }
  if(!xs.length)return '<div class="empty">仅有零浓度对照，无法绘制对数坐标。读数见下方明细。</div>';
  let [lo,hi]=limits(xs),[low,high]=limits(vals);
  if(hi===lo){lo-=.5;hi+=.5}
  const rawStep=(high-low)/5, base=10**Math.floor(Math.log10(rawStep));
  const step=[1,2,2.5,5,10].find(v=>v*base>=rawStep)*base;
  low=Math.floor(low/step)*step;high=Math.ceil(high/step)*step;
  const xx=x=>l+(Math.log10(x)-lo)/(hi-lo)*(r-l), yy=y=>b-(y-low)/(high-low)*(b-t);
  let out=svgStart(w,h,groupLabel(g)+' · 对数浓度反应曲线');
  for(let n=0;n<=12;n++){
    let y=low+n*step;if(y>high+.001)break;
    out+=`<path d="M${l},${yy(y)}H${r}" stroke="#dfe9e7"/>`+textAt(l-9,yy(y)+4,dose(y,4),12,'text-anchor="end"');
  }
  out+=textAt(0,0,'抑制率 (%)',13,`font-weight="600" transform="translate(13,${(t+b)/2}) rotate(-90)"`);
  const unique=Array.from(new Set(sets.flatMap(s=>s.xs).filter(x=>x>0))).sort((a,b)=>a-b);
  let tick=unique;
  if(unique.length>9||unique.some((a,k)=>k&&xx(a)-xx(unique[k-1])<53)){
    tick=Array.from({length:6},(_,i)=>10**(lo+(hi-lo)*i/5));
  }
  for(let x of tick)out+=textAt(xx(x),b+20,dose(x,3),12);
  out+=textAt((l+r)/2,h-6,'浓度 (µM)  ·  对数坐标',13,'font-weight="600"');
  out+=`<path d="M${l},${t}V${b}H${r}" stroke="#91aaa9" fill="none"/>`;
  const ab=g.curve.fit?.absolute50;
  out+=`<path d="M${l},${yy(50)}H${r}${ab?` M${xx(ab)},${yy(50)}V${b}`:''}" stroke="#779295" fill="none" stroke-dasharray="5,4" stroke-width="1.25"/>`;
  if(ab)out+=textAt(Math.min(r-44,Math.max(l+44,xx(ab))),b-10,'IC₅₀ '+dose(ab,3),12,'fill="#36585a"');
  for(let idx=sets.length-1;idx>=0;idx--){
    let s=sets[idx],color=palette[idx],pts=s.points.filter(p=>p.a>0);
    let path=s.curve.path.length?s.curve.path:pts.map(p=>[p.a,p.avg]);
    if(path.length>1)out+=`<path d="${path.map(([x,y],k)=>(k?'L':'M')+xx(x).toFixed(2)+','+yy(y).toFixed(2)).join(' ')}" stroke="${color}" fill="none" stroke-width="${idx?2:3}" ${s.curve.path.length?'':'stroke-dasharray="4 5"'} opacity="${idx?.8:1}"/>`;
    for(const p of pts){
      const x=xx(p.a), y=yy(p.avg),sel=p===current;
      const title=`${groupLabel(s)} · ${dose(p.a)} µM · ${pct(p.avg)}`;
      out+=`<g ${idx?'':clickAttrs(p.i,title)}><title>${esc(title)}</title>`;
      if(!idx&&p.records.length>1){
        const m=yy(p.avg+p.sd),n=yy(p.avg-p.sd);
        out+=`<path d="M${x-5},${m}h10 M${x},${m}V${n} M${x-5},${n}h10" fill="none" stroke="${color}" stroke-width="1.5"/>`;
        for(let j=0;j<Math.min(100,p.records.length);j++){
          out+=`<circle cx="${x+((j%3)-1)*4.8}" cy="${yy(p.records[j].inhibition)}" r="2.6" fill="${color}" opacity=".52"/>`;
        }
      }
      if(sel)out+=`<circle cx="${x}" cy="${y}" r="10.2" stroke="#123f41" fill="white" stroke-width="2"/>`;
      out+=`<circle cx="${x}" cy="${y}" r="${idx?3.7:6}" fill="${!idx&&featureMark(p)?'#e47a22':color}" stroke="white" stroke-width="1.3"/>`;
      if(!idx)out+=`<circle class="hit" cx="${x}" cy="${y}" r="12" fill="transparent"/>`;
      out+='</g>';
    }
  }
  const legend=sets.map((s,i)=>`<button class="curveKey" data-do="selectgroup" data-index="${ui.report.groups.indexOf(s)}" title="${esc(groupLabel(s))}"><i style="background:${palette[i]}"></i>${esc(short((s.id.cell&&sets.every(v=>v.id.drug1===s.id.drug1)?s.id.cell:groupLabel(s)),26))}</button>`).join('');
  return `<div class="plotbox" id="plotbox">${out}</svg></div>
    <div class="legend compact">${legend}</div>
    <p class="chartnote">${g.curve.fit?'实线为 4PL 拟合。':'虚线连接实测均值。'}圆点为均值，主曲线细点为原始读数，误差棒为 ±1 SD。零浓度单列。${ui.compare&&ui.report.groups.length>6?'最多叠加六组。':''}</p>`;
}
function chartCard(g){
  const buttons=Object.keys(metrics).map(m=>`<button data-do="metric" data-metric="${m}" aria-pressed="${m===ui.metric}" class="${classIf(ui.metric===m)}">${m==='observed'?'实测':metrics[m]}</button>`).join('');
  const multiple=ui.report.groups.some(s=>s!==g&&!combo(s));
  return `<section class="card graph"><div class="cardhead"><h2>${combo(g)?'剂量反应矩阵':'浓度反应曲线'}</h2>
    ${combo(g)?`<div class="seg" aria-label="矩阵指标">${buttons}</div>`:multiple?toggle('compare','叠加单药组',ui.compare):'<span class="tag">单药</span>'}</div>
    ${combo(g)?matrixChart(g):curveChart(g)}</section>`;
}
