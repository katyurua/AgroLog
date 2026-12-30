(() => {
  'use strict';

  const state = {
    tab: 'dashboard',
    inputSub: 'macro_fertilizers',
    analyticsMode: 'macro',
    analyticsYear: new Date().getFullYear(),
    analyticsPlant: '',
    plants: [],
    macro: [],
    micro: [],
    regulators: [],
    pesticides: [],
  };

  const $ = (sel) => document.querySelector(sel);
  const esc = (s) =>
    String(s ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');

  const fmtDate = (ms) => {
    if (!ms) return '-';
    const d = new Date(Number(ms));
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  };
  const fmtDateTime = (ms) => {
    if (!ms) return '-';
    const d = new Date(Number(ms));
    return `${fmtDate(ms)} ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  };
  const todayInput = () => new Date().toISOString().slice(0, 10);
  const parseDateMs = (str) => (str ? new Date(str + 'T00:00:00').getTime() : Date.now());

  let toastTimer = null;
  function toast(msg) {
    const el = $('#toast');
    el.textContent = msg;
    el.classList.remove('hidden');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.add('hidden'), 2400);
  }

  async function api(url, opts = {}) {
    const headers = opts.headers || {};
    if (opts.body && !(opts.body instanceof FormData) && !headers['Content-Type']) {
      headers['Content-Type'] = 'application/json';
    }
    const res = await fetch(url, { ...opts, headers });
    const text = await res.text();
    let data = null;
    try {
      data = text ? JSON.parse(text) : null;
    } catch {
      data = text;
    }
    if (!res.ok) {
      throw new Error((data && data.error) || `HTTP ${res.status}`);
    }
    return data;
  }

  function openModal(title, html, onMount) {
    $('#modalTitle').textContent = title;
    $('#modalBody').innerHTML = html;
    $('#modalBackdrop').classList.remove('hidden');
    if (onMount) onMount($('#modalBody'));
  }
  function closeModal() {
    $('#modalBackdrop').classList.add('hidden');
  }
  $('#modalClose').onclick = closeModal;
  $('#modalBackdrop').onclick = (e) => {
    if (e.target === $('#modalBackdrop')) closeModal();
  };

  async function loadCache() {
    const [plants, macro, micro, regulators, pesticides] = await Promise.all([
      api('/api/plants'),
      api('/api/macro_fertilizers'),
      api('/api/micro_fertilizers'),
      api('/api/growth_regulators'),
      api('/api/pesticides'),
    ]);
    state.plants = plants;
    state.macro = macro;
    state.micro = micro;
    state.regulators = regulators;
    state.pesticides = pesticides;
  }

  const plantName = (id) => (state.plants.find((p) => p.id === id) || {}).name || id || '-';

  function inputOptionsHtml(type) {
    const map = {
      macro_fertilizer: state.macro,
      micro_fertilizer: state.micro,
      growth_regulator: state.regulators,
      pesticide: state.pesticides,
    };
    return (map[type] || []).map((i) => `<option value="${esc(i.id)}">${esc(i.name)}</option>`).join('');
  }

  const typeLabels = {
    plant: '植物',
    macro_fertilizer: '大量元素肥',
    micro_fertilizer: '中微量元素肥',
    growth_regulator: '生长调节剂',
    pesticide: '农药',
    care_plan: '打卡方案',
    application_log: '施用记录',
    photo_log: '图像日志',
    harvest_log: '采收记录',
  };

  async function switchTab(tab) {
    state.tab = tab;
    document.querySelectorAll('#nav button').forEach((b) => {
      b.classList.toggle('active', b.dataset.tab === tab);
    });
    const titles = {
      dashboard: '总览',
      care_plans: '打卡方案',
      plants: '植物管理',
      inputs: '肥药库',
      logs: '施用 / 混配记录',
      photos: '图像日志',
      harvests: '采收记录',
      analytics: '统计分析',
      recycle: '回收站',
      settings: '同步 / 备份',
    };
    $('#pageTitle').textContent = titles[tab] || tab;
    $('#topbarActions').innerHTML = '';
    $('#content').innerHTML = '<div class="muted">加载中...</div>';
    try {
      await loadCache();
      await renderers[tab]();
    } catch (err) {
      $('#content').innerHTML = `<div class="card">加载失败：${esc(err.message)}</div>`;
    }
  }

  // ---------- Renderers ----------
  const renderers = {
    async dashboard() {
      const data = await api('/api/dashboard');
      $('#topbarActions').innerHTML = `
        <button class="btn-primary" id="btnManualLog">手动记录</button>
        <button class="btn" id="btnTankMix">混配批量记录</button>
      `;
      $('#btnManualLog').onclick = () => showApplicationModal();
      $('#btnTankMix').onclick = () => showTankMixModal();

      const c = data.counts;
      const phiHtml = data.phi_warnings.length
        ? `<div class="card" style="border-color:var(--danger)">
            <strong>安全采收期 (PHI) 提醒</strong>
            <div style="margin-top:6px" class="row">
              ${data.phi_warnings.map((w) => `<span class="badge badge-warn">${esc(w.plant_name)} · ${fmtDate(w.safe_harvest_date)} 后采收</span>`).join('')}
            </div>
          </div>`
        : '';

      const dueHtml = data.due_plans.length
        ? data.due_plans
            .map((p) => {
              let pids = [];
              try { pids = JSON.parse(p.plant_ids_json || '[]'); } catch {}
              const names = pids.map(plantName).join('、') || plantName(p.plant_id);
              return `<div class="card row" style="justify-content:space-between">
                <div>
                  <strong>${esc(p.title)}</strong> <span class="muted">(${esc(names)})</span>
                  <div class="muted">${esc(p.input_name_snapshot)} · ${esc(p.dosage_amount)} ${esc(p.dosage_unit)} · 已完成 ${p.completed_count || 0} 次</div>
                </div>
                <button class="btn-primary" data-checkin="${esc(p.id)}">一键打卡</button>
              </div>`;
            })
            .join('')
        : '<div class="card muted">暂无到期打卡任务。</div>';

      $('#content').innerHTML = `
        ${phiHtml}
        <div class="grid-cards">
          <div class="card"><div class="stat-label">植物/作物</div><div class="stat-value">${c.plants}</div></div>
          <div class="card"><div class="stat-label">打卡方案</div><div class="stat-value">${c.care_plans}</div></div>
          <div class="card"><div class="stat-label">施用记录</div><div class="stat-value">${c.application_logs}</div></div>
          <div class="card"><div class="stat-label">肥药投入品</div><div class="stat-value">${c.inputs}</div></div>
          <div class="card"><div class="stat-label">图像日志</div><div class="stat-value">${c.photo_logs}</div></div>
          <div class="card"><div class="stat-label">采收记录</div><div class="stat-value">${c.harvest_logs}</div></div>
        </div>
        <h3>待执行打卡 (${data.due_plans.length})</h3>
        ${dueHtml}
      `;
      document.querySelectorAll('[data-checkin]').forEach((btn) => {
        btn.onclick = async () => {
          await api('/api/care_plans/checkin', { method: 'POST', body: JSON.stringify({ plan_id: btn.dataset.checkin }) });
          toast('打卡成功');
          switchTab('dashboard');
        };
      });
    },

    async care_plans() {
      const plans = await api('/api/care_plans');
      $('#topbarActions').innerHTML = '<button class="btn-primary" id="btnAddPlan">新建打卡方案</button>';
      $('#btnAddPlan').onclick = () => showCarePlanModal();
      $('#content').innerHTML = plans.length
        ? `<div class="card table-wrap"><table><thead><tr><th>方案名称</th><th>关联植物</th><th>投入品</th><th>用量</th><th>模式</th><th>操作</th></tr></thead><tbody>
          ${plans
            .map((p) => {
              let pids = [];
              try { pids = JSON.parse(p.plant_ids_json || '[]'); } catch {}
              const names = pids.map(plantName).join('、') || plantName(p.plant_id);
              const modeTxt = p.plan_mode === 'target_amount'
                ? `总量 ${Number(p.completed_amount || 0).toFixed(1)}/${p.target_total_amount || '-'}`
                : p.plan_mode === 'target_count'
                ? `次数 ${p.completed_count || 0}/${p.target_count || '-'}`
                : `每 ${p.interval_days || 7} 天`;
              return `<tr>
                <td><strong>${esc(p.title)}</strong></td>
                <td>${esc(names)}</td>
                <td>${esc(p.input_name_snapshot)}</td>
                <td>${esc(p.dosage_amount)} ${esc(p.dosage_unit)}</td>
                <td>${esc(modeTxt)}</td>
                <td class="row">
                  <button class="btn-primary" data-ck="${esc(p.id)}">打卡</button>
                  <button class="btn-danger" data-del="${esc(p.id)}">删除</button>
                </td>
              </tr>`;
            })
            .join('')}
        </tbody></table></div>`
        : '<div class="card muted">暂无打卡方案，点击右上角新建。</div>';

      document.querySelectorAll('[data-ck]').forEach((b) => {
        b.onclick = async () => {
          await api('/api/care_plans/checkin', { method: 'POST', body: JSON.stringify({ plan_id: b.dataset.ck }) });
          toast('打卡完成');
          switchTab('care_plans');
        };
      });
      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该打卡方案？')) return;
          await api(`/api/care_plans/${b.dataset.del}`, { method: 'DELETE' });
          toast('已移入回收站');
          switchTab('care_plans');
        };
      });
    },

    async plants() {
      $('#topbarActions').innerHTML = '<button class="btn-primary" id="btnAddPlant">新增植物</button>';
      $('#btnAddPlant').onclick = () => showPlantModal();
      $('#content').innerHTML = state.plants.length
        ? `<div class="card table-wrap"><table><thead><tr><th>名称</th><th>品种</th><th>环境/位置</th><th>株数/面积</th><th>阶段</th><th>定植日期</th><th>操作</th></tr></thead><tbody>
          ${state.plants
            .map((p) => `<tr>
              <td><strong>${esc(p.name)}</strong></td>
              <td>${esc(p.variety)}</td>
              <td>${esc(p.environment)} ${esc(p.location)}</td>
              <td>${p.quantity || 1} 株${p.area_sqm ? ` / ${p.area_sqm}㎡` : ''}</td>
              <td><span class="badge">${esc(p.growth_stage)}</span></td>
              <td>${fmtDate(p.planted_date)}</td>
              <td class="row">
                <button class="btn" data-edit="${esc(p.id)}">编辑</button>
                <button class="btn-danger" data-del="${esc(p.id)}">删除</button>
              </td>
            </tr>`)
            .join('')}
        </tbody></table></div>`
        : '<div class="card muted">暂无植物记录。</div>';

      document.querySelectorAll('[data-edit]').forEach((b) => {
        b.onclick = () => showPlantModal(state.plants.find((x) => x.id === b.dataset.edit));
      });
      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该植物？')) return;
          await api(`/api/plants/${b.dataset.del}`, { method: 'DELETE' });
          toast('已移入回收站');
          switchTab('plants');
        };
      });
    },

    async inputs() {
      $('#topbarActions').innerHTML = `
        <button class="btn" id="btnCalc">稀释/PPM 计算器</button>
        <button class="btn-primary" id="btnAddInput">新增投入品</button>
      `;
      $('#btnCalc').onclick = showCalculatorModal;
      $('#btnAddInput').onclick = () => showInputModal(state.inputSub);

      const subHtml = `
        <div class="subtabs">
          <button data-sub="macro_fertilizers" class="${state.inputSub === 'macro_fertilizers' ? 'active' : ''}">大量元素 (${state.macro.length})</button>
          <button data-sub="micro_fertilizers" class="${state.inputSub === 'micro_fertilizers' ? 'active' : ''}">中微量元素 (${state.micro.length})</button>
          <button data-sub="growth_regulators" class="${state.inputSub === 'growth_regulators' ? 'active' : ''}">生长调节剂 (${state.regulators.length})</button>
          <button data-sub="pesticides" class="${state.inputSub === 'pesticides' ? 'active' : ''}">农药 (${state.pesticides.length})</button>
        </div>
      `;

      let tableHtml = '';
      if (state.inputSub === 'macro_fertilizers') {
        tableHtml = `<table><thead><tr><th>名称</th><th>品牌</th><th>N-P₂O₅-K₂O</th><th>比重</th><th>单价</th><th>操作</th></tr></thead><tbody>
          ${state.macro.map((m) => `<tr><td><strong>${esc(m.name)}</strong></td><td>${esc(m.brand)}</td><td>${m.n_percent}-${m.p2o5_percent}-${m.k2o_percent}</td><td>${m.density_g_per_ml || 1} g/ml</td><td>${m.price_per_kg ?? '-'}</td><td><button class="btn-danger" data-del="${esc(m.id)}">删除</button></td></tr>`).join('')}
        </tbody></table>`;
      } else if (state.inputSub === 'micro_fertilizers') {
        tableHtml = `<table><thead><tr><th>名称</th><th>品牌</th><th>元素含量</th><th>NPK</th><th>操作</th></tr></thead><tbody>
          ${state.micro.map((m) => `<tr><td><strong>${esc(m.name)}</strong></td><td>${esc(m.brand)}</td><td>${esc(m.elements_json)}</td><td>${m.n_percent || 0}-${m.p2o5_percent || 0}-${m.k2o_percent || 0}</td><td><button class="btn-danger" data-del="${esc(m.id)}">删除</button></td></tr>`).join('')}
        </tbody></table>`;
      } else if (state.inputSub === 'growth_regulators') {
        tableHtml = `<table><thead><tr><th>名称</th><th>有效成分</th><th>默认用量</th><th>安全间隔(天)</th><th>操作</th></tr></thead><tbody>
          ${state.regulators.map((g) => `<tr><td><strong>${esc(g.name)}</strong></td><td>${esc(g.active_ingredient)}</td><td>${g.default_dosage_value} ${esc(g.default_dosage_mode)}</td><td>${g.safety_interval_days}</td><td><button class="btn-danger" data-del="${esc(g.id)}">删除</button></td></tr>`).join('')}
        </tbody></table>`;
      } else {
        tableHtml = `<table><thead><tr><th>名称</th><th>类别</th><th>有效成分</th><th>抗性组</th><th>PHI(天)</th><th>操作</th></tr></thead><tbody>
          ${state.pesticides.map((p) => `<tr><td><strong>${esc(p.name)}</strong></td><td>${esc(p.category)}</td><td>${esc(p.active_ingredient)}</td><td>${esc(p.resistance_group)}</td><td>${p.safety_interval_days}</td><td><button class="btn-danger" data-del="${esc(p.id)}">删除</button></td></tr>`).join('')}
        </tbody></table>`;
      }

      $('#content').innerHTML = `${subHtml}<div class="card table-wrap">${tableHtml}</div>`;
      document.querySelectorAll('[data-sub]').forEach((b) => {
        b.onclick = () => {
          state.inputSub = b.dataset.sub;
          renderers.inputs();
        };
      });
      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该投入品？')) return;
          await api(`/api/${state.inputSub}/${b.dataset.del}`, { method: 'DELETE' });
          toast('已移入回收站');
          switchTab('inputs');
        };
      });
    },

    async logs() {
      const logs = await api('/api/application_logs');
      $('#topbarActions').innerHTML = `
        <button class="btn-primary" id="btnAddLog">手动记录</button>
        <button class="btn" id="btnMixLog">混配批量记录</button>
      `;
      $('#btnAddLog').onclick = () => showApplicationModal();
      $('#btnMixLog').onclick = () => showTankMixModal();

      $('#content').innerHTML = logs.length
        ? `<div class="card table-wrap"><table><thead><tr><th>时间</th><th>植物</th><th>投入品</th><th>用量</th><th>折算质量</th><th>来源</th><th>备注</th><th>操作</th></tr></thead><tbody>
          ${logs
            .map((l) => `<tr>
              <td>${fmtDate(l.applied_at)}</td>
              <td>${esc(plantName(l.plant_id))}</td>
              <td>${esc(l.input_name_snapshot)}</td>
              <td>${l.amount} ${esc(l.unit)}${l.water_volume_liters ? ` (${l.water_volume_liters}L)` : ''}</td>
              <td>${Number(l.resolved_mass_grams || 0).toFixed(2)} g</td>
              <td><span class="badge">${esc(l.source)}</span></td>
              <td class="muted">${esc(l.notes)}</td>
              <td><button class="btn-danger" data-del="${esc(l.id)}">删除</button></td>
            </tr>`)
            .join('')}
        </tbody></table></div>`
        : '<div class="card muted">暂无施肥/施药记录。</div>';

      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该条记录？（如为打卡生成将同步回滚方案进度）')) return;
          await api(`/api/application_logs/${b.dataset.del}`, { method: 'DELETE' });
          toast('已删除');
          switchTab('logs');
        };
      });
    },

    async photos() {
      const photos = await api('/api/photo_logs');
      $('#topbarActions').innerHTML = '<button class="btn-primary" id="btnUploadPhoto">上传图志</button>';
      $('#btnUploadPhoto').onclick = showPhotoUploadModal;

      $('#content').innerHTML = photos.length
        ? `<div class="photo-grid">${photos
            .map((p) => {
              let tags = [];
              try { tags = JSON.parse(p.tags_json || '[]'); } catch {}
              return `<div class="card photo-card">
                <img src="/api/resources/${encodeURIComponent(p.image_filename)}" alt="${esc(p.caption)}" onclick="window.open(this.src,'_blank')" />
                <div style="margin-top:8px"><strong>${esc(p.caption || '无说明')}</strong></div>
                <div class="muted">${fmtDate(p.logged_at)} · ${esc(plantName(p.plant_id))}</div>
                <div class="row" style="margin-top:6px;justify-content:space-between">
                  <div>${tags.map((t) => `<span class="badge">${esc(t)}</span>`).join(' ')}</div>
                  <button class="btn-danger" data-del="${esc(p.id)}">删除</button>
                </div>
              </div>`;
            })
            .join('')}</div>`
        : '<div class="card muted">暂无图像日志，点击右上角上传。</div>';

      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该图像日志？')) return;
          await api(`/api/photo_logs/${b.dataset.del}`, { method: 'DELETE' });
          toast('已移入回收站');
          switchTab('photos');
        };
      });
    },

    async harvests() {
      const items = await api('/api/harvest_logs');
      $('#topbarActions').innerHTML = '<button class="btn-primary" id="btnAddHarvest">新增采收</button>';
      $('#btnAddHarvest').onclick = showHarvestModal;

      $('#content').innerHTML = items.length
        ? `<div class="card table-wrap"><table><thead><tr><th>日期</th><th>植物</th><th>产量</th><th>等级</th><th>备注</th><th>操作</th></tr></thead><tbody>
          ${items
            .map((h) => `<tr>
              <td>${fmtDate(h.harvested_at)}</td>
              <td>${esc(plantName(h.plant_id))}</td>
              <td><strong>${h.quantity} ${esc(h.unit)}</strong></td>
              <td><span class="badge badge-ok">${esc(h.quality_grade)}</span></td>
              <td class="muted">${esc(h.notes)}</td>
              <td><button class="btn-danger" data-del="${esc(h.id)}">删除</button></td>
            </tr>`)
            .join('')}
        </tbody></table></div>`
        : '<div class="card muted">暂无采收记录。</div>';

      document.querySelectorAll('[data-del]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('确认删除该采收记录？')) return;
          await api(`/api/harvest_logs/${b.dataset.del}`, { method: 'DELETE' });
          toast('已移入回收站');
          switchTab('harvests');
        };
      });
    },

    async analytics() {
      const qs = new URLSearchParams({
        year: String(state.analyticsYear),
        ...(state.analyticsPlant ? { plant_id: state.analyticsPlant } : {}),
      });
      const data = await api(`/api/analytics?${qs.toString()}`);
      const s = data.summary;
      const isMicro = state.analyticsMode === 'micro';

      const maxMonthly = Math.max(
        1,
        ...data.monthly_trend.map((m) => (isMicro ? m.summary.micro_fertilizer_g : m.summary.macro_fertilizer_g))
      );
      const maxAnnual = Math.max(
        1,
        ...data.annual_plant_totals.map((r) => (isMicro ? r.summary.micro_fertilizer_g : r.summary.macro_fertilizer_g))
      );

      const microEntries = Object.entries(s.micro_elements_g || {}).sort((a, b) => b[1] - a[1]);

      $('#content').innerHTML = `
        <div class="card row" style="justify-content:space-between">
          <div class="subtabs" style="margin:0">
            <button id="modeMacro" class="${!isMicro ? 'active' : ''}">大量元素 (NPK)</button>
            <button id="modeMicro" class="${isMicro ? 'active' : ''}">中微量元素</button>
          </div>
          <div class="row">
            <select id="selPlant">
              <option value="">全部植物</option>
              ${state.plants.map((p) => `<option value="${esc(p.id)}" ${state.analyticsPlant === p.id ? 'selected' : ''}>${esc(p.name)}</option>`).join('')}
            </select>
            <select id="selYear">
              ${[0, 1, 2, 3, 4].map((i) => {
                const y = new Date().getFullYear() - i;
                return `<option value="${y}" ${state.analyticsYear === y ? 'selected' : ''}>${y} 年</option>`;
              }).join('')}
            </select>
          </div>
        </div>

        <div class="grid-cards">
          ${isMicro
            ? `<div class="card"><div class="stat-label">中微量肥总量</div><div class="stat-value">${s.micro_fertilizer_g.toFixed(2)} g</div></div>
               <div class="card"><div class="stat-label">有效元素合计</div><div class="stat-value">${microEntries.reduce((a, b) => a + b[1], 0).toFixed(3)} g</div></div>`
            : `<div class="card"><div class="stat-label">大量元素肥总量</div><div class="stat-value">${s.macro_fertilizer_g.toFixed(1)} g</div></div>
               <div class="card"><div class="stat-label">纯氮 N</div><div class="stat-value">${s.n_g.toFixed(2)} g</div></div>
               <div class="card"><div class="stat-label">五氧化二磷 P₂O₅</div><div class="stat-value">${s.p2o5_g.toFixed(2)} g</div></div>
               <div class="card"><div class="stat-label">氧化钾 K₂O</div><div class="stat-value">${s.k2o_g.toFixed(2)} g</div></div>`
          }
        </div>

        <div class="grid-2">
          <div class="card">
            <h3>${isMicro ? '中微量元素明细' : '月度施肥趋势'}</h3>
            ${isMicro
              ? (microEntries.length
                  ? microEntries.map(([k, v]) => `<div class="bar-row"><div class="row" style="justify-content:space-between"><span>${esc(k)}</span><span>${v < 1 ? (v * 1000).toFixed(2) + ' mg' : v.toFixed(3) + ' g'}</span></div><div class="bar-track"><div class="bar-fill" style="width:${Math.min(100, (v / Math.max(0.001, microEntries[0][1])) * 100)}%"></div></div></div>`).join('')
                  : '<div class="muted">暂无数据</div>')
              : data.monthly_trend.map((m) => {
                  const val = m.summary.macro_fertilizer_g;
                  return `<div class="bar-row"><div class="row" style="justify-content:space-between"><span>${esc(m.month_key)}</span><span>${val.toFixed(1)} g</span></div><div class="bar-track"><div class="bar-fill" style="width:${(val / maxMonthly) * 100}%"></div></div></div>`;
                }).join('')}
          </div>

          <div class="card">
            <h3>${state.analyticsYear} 年度植物用量看板</h3>
            ${data.annual_plant_totals.length
              ? data.annual_plant_totals.map((r) => {
                  const val = isMicro ? r.summary.micro_fertilizer_g : r.summary.macro_fertilizer_g;
                  if (val <= 0) return '';
                  return `<div class="bar-row"><div class="row" style="justify-content:space-between"><strong>${esc(r.plant_name)}</strong><span>${val.toFixed(1)} g</span></div><div class="bar-track"><div class="bar-fill" style="width:${(val / maxAnnual) * 100}%"></div></div></div>`;
                }).join('')
              : '<div class="muted">该年度暂无施肥记录。</div>'}
          </div>
        </div>
      `;

      $('#modeMacro').onclick = () => { state.analyticsMode = 'macro'; renderers.analytics(); };
      $('#modeMicro').onclick = () => { state.analyticsMode = 'micro'; renderers.analytics(); };
      $('#selPlant').onchange = (e) => { state.analyticsPlant = e.target.value; renderers.analytics(); };
      $('#selYear').onchange = (e) => { state.analyticsYear = Number(e.target.value); renderers.analytics(); };
    },

    async recycle() {
      const items = await api('/api/recycle_bin');
      $('#content').innerHTML = items.length
        ? `<div class="card table-wrap"><table><thead><tr><th>类型</th><th>名称/内容</th><th>删除时间</th><th>操作</th></tr></thead><tbody>
          ${items
            .map((it) => `<tr>
              <td><span class="badge">${esc(typeLabels[it.type_] || it.type_)}</span></td>
              <td>${esc(it.name || it.title || it.input_name_snapshot || it.caption || it.id)}</td>
              <td>${fmtDateTime(it.deleted_at)}</td>
              <td class="row">
                <button class="btn-primary" data-restore="${esc(it.id)}">恢复</button>
                <button class="btn-danger" data-purge="${esc(it.id)}">永久删除</button>
              </td>
            </tr>`)
            .join('')}
        </tbody></table></div>`
        : '<div class="card muted">回收站为空。</div>';

      document.querySelectorAll('[data-restore]').forEach((b) => {
        b.onclick = async () => {
          await api('/api/recycle_bin/restore', { method: 'POST', body: JSON.stringify({ id: b.dataset.restore }) });
          toast('已恢复');
          renderers.recycle();
        };
      });
      document.querySelectorAll('[data-purge]').forEach((b) => {
        b.onclick = async () => {
          if (!confirm('永久删除后无法恢复，确定继续？')) return;
          await api('/api/recycle_bin/purge', { method: 'POST', body: JSON.stringify({ id: b.dataset.purge }) });
          toast('已永久删除');
          renderers.recycle();
        };
      });
    },

    async settings() {
      const origin = window.location.origin;
      $('#content').innerHTML = `
        <div class="card">
          <h3>WebDAV 双向同步配对</h3>
          <p class="muted">在 Android / Windows 端 AgroLog 的「设置 → WebDAV 同步」中填入以下地址即可直接双向同步（共用同一份 items/ 与 resources/ 目录）：</p>
          <p><code>${esc(origin)}/AgroLog</code> <span class="muted">（或 ${esc(origin)}/webdav）</span></p>
          <p class="muted">提示：若在公网部署，请置于 HTTPS 反向代理（如 Nginx / Caddy / Cloudflare Tunnel）之后，并配置 <code>-user</code> / <code>-pass</code>。</p>
        </div>
        <div class="card">
          <h3>数据导出与备份恢复</h3>
          <div class="row" style="margin-top:8px">
            <a class="btn-primary" href="/api/export/json" download="agro_log_backup.json" style="text-decoration:none">导出全量备份 (JSON)</a>
            <a class="btn" href="/api/export/csv" download="agro_log_applications.csv" style="text-decoration:none">导出施用台账 (CSV)</a>
            <label class="btn" style="cursor:pointer">
              导入 JSON 备份恢复
              <input id="importJsonFile" type="file" accept=".json" class="hidden" />
            </label>
          </div>
        </div>
      `;
      $('#importJsonFile').onchange = async (e) => {
        const f = e.target.files[0];
        if (!f) return;
        const text = await f.text();
        const res = await api('/api/import/json', { method: 'POST', body: text });
        toast(`导入完成：成功 ${res.imported} 条，跳过 ${res.skipped} 条`);
      };
    },
  };

  // ---------- Modals ----------
  function showPlantModal(existing = null) {
    openModal(existing ? '编辑植物' : '新增植物', `
      <form id="fPlant">
        <div class="form-grid">
          <div class="field"><label>名称*</label><input name="name" required value="${esc(existing?.name || '')}" /></div>
          <div class="field"><label>品种</label><input name="variety" value="${esc(existing?.variety || '')}" /></div>
          <div class="field"><label>环境</label><select name="environment">
            ${['pot', 'garden_bed', 'greenhouse', 'orchard', 'field'].map((v) => `<option value="${v}" ${(existing?.environment || 'garden_bed') === v ? 'selected' : ''}>${v}</option>`).join('')}
          </select></div>
          <div class="field"><label>位置</label><input name="location" value="${esc(existing?.location || '')}" /></div>
          <div class="field"><label>株数</label><input name="quantity" type="number" value="${existing?.quantity ?? 1}" /></div>
          <div class="field"><label>面积 (㎡)</label><input name="area_sqm" type="number" step="0.1" value="${existing?.area_sqm ?? ''}" /></div>
          <div class="field"><label>生长阶段</label><select name="growth_stage">
            ${['seedling', 'vegetative', 'flowering', 'fruiting', 'dormant', 'harvested'].map((v) => `<option value="${v}" ${(existing?.growth_stage || 'vegetative') === v ? 'selected' : ''}>${v}</option>`).join('')}
          </select></div>
          <div class="field"><label>定植日期</label><input name="planted_date" type="date" value="${existing?.planted_date ? fmtDate(existing.planted_date) : todayInput()}" /></div>
        </div>
        <div class="field"><label>备注</label><textarea name="notes">${esc(existing?.notes || '')}</textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存</button></div>
      </form>
    `, (body) => {
      body.querySelector('#fPlant').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const payload = {
          name: fd.get('name'),
          variety: fd.get('variety'),
          environment: fd.get('environment'),
          location: fd.get('location'),
          quantity: Number(fd.get('quantity') || 1),
          area_sqm: fd.get('area_sqm') ? Number(fd.get('area_sqm')) : null,
          growth_stage: fd.get('growth_stage'),
          planted_date: parseDateMs(fd.get('planted_date')),
          status: existing?.status || 'active',
          notes: fd.get('notes'),
        };
        if (existing) {
          await api(`/api/plants/${existing.id}`, { method: 'PUT', body: JSON.stringify(payload) });
        } else {
          await api('/api/plants', { method: 'POST', body: JSON.stringify(payload) });
        }
        closeModal();
        toast('已保存植物');
        switchTab('plants');
      };
    });
  }

  function showInputModal(sub) {
    let fields = '';
    if (sub === 'macro_fertilizers') {
      fields = `
        <div class="field"><label>N %</label><input name="n_percent" type="number" step="0.1" value="20" /></div>
        <div class="field"><label>P₂O₅ %</label><input name="p2o5_percent" type="number" step="0.1" value="20" /></div>
        <div class="field"><label>K₂O %</label><input name="k2o_percent" type="number" step="0.1" value="20" /></div>
        <div class="field"><label>比重 (g/ml)</label><input name="density_g_per_ml" type="number" step="0.01" value="1.0" /></div>
        <div class="field"><label>单价 (元/kg)</label><input name="price_per_kg" type="number" step="0.1" /></div>
      `;
    } else if (sub === 'micro_fertilizers') {
      fields = `
        <div class="field"><label>元素 JSON (如 {"Ca":15,"B":2})</label><input name="elements_json" value='{"Ca":15,"B":2}' /></div>
        <div class="field"><label>附带 N %</label><input name="n_percent" type="number" step="0.1" value="0" /></div>
      `;
    } else if (sub === 'growth_regulators') {
      fields = `
        <div class="field"><label>有效成分</label><input name="active_ingredient" /></div>
        <div class="field"><label>默认模式</label><select name="default_dosage_mode"><option value="ppm">ppm</option><option value="ratio">ratio</option></select></div>
        <div class="field"><label>默认用量</label><input name="default_dosage_value" type="number" step="0.1" value="50" /></div>
        <div class="field"><label>安全间隔 (天)</label><input name="safety_interval_days" type="number" value="7" /></div>
      `;
    } else {
      fields = `
        <div class="field"><label>类别</label><select name="category"><option value="insecticide">杀虫剂</option><option value="fungicide">杀菌剂</option><option value="acaricide">杀螨剂</option></select></div>
        <div class="field"><label>有效成分</label><input name="active_ingredient" /></div>
        <div class="field"><label>抗性作用机理组</label><input name="resistance_group" placeholder="如 IRAC 4A" /></div>
        <div class="field"><label>默认稀释倍率</label><input name="default_dosage_value" type="number" value="1000" /></div>
        <div class="field"><label>安全采收期 PHI (天)</label><input name="safety_interval_days" type="number" value="7" /></div>
      `;
    }
    openModal('新增投入品', `
      <form id="fInput">
        <div class="form-grid">
          <div class="field"><label>名称*</label><input name="name" required /></div>
          <div class="field"><label>品牌</label><input name="brand" /></div>
          ${fields}
        </div>
        <div class="field"><label>备注</label><textarea name="notes"></textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存</button></div>
      </form>
    `, (body) => {
      body.querySelector('#fInput').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const obj = {};
        for (const [k, v] of fd.entries()) {
          if (['n_percent', 'p2o5_percent', 'k2o_percent', 'density_g_per_ml', 'default_dosage_value', 'safety_interval_days', 'price_per_kg'].includes(k)) {
            if (v !== '') obj[k] = Number(v);
          } else {
            obj[k] = v;
          }
        }
        if (sub === 'pesticides') obj.default_dosage_mode = 'ratio';
        if (sub === 'macro_fertilizers') obj.extra_micro_json = '{}';
        await api(`/api/${sub}`, { method: 'POST', body: JSON.stringify(obj) });
        closeModal();
        toast('已保存投入品');
        switchTab('inputs');
      };
    });
  }

  function showCarePlanModal() {
    openModal('新建打卡方案', `
      <form id="fPlan">
        <div class="form-grid">
          <div class="field"><label>方案名称*</label><input name="title" required /></div>
          <div class="field"><label>关联植物*</label><select name="plant_id">${state.plants.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('')}</select></div>
          <div class="field"><label>投入品类型</label><select name="input_type" id="cpType">
            <option value="macro_fertilizer">大量元素肥</option>
            <option value="micro_fertilizer">中微量元素肥</option>
            <option value="growth_regulator">生长调节剂</option>
            <option value="pesticide">农药</option>
          </select></div>
          <div class="field"><label>选择产品</label><select name="input_id" id="cpInput">${inputOptionsHtml('macro_fertilizer')}</select></div>
          <div class="field"><label>单次用量</label><input name="dosage_amount" type="number" step="0.1" value="10" /></div>
          <div class="field"><label>单位</label><select name="dosage_unit"><option>g</option><option>kg</option><option>ml</option><option>L</option><option>ratio</option><option>ppm</option></select></div>
          <div class="field"><label>兑水量 (L，可选)</label><input name="water_volume_liters" type="number" step="0.1" /></div>
          <div class="field"><label>间隔天数</label><input name="interval_days" type="number" value="7" /></div>
        </div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存方案</button></div>
      </form>
    `, (body) => {
      body.querySelector('#cpType').onchange = (e) => {
        body.querySelector('#cpInput').innerHTML = inputOptionsHtml(e.target.value);
      };
      body.querySelector('#fPlan').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const sel = body.querySelector('#cpInput');
        const snap = sel.options[sel.selectedIndex]?.text || '';
        const pid = fd.get('plant_id');
        await api('/api/care_plans', {
          method: 'POST',
          body: JSON.stringify({
            title: fd.get('title'),
            plant_id: pid,
            plant_ids_json: JSON.stringify(pid ? [pid] : []),
            input_type: fd.get('input_type'),
            input_id: fd.get('input_id'),
            input_name_snapshot: snap,
            dosage_amount: Number(fd.get('dosage_amount') || 10),
            dosage_unit: fd.get('dosage_unit'),
            water_volume_liters: fd.get('water_volume_liters') ? Number(fd.get('water_volume_liters')) : null,
            plan_mode: 'interval',
            interval_days: Number(fd.get('interval_days') || 7),
            enabled: 1,
          }),
        });
        closeModal();
        toast('已创建打卡方案');
        switchTab('care_plans');
      };
    });
  }

  function showApplicationModal() {
    openModal('手动记录施肥 / 用药', `
      <form id="fLog">
        <div class="form-grid">
          <div class="field"><label>目标植物*</label><select name="plant_id">${state.plants.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('')}</select></div>
          <div class="field"><label>类型</label><select name="input_type" id="mlType">
            <option value="macro_fertilizer">大量元素肥</option>
            <option value="micro_fertilizer">中微量元素肥</option>
            <option value="growth_regulator">生长调节剂</option>
            <option value="pesticide">农药</option>
          </select></div>
          <div class="field"><label>产品</label><select name="input_id" id="mlInput">${inputOptionsHtml('macro_fertilizer')}</select></div>
          <div class="field"><label>用量*</label><input name="amount" type="number" step="0.01" value="10" required /></div>
          <div class="field"><label>单位</label><select name="unit"><option>g</option><option>kg</option><option>ml</option><option>L</option><option>ratio</option><option>ppm</option></select></div>
          <div class="field"><label>兑水量 (L，倍率/ppm必填)</label><input name="water_volume_liters" type="number" step="0.1" value="10" /></div>
          <div class="field"><label>施用日期</label><input name="applied_at" type="date" value="${todayInput()}" /></div>
        </div>
        <div class="field"><label>备注</label><textarea name="notes"></textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存记录</button></div>
      </form>
    `, (body) => {
      body.querySelector('#mlType').onchange = (e) => {
        body.querySelector('#mlInput').innerHTML = inputOptionsHtml(e.target.value);
      };
      body.querySelector('#fLog').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        await api('/api/application_logs', {
          method: 'POST',
          body: JSON.stringify({
            plant_id: fd.get('plant_id'),
            input_type: fd.get('input_type'),
            input_id: fd.get('input_id'),
            amount: Number(fd.get('amount')),
            unit: fd.get('unit'),
            water_volume_liters: fd.get('water_volume_liters') ? Number(fd.get('water_volume_liters')) : null,
            applied_at: parseDateMs(fd.get('applied_at')),
            notes: fd.get('notes'),
            source: 'manual',
          }),
        });
        closeModal();
        toast('已保存记录');
        switchTab(state.tab);
      };
    });
  }

  function showTankMixModal() {
    openModal('混配批量记录 (Tank Mix)', `
      <form id="fMix">
        <div class="field"><label>选择目标植物（可多选）</label>
          <div class="row">${state.plants.map((p) => `<label style="display:flex;gap:4px;align-items:center"><input type="checkbox" name="plant_ids" value="${esc(p.id)}" checked />${esc(p.name)}</label>`).join('')}</div>
        </div>
        <div class="form-grid">
          <div class="field"><label>共享兑水量 (L)*</label><input name="water" type="number" step="0.1" value="10" required /></div>
          <div class="field"><label>施用日期</label><input name="applied_at" type="date" value="${todayInput()}" /></div>
        </div>
        <div id="mixRows"></div>
        <button type="button" class="btn" id="addMixRow" style="margin-bottom:10px">+ 添加投入品</button>
        <div class="field"><label>备注</label><input name="notes" /></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存混配记录</button></div>
      </form>
    `, (body) => {
      const addRow = () => {
        const div = document.createElement('div');
        div.className = 'card form-grid';
        div.style.padding = '8px';
        div.innerHTML = `
          <select class="mx-type"><option value="macro_fertilizer">大量元素</option><option value="micro_fertilizer">中微量元素</option><option value="growth_regulator">调节剂</option><option value="pesticide">农药</option></select>
          <select class="mx-id">${inputOptionsHtml('macro_fertilizer')}</select>
          <input class="mx-amt" type="number" step="0.01" value="10" placeholder="用量" />
          <select class="mx-unit"><option>g</option><option>kg</option><option>ml</option><option>L</option><option>ratio</option><option>ppm</option></select>
        `;
        div.querySelector('.mx-type').onchange = (e) => {
          div.querySelector('.mx-id').innerHTML = inputOptionsHtml(e.target.value);
        };
        body.querySelector('#mixRows').appendChild(div);
      };
      addRow();
      body.querySelector('#addMixRow').onclick = addRow;
      body.querySelector('#fMix').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const plant_ids = fd.getAll('plant_ids');
        const items = [...body.querySelectorAll('#mixRows > div')].map((row) => ({
          input_type: row.querySelector('.mx-type').value,
          input_id: row.querySelector('.mx-id').value,
          amount: Number(row.querySelector('.mx-amt').value),
          unit: row.querySelector('.mx-unit').value,
        }));
        const res = await api('/api/tank_mix', {
          method: 'POST',
          body: JSON.stringify({
            plant_ids,
            items,
            water_volume_liters: Number(fd.get('water')),
            applied_at: parseDateMs(fd.get('applied_at')),
            notes: fd.get('notes'),
          }),
        });
        closeModal();
        toast(`已生成 ${res.created} 条混配记录`);
        switchTab('logs');
      };
    });
  }

  function showPhotoUploadModal() {
    openModal('上传图像日志', `
      <form id="fPhoto">
        <div class="field"><label>选择图片*</label><input name="file" type="file" accept="image/*" required /></div>
        <div class="form-grid">
          <div class="field"><label>关联植物</label><select name="plant_id"><option value="">不关联</option>${state.plants.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('')}</select></div>
          <div class="field"><label>记录日期</label><input name="logged_at" type="date" value="${todayInput()}" /></div>
        </div>
        <div class="field"><label>说明</label><input name="caption" /></div>
        <div class="field"><label>标签 (逗号分隔)</label><input name="tags" placeholder="如：开花,施肥后" /></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">上传</button></div>
      </form>
    `, (body) => {
      body.querySelector('#fPhoto').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        const dtStr = fd.get('logged_at');
        fd.set('logged_at', String(parseDateMs(dtStr)));
        await api('/api/photos/upload', { method: 'POST', body: fd });
        closeModal();
        toast('上传成功');
        switchTab('photos');
      };
    });
  }

  function showHarvestModal() {
    openModal('新增采收记录', `
      <form id="fHarvest">
        <div class="form-grid">
          <div class="field"><label>植物*</label><select name="plant_id">${state.plants.map((p) => `<option value="${esc(p.id)}">${esc(p.name)}</option>`).join('')}</select></div>
          <div class="field"><label>采收日期</label><input name="harvested_at" type="date" value="${todayInput()}" /></div>
          <div class="field"><label>产量*</label><input name="quantity" type="number" step="0.01" required value="1" /></div>
          <div class="field"><label>单位</label><select name="unit"><option>kg</option><option>g</option><option>个</option><option>串</option></select></div>
          <div class="field"><label>等级</label><select name="quality_grade"><option>A</option><option>B</option><option>C</option></select></div>
        </div>
        <div class="field"><label>备注</label><textarea name="notes"></textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="submit" class="btn-primary">保存</button></div>
      </form>
    `, (body) => {
      body.querySelector('#fHarvest').onsubmit = async (e) => {
        e.preventDefault();
        const fd = new FormData(e.target);
        await api('/api/harvest_logs', {
          method: 'POST',
          body: JSON.stringify({
            plant_id: fd.get('plant_id'),
            harvested_at: parseDateMs(fd.get('harvested_at')),
            quantity: Number(fd.get('quantity')),
            unit: fd.get('unit'),
            quality_grade: fd.get('quality_grade'),
            notes: fd.get('notes'),
          }),
        });
        closeModal();
        toast('已保存采收记录');
        switchTab('harvests');
      };
    });
  }

  function showCalculatorModal() {
    openModal('稀释倍率 / PPM 配比计算器', `
      <div class="form-grid">
        <div class="field"><label>模式</label><select id="cMode"><option value="ratio">按倍率</option><option value="ppm">按 PPM</option></select></div>
        <div class="field"><label>兑水量 (L)</label><input id="cWater" type="number" step="0.1" value="15" /></div>
        <div class="field"><label>倍率 / PPM</label><input id="cVal" type="number" step="0.1" value="1000" /></div>
      </div>
      <div class="card" id="cOut" style="background:var(--primary-soft)"></div>
    `, (body) => {
      const recalc = async () => {
        const mode = body.querySelector('#cMode').value;
        const water = body.querySelector('#cWater').value;
        const val = body.querySelector('#cVal').value;
        const r = await api(`/api/calculator?mode=${mode}&water=${water}&value=${val}`);
        body.querySelector('#cOut').innerHTML = mode === 'ratio'
          ? `需药/肥量：<strong>${r.amount.toFixed(2)} ml</strong>（或按比重折算 g） · 等效浓度：<strong>${r.equivalent.toFixed(1)} ppm</strong>`
          : `需药/肥量：<strong>${r.amount.toFixed(3)} g</strong>（或按比重折算 ml） · 等效倍率：<strong>1:${r.equivalent.toFixed(0)} 倍</strong>`;
      };
      body.querySelectorAll('input,select').forEach((el) => (el.oninput = recalc));
      recalc();
    });
  }

  // ---------- Init ----------
  const savedTheme = localStorage.getItem('agrolog_theme') || 'light';
  document.documentElement.dataset.theme = savedTheme;
  $('#themeToggle').onclick = () => {
    const next = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    localStorage.setItem('agrolog_theme', next);
  };

  document.querySelectorAll('#nav button').forEach((btn) => {
    btn.onclick = () => switchTab(btn.dataset.tab);
  });

  switchTab('dashboard');
})();
