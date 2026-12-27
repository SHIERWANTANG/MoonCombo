const candidateNames={
  log_linear:'对数线性插值',local_linear:'邻格插值',four_pl:'4PL',isotonic:'保序插值',
  gb3:'梯度提升树 · 深度 3',gb2:'梯度提升树 · 深度 2',
  ridge1:'岭回归 · α 1',ridge100:'岭回归 · α 100',bliss:'Bliss 参照',hsa:'HSA 参照',local_bliss:'局部 Bliss 校正',local_hsa:'局部 HSA 校正'
};
function benchPane(task='mono'){
  const s=pack.selection[task],t=pack.test[task],p=pack.prism, m=task==='mono';
  const base=m?'log_linear':'local_linear',chosen=s.selected;
  const nav=['mono','combo'].map(k=>`<button class="${classIf(task===k)}" data-do="benchTask" data-key="${k}" aria-pressed="${task===k}">${k==='mono'?'单药内点':'联用内格'}</button>`).join('');
  const names=Object.keys(s.validation).sort((a,b)=>s.validation[a].mae-s.validation[b].mae);
  const rows=names.map(k=>tr([candidateNames[k],fmt(s.validation[k].mae,3),fmt(t.test[k].mae,3),fmt(t.external[k].mae,3)],
    classIf(k===chosen))).join('');
  const lines=['test','external'].map(split=>Object.entries(t[split][chosen].studies).map(([st,item])=>{
    const delta=item.delta_vs_linear;
    return tr([esc(st),split==='test'?'内部':'外部',count(item.n),count(item.groups),fmt(t[split][base].studies[st].mae),fmt(item.mae),
      `<span class="${delta>0?'warn':'good'}">${signed(delta)}</span>`,item.cluster_ci95.map(v=>fmt(v)).join(' 至 ')],delta>0?'watch':'');
  }).join('')).join('');
  let extra=m?`<h3>模型冻结后追加检验 · PRISM 20Q2</h3><p>复用原模型，另取 ${count(p.counts.n)} 条曲线，按 ${count(p.results.gb3.groups)} 种化合物等权。未用于选模，不计入上表。</p>
    ${markupTable(['对数线性','保序','4PL','提升树','提升树误差 P90'],tr(['log_linear','isotonic','four_pl','gb3'].map(k=>fmt(p.results[k].mae)).concat(fmt(p.results.gb3.p90))))}
    <div class="caution"><b>旧阈值不能直接迁移。</b>在这个来源，${pct(p.exceedance*100,1)} 的误差超过原验证集 P90（${fmt(p.validation_p90)} pp）。即使误差相对更小，绝对偏差仍然很大。</div>`:
    `<div class="caution"><b>FLOBAK 是例外。</b>模型平均绝对误差比插值高 ${fmt(t.external.gb3.studies.FLOBAK.delta_vs_linear)} pp，配对差区间跨零。HSA 和 Bliss 只读单药轴，邻格法额外使用双药观测。该比较不能给出哪种协同定义更正确。</div>`;
  openPane('模型与验证',`<article class="article">
    <div class="benchNav"><div class="seg">${nav}</div>${chip('模型已冻结 · GB3')}</div>
    <h3>能否还原被遮住的实测值？</h3>
    <p>每${m?'条曲线遮住一个正浓度内点':'张矩阵遮住一个非边界双药格'}及其全部重复。先在训练集学习相对插值的修正量，按验证集平均绝对误差（MAE）选模，再看测试分数。所有数值单位为百分点，越低越好。</p>
    <div class="benchNums">${[['训练',s.train_points],['验证',s.validation[chosen].n],['内部测试',t.test[chosen].n],['外部研究',t.external[chosen].n]].map(([k,n])=>`<div><small>${k}</small><b>${count(n)}</b></div>`).join('')}</div>
    ${markupTable(['候选方法','验证 MAE','内部 MAE','外部 MAE'],rows)}
    <p class="subtle">先在每个${m?'药物':'无序药对'}内平均，再按研究等权汇总。开发集按${m?'药物':'无序药对'}分组隔离。验证选中的 GB3 含 60 棵树，深度上限为 3。输入为邻近测量与曲线特征，不含药名或细胞名。</p>
    <h3>不同研究的表现</h3><p>差值为模型 MAE 减去插值 MAE。区间按药物或药对成组重抽样 2,000 次估算。</p>
    ${markupTable(['研究','划分','曲线 / 矩阵','组数','插值','模型','差值','95% 区间'],lines)}
    ${extra}
    ${m?curveBench():''}
    <h3>使用范围</h3>
    <p>原研究取样自 DrugComb 1.5 的 50 个文件区段和 HMS LINCS 20268。CCLE 通过筛选的记录均与开发集药物重合，未计分。HMS 和 PRISM 的标识体系不同，可能包含开发集同种药物。跨来源不代表完全未见药物。</p>
    <p>主研究共 ${count(pack.runtime.mono.n+pack.runtime.combo.n)} 次遮挡复核。MoonBit 与 Python 逐点核对的最大模型预测差为 ${Math.max(pack.runtime.mono.runtime_max_abs,pack.runtime.combo.runtime_max_abs)}。这些结果只检验内点复原，不能用来判断临床疗效、IC₅₀ 准确性或协同作用的显著性。</p>
    <button class="light" data-do="help">方法与来源 ${icon('arrow')}</button>
  </article>`,'wide');
}
function curveBench(){
  const f=pack.ic50.families;
  const names={exact:'无噪声 4PL',noisy:'普通噪声',mixture:'双组分',one_offset:'单点偏移'};
  const result=Object.entries(names).map(([key,label])=>{
    const s=f[key];
    return tr([label,s.common_n,...['moonbit_4pl','first_linear','isotonic_linear'].map(k=>fmt(s.estimates[k].common.median_abs_log10,4))]);
  }).join('');
  const p=f.partial.estimates;
  return `<h3>单独检验绝对 IC₅₀ · 数学模拟</h3>
    <p>每类生成 1,000 条已知真值的曲线。表中比较三法都能报告的共同子集，数值为 log₁₀ 浓度绝对误差的中位数。越低越好。该模拟与上面的真实内点复核分开计算。</p>
    ${markupTable(['模拟条件','共同条数','4PL','首个上穿插值','保序后插值'],result)}
    <p>出现单点偏移时，插值的中位误差更小。另有 1,000 条真实上平台低于 50% 的模拟曲线，4PL、直接插值和保序后插值各误报 ${p.moonbit_4pl.false_crossing}、${p.first_linear.false_crossing}、${p.isotonic_linear.false_crossing} 次。插值值只作交叉核对。模拟不能替代真实药效标定。</p>`;
}
function methods(g){
  return `<article class="article method">
    <h3>${combo(g)?'同一剂量下的两种参照':'两种中点和实测面积'}</h3>
    ${combo(g)?`<p>用同组同剂量的单药抑制率 A、B（%）计算参照。HSA = max(A, B)，Bliss = A + B − A × B / 100。差值为双药实测均值减去参照，单位为百分点。零浓度行列始终显示原始均值，不参与排名。负值和超过 100 的值会使概率解释受限。</p>
    <p>各指标在具备相应读数的双正浓度格内分别降序排列，相等值并列。逐条移除时仅重算当前格的均值和排名，不改变单药轴、其他格或原文件。差值正负本身不构成显著性检验。</p>`:
    `<p>正浓度均值等权拟合递增 4PL。相对 IC₅₀ 是拟合上下平台的中点，绝对 IC₅₀ 对应实测范围内的 50% 抑制交点。未充分覆盖平台时不报告相对值。两端均值不跨越 50% 时不报告绝对值。横线也可能表示点数不足或拟合受限。</p>
    <p>按 log₁₀ 浓度对实测抑制率均值做梯形积分得到 AUC（${fmt(g.curve.log_auc)} %·log₁₀ µM），再除以横轴跨度得到归一化 AUC。仅在浓度域、时间、读出等一致时做组间比较。实测峰值与拟合上平台分开显示。</p>`}
    <h3>原始数据和复核</h3>
    <p>抑制率为 100 − 存活率，或 100 × [1 − (信号 − 同板空白均值) / (同板溶剂对照均值 − 同板空白均值)]。SD 为样本标准差。重复标签只作记录，统计按同一坐标的每条读数等权。记录号从 1 开始，不含表头和空行。</p>
    <p>模型仅使用其他实测点预测被遮住的点。橙色标记表示绝对偏差较大，参照值来自原验证集第 90 百分位（P90），不代表错误概率或统计显著性。换平台时请先查看独立测试结果。</p>
    <button class="light" data-do="benchmark">查看验证结果 ${icon('arrow')}</button>
    <p class="subtle">${esc(samples[ui.key]?.origin||'本地导入数据，解释需结合数据来源和实验设计。')}</p>
  </article>`;
}
function helpPane(){
  openPane('使用说明与数据来源',`<article class="article">
    <h3>先试一个公开案例</h3>
    <p>选择 O’Neil 联用筛选，点 ΔBliss 第 1 名的格子，再点记录 #7。四条记录相差很大，仅移除这一条，排名就从第 1 变到第 6。点「还原」即可恢复预览，原始数据始终不变。</p>
    <h3>整理自己的表格</h3>
    <p>拖入 UTF-8 CSV / TSV，或从表格软件复制带表头的区域。每行一条记录。支持逗号、制表符、引号和科学计数。每次最多 20,000 条、256 组。单药每组最多 64 个正浓度，联用每轴最多 24 个正浓度。</p>
    <pre>drug,cell,dose,unit,inhibition
A,Demo,0.1,uM,23.4
A,Demo,1,uM,65.8</pre>
    <pre>drug1,drug2,conc1,conc2,unit,inhibition
A,B,1,0,uM,20
A,B,0,2,uM,30
A,B,1,2,uM,60</pre>
    <p>单位可选 pM、nM、uM / µM、mM、M。联合实验也可分别写 unit_a 和 unit_b。浓度统一为 µM，按 12 位有效数字归组。inhibition 与 viability 均采用百分数，如 85 表示 85%。若列名为 response，请手动指定读数含义。</p>
    <p>保留 block、cell、time、plate 和药物名区分实验组。原始信号用 signal 列，并为每条记录填 role（blank / vehicle / sample）。同板样本共享对照。可选 well、plate_size（96 或 384）、rep，孔位不要跨组复用。模板可在导入页下载。</p>
    <h3>本机文件与隐私</h3><p>应用不上传数据，不自动写入浏览器存储。刷新后未保存的导入内容会丢失。导出的交互报告含本次原始表格，请在分享前核对是否有敏感信息。使用符合所在机构要求的去标识数据。</p>
    <h3>数据与方法</h3>
    <p>${esc(samples.oneil.origin)} 由 Shuyu Zheng、Jing Tang 的 synergyfinder 数据文件重排为 CSV，保留第 1 块，示例文件按 MPL 2.0 提供，导入页可下载。<a href="https://github.com/shuyuzheng/synergyfinder/blob/master/data/ONEIL_screening_data.rda" target="_blank" rel="noopener noreferrer">原始示例</a> · <a href="https://mozilla.org/MPL/2.0/" target="_blank" rel="noopener noreferrer">许可</a></p>
    <p>GDSC1 和其他研究来自 Jing Tang 的 <a href="https://zenodo.org/records/24780030" target="_blank" rel="noopener noreferrer">DrugComb Raw Data and Identifiers</a>（无 AstraZeneca 文件，<a href="https://creativecommons.org/licenses/by/4.0/" target="_blank" rel="noopener noreferrer">CC BY 4.0</a>）。示例取三个区块，选择字段、调整顺序与列名。验证还包括 <a href="https://lincs.hms.harvard.edu/hafner-natmethods-2016/" target="_blank" rel="noopener noreferrer">HMS LINCS 20268</a> 的相对细胞数及 <a href="https://doi.org/10.6084/m9.figshare.20564034.v1" target="_blank" rel="noopener noreferrer">PRISM 20Q2</a> 的相对信号。</p>
    <p>本地软件和模型仅供体外研究与教学。计算细节见当前组的「计算说明」，研究结果见「模型与验证」。外部链接仅在点击后打开。</p>
    <details><summary>软件许可和第三方声明</summary><pre>${esc(pack.licenses)}</pre></details>
  </article>`,'wide');
}
