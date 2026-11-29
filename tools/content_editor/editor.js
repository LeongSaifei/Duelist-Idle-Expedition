import { element as el } from "./dom.js";
import { downloadHandoff } from "./handoff.js";
import { editPerson } from "./people.js";
import { editStage } from "./stages.js";
const $ = (id) => document.getElementById(id);
const modules = {
  items: "物品",
  stages: "远征关卡",
  humans: "人物",
  monsters: "魔物",
  neighbors: "邻里",
  copy: "文案",
  terms: "物品术语",
  achievements: "功绩阁",
  codex: "图鉴",
  glossary: "术语",
  shared_npc: "共用对白",
  occasions: "节庆",
};
const editorial = ["achievements", "codex", "glossary", "shared_npc", "occasions"];
const aiDraftModules = ["items", "achievements", "neighbors", "occasions", "humans", "monsters", "stages"];
const categories = { supplies: "补给", curios: "珍玩", gifts: "礼物" };
const PAGE_SIZE = 60;
const indexes = new Map();
const workspace = document.querySelector(".workspace");
let catalog, tab = "items", active, draft, dirty = false, creating = false;
let page = 0, loadSequence = 0, searchFrame;
const aiQueue = new Map();
let pendingAI = new Map();
const taskKey = (module, key) => JSON.stringify([module, key]);

function status(text) {
  $("status").textContent = text;
  $("draft-state").textContent = dirty ? "未写入" : "已保存";
  $("draft-state").classList.toggle("text-bg-warning", dirty);
  $("draft-state").classList.toggle("text-bg-light", !dirty);
}

function indexFor(module) {
  if (!indexes.has(module)) {
    const path = "catalog?" + new URLSearchParams({ module });
    const fetching = api(path).then((data) => {
      data.byKey = new Map(data.records.map((record) => [record.key, record]));
      data.searchText = new Map(data.records.map((record) => [
        record.key, [record.title, record.key, JSON.stringify(record.value)].join(" ").toLowerCase(),
      ]));
      return data;
    }).catch((error) => {
      if (indexes.get(module) === fetching) indexes.delete(module);
      throw error;
    });
    indexes.set(module, fetching);
  }
  return indexes.get(module);
}

async function api(path, payload, keepalive = false) {
  const options = payload
    ? {
        method: "POST",
        keepalive,
        headers: {
          "Content-Type": "application/json",
          "X-Content-Editor": "1",
        },
        body: JSON.stringify(payload),
      }
    : {};
  const r = await fetch("/api/" + path, options),
    data = await r.json();
  if (!r.ok) throw Error(data.error || "请求失败");
  return data;
}
function icon(key) {
  const tile = el("span");
  tile.className = "tile";
  if (key === "__ai_icon__") {
    tile.textContent = "AI";
    return tile;
  }
  const cell = el("span");
  const id = key?.includes("/") ? key : "items/" + key;
  const entry = catalog.icons[id];
  cell.className = "icon";
  if (entry) {
    cell.style.backgroundImage = `url("/icon-image/${encodeURIComponent(id)}")`;
    if (entry.region) {
      const [x, y, w, h] = entry.region;
      cell.style.backgroundSize = `${entry.sheet[0] * 32 / w}px ${entry.sheet[1] * 32 / h}px`;
      cell.style.backgroundPosition = `${-x * 32 / w}px ${-y * 32 / h}px`;
    }
  }
  tile.append(cell);
  return tile;
}
function okLeave() {
  if ($("handoff-open").disabled) return false;
  if (dirty && active && !active.target) queueCurrent();
  return true;
}
function label(group) {
  return categories[group] || group;
}
function selectRow() {
  for (const button of $("records").children) {
    const selected = active?.key === button.dataset.key && !creating;
    button.classList.toggle("active", selected);
    if (selected) button.setAttribute("aria-current", "true");
    else button.removeAttribute("aria-current");
  }
}

function showList() {
  const q = $("search").value.trim().toLowerCase();
  const group = $("filter").value;
  const rows = catalog.records.filter((row) =>
    (!group || row.group === group) && (!q || catalog.searchText.get(row.key).includes(q)),
  );
  const pages = Math.max(1, Math.ceil(rows.length / PAGE_SIZE));
  page = Math.min(page, pages - 1);
  const start = page * PAGE_SIZE;
  $("count").textContent = rows.length + " 条";
  const fragment = document.createDocumentFragment();
  for (const row of rows.slice(start, start + PAGE_SIZE)) {
    const button = el("button");
    const caption = el("span");
    button.type = "button";
    button.className = "record list-group-item list-group-item-action";
    button.dataset.key = row.key;
    if (tab === "items") button.append(icon(row.value.icon_id));
    caption.append(el("strong", row.title), el("small", tab === "copy" ? row.group : row.key));
    button.append(caption);
    fragment.append(button);
  }
  $("records").replaceChildren(fragment);
  $("records").scrollTop = 0;
  selectRow();
  $("list-message").hidden = rows.length > 0;
  $("list-message").textContent = "没有匹配的条目";
  $("pager").hidden = pages === 1;
  $("prev").disabled = page === 0;
  $("more").disabled = page + 1 === pages;
  $("range").textContent = (start + 1) + "–" + Math.min(start + PAGE_SIZE, rows.length) + " / " + rows.length;
}

function groupOptions(preferred = "") {
  const filter = $("filter");
  const groups = [...new Set(catalog.records.map((row) => row.group))];
  filter.replaceChildren(new Option(tab === "stages" ? "全部地域" : "全部分组", ""));
  for (const group of groups) filter.add(new Option(label(group), group));
  filter.value = groups.includes(preferred) ? preferred : "";
  filter.hidden = groups.length < 2;
}

function openRecord(record, isNew = false, fromList = false) {
  active = record;
  const address = new URL(location.href);
  address.searchParams.delete("stage");
  address.searchParams.delete("person");
  address.searchParams.set("module", tab);
  if (record && !isNew) address.searchParams.set("entry", record.key);
  else address.searchParams.delete("entry");
  history.replaceState(null, "", address);
  creating = isNew || Boolean(record?.localDraft);
  dirty = isNew;
  $("empty").hidden = !!record;
  $("detail").hidden = !record;
  if (record) {
    const local = aiQueue.get(taskKey(tab, record.key));
    const saved = pendingAI.get(taskKey(tab, record.key));
    const canRestore = saved?.pending_validation && (record.localDraft ||
      saved.source_revision === record.revision ||
      JSON.stringify(saved.baseline) === JSON.stringify(record.value));
    draft = structuredClone(local?.request.value ?? (canRestore ? saved.values : record.value));
    dirty = isNew || Boolean(local);
    if (canRestore && !record.localDraft) dirty = true;
    renderForm();
    $("editor-body").scrollTop = 0;
    $("refs").parentElement.open = false;
    status(record.localDraft ? "草稿已保存，待完善" : isNew ? "新物品尚未写入" : "");
  }
  if (fromList) {
    workspace.dataset.pane = "detail";
    if (matchMedia("(max-width: 720px)").matches) {
      $("title").tabIndex = -1;
      $("title").focus();
    }
  }
  selectRow();
}

async function switchTab(target, key, reload = false) {
  if (catalog && tab === target && key === undefined && !reload) {
    workspace.dataset.pane = "list";
    return true;
  }
  if (!okLeave()) return false;
  const sequence = ++loadSequence;
  cancelAnimationFrame(searchFrame);
  const group = reload ? $("filter").value : "";
  if (reload) {
    indexes.clear();
    $("copy-term-options").replaceChildren();
  } else {
    $("search").value = "";
    page = 0;
  }
  tab = target;
  dirty = false;
  active = null;
  catalog = null;
  workspace.dataset.pane = "list";
  $("listtitle").textContent = modules[tab];
  $("count").textContent = "";
  $("detail").hidden = true;
  $("empty").hidden = false;
  $("empty").textContent = "正在载入条目…";
  $("create").hidden = true;
  $("pager").hidden = true;
  $("records").replaceChildren();
  $("records").setAttribute("aria-busy", "true");
  $("list-message").hidden = false;
  $("list-message").textContent = "正在载入条目…";
  $("search").disabled = $("filter").disabled = true;
  $("filter").hidden = true;
  for (const button of document.querySelectorAll("[data-tab]")) {
    const selected = button.dataset.tab === target;
    button.classList.toggle("active", selected);
    if (selected) button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  }
  try {
    const [source] = await Promise.all([indexFor(target), refreshAITasks()]);
    const data = { ...source, records: [...source.records], byKey: new Map(source.byKey), searchText: new Map(source.searchText) };
    const base = source.byKey.get("timber_bundle") ?? source.records[0];
    for (const entry of pendingAI.values()) {
      if (entry.module !== target || !entry.pending_validation || data.byKey.has(entry.id) || !base) continue;
      const record = { ...base, title: entry.name, key: entry.id, files: entry.source_files, value: entry.values,
        localDraft: true, draftOnly: !["items", "achievements"].includes(target) };
      data.records.unshift(record);
      data.byKey.set(record.key, record);
      data.searchText.set(record.key, (record.key + " " + record.title).toLowerCase());
    }
    if (sequence !== loadSequence) return false;
    catalog = data;
    $("worktree").textContent = data.workspace;
    $("worktree").title = data.workspace;
    groupOptions(group);
    $("search").disabled = $("filter").disabled = false;
    $("create").hidden = !aiDraftModules.includes(tab);
    $("create").textContent = tab === "items" ? "新建物品" : "新建草稿";
    const record = catalog.byKey.get(key) ?? catalog.records[0];
    if (key && record) page = Math.floor(catalog.records.indexOf(record) / PAGE_SIZE);
    showList();
    $("empty").textContent = "没有可编辑的条目";
    openRecord(record, false, Boolean(key));
    return true;
  } catch (error) {
    if (sequence !== loadSequence) return false;
    $("empty").textContent = "请重新载入后再试";
    $("list-message").textContent = error.message;
    return false;
  } finally {
    if (sequence === loadSequence) $("records").setAttribute("aria-busy", "false");
  }
}

function field(
  parent,
  key,
  title,
  {
    options,
    number = false,
    wide = false,
    multi = false,
    disabled = false,
  } = {},
) {
  const lab = el("label");
  lab.className = "field" + (wide ? " wide" : "");
  lab.append(el("span", title));
  const inp = el(options ? "select" : multi ? "textarea" : "input");
  inp.id = "field-" + key;
  inp.setAttribute("aria-label", title);
  if (
    (tab === "copy" && key === "text") ||
    (tab === "items" &&
      ["desc", "short", "codex_source", "codex_short", "use_label"].includes(
        key,
      )) ||
    active.copy_fields?.includes(key)
  ) {
    if (typeof draft[key] === "string" && !options)
      inp.dataset.termTarget = title;
  }
  inp.disabled = disabled;
  if (options) {
    for (const [v, n] of Object.entries(options)) inp.add(new Option(n, v));
  } else if (number) {
    inp.type = "number";
    inp.min = key === "camp" ? "1" : "0";
    inp.step = tab === "occasions" ? "any" : "1";
  }
  inp.value = String(draft[key] ?? "");
  inp.oninput = () => {
    draft[key] = number
      ? inp.value === ""
        ? null
        : Number(inp.value)
      : key === "staple" || key === "隐藏"
        ? inp.value === "true"
        : inp.value;
    dirty = true;
    status("有未写入的修改");
    if (key === "icon_id") $("bigicon").replaceChildren(icon(inp.value));
    if (key === "text" || key === "文字") renderSample(draft[key]);
    if (tab === "items") {
      if (key === "use_kind") {
        const args = catalog.item_schema.specs[draft.use_kind]?.arguments ?? {};
        draft.effect_args = Object.fromEntries(Object.entries(draft.effect_args ?? {}).filter(([key]) => key in args));
        renderEffectArguments();
      }
      renderItemPreview();
    }
  };
  lab.append(inp);
  parent.append(lab);
  return inp;
}
function section(title) {
  const f = el("fieldset");
  f.append(el("legend", title));
  $("form").append(f);
  return f;
}
function displayTerms(text) {
  return text
    .replace(
      /\[\[term:([A-Z_]+(?:\/[a-zA-Z0-9_]+)*)\]\]/g,
      (token, id) => catalog.copy_terms[id] ?? token,
    )
    .replace(/\[\[level:(\d+|%d|\{[a-z_]+\})\]\]/g, "Lv\u2004$1");
}

function renderCopyPreview(host, text) {
  const nodes = [];
  const pattern = /\[\[icon:([a-z0-9_]+(?:\/[a-z0-9_]+)*(?::[a-z0-9_]+)?)(?:\|([^\[\]\r\n]+))?\]\]/g;
  let from = 0;
  for (const match of text.matchAll(pattern)) {
    const [token, id, alt] = match;
    const at = match.index;
    nodes.push(document.createTextNode(text.slice(from, at)));
    const resource = id.replace(/^resources\//, "");
    const name = catalog.copy_terms[`RESOURCES/${resource}`];
    if (name) {
      const image = el("img");
      image.className = "inline-resource-icon";
      image.src = `/resource-icon/${resource}`;
      image.alt = alt || name;
      nodes.push(image);
    } else if (catalog.copy_icons?.[id]) {
      const spec = catalog.copy_icons[id];
      const url = `/icon-image/${encodeURIComponent(id)}`;
      if (spec.region && spec.sheet) {
        const [x, y, width, height] = spec.region;
        const [sheetWidth, sheetHeight] = spec.sheet;
        const image = el("span");
        image.className = "inline-resource-icon";
        image.setAttribute("role", "img");
        image.setAttribute("aria-label", alt || "");
        image.style.backgroundImage = `url("${url}")`;
        image.style.backgroundSize = `${100 * sheetWidth / width}% ${100 * sheetHeight / height}%`;
        image.style.backgroundPosition = `${100 * x / Math.max(1, sheetWidth - width)}% ${100 * y / Math.max(1, sheetHeight - height)}%`;
        nodes.push(image);
      } else {
        const image = el("img");
        image.className = "inline-resource-icon";
        image.src = url;
        image.alt = alt || "";
        nodes.push(image);
      }
    } else {
      nodes.push(document.createTextNode(alt || token));
    }
    from = at + token.length;
  }
  nodes.push(document.createTextNode(text.slice(from)));
  host.replaceChildren(...nodes);
}

function addTermPicker() {
  const targets = [...$("form").querySelectorAll("[data-term-target]")];
  if (!targets.length) return;
  const area = section("插入术语或资材图标");
  if (targets.length === 1) targets[0].closest("fieldset").after(area);
  const target = el("select");
  target.setAttribute("aria-label", "插入到字段");
  for (const input of targets)
    target.add(new Option(input.dataset.termTarget, input.id));
  const input = el("input");
  input.placeholder = "搜索名称或术语 ID";
  input.setAttribute("aria-label", "搜索术语");
  input.setAttribute("list", "copy-term-options");
  const options = $("copy-term-options");
  if (!options.hasChildNodes()) {
    options.append(...Object.entries(catalog.copy_terms).map(([id, name]) => new Option(name, id)));
  }
  const insert = el("button", "插入术语");
  insert.type = "button";
  insert.disabled = true;
  input.oninput = () =>
    (insert.disabled = !Object.hasOwn(catalog.copy_terms, input.value.trim()));
  function insertToken(kind, id) {
    const field = $(target.value);
    field.setRangeText(
      `[[${kind}:${id}]]`,
      field.selectionStart,
      field.selectionEnd,
      "end",
    );
    field.dispatchEvent(new Event("input"));
    field.focus();
  }
  insert.onclick = () => insertToken("term", input.value.trim());
  const resource = el("select");
  resource.setAttribute("aria-label", "选择资材图标");
  for (const [id, name] of Object.entries(catalog.copy_terms))
    if (id.startsWith("RESOURCES/"))
      resource.add(new Option(name, id.split("/")[1]));
  const insertIcon = el("button", "插入图标");
  insertIcon.type = "button";
  insertIcon.onclick = () => insertToken("icon", resource.value);
  if (targets.length > 1) {
    target.classList.add("wide");
    area.append(target);
  }
  area.append(input, insert, resource, insertIcon);
  const hint = el(
    "small",
    "指南、器物详情及已接入的消耗和奖励提示可显示图标。普通标签显示资材名称。",
  );
  hint.className = "wide meta";
  area.append(hint);
}

function renderEffectArguments() {
  const host = $("item-effect-args");
  const spec = catalog.item_schema.specs[draft.use_kind];
  host.replaceChildren();
  $("item-amount").hidden = !spec?.variables.includes("amount");
  for (const [key, rule] of Object.entries(spec?.arguments ?? {})) {
    const label = el("label", rule.label);
    label.className = "field";
    const control = el("input");
    control.type = "number";
    control.min = rule.min;
    control.max = rule.max;
    control.step = "1";
    control.placeholder = "使用默认值";
    control.value = draft.effect_args?.[key] ?? "";
    control.oninput = () => {
      draft.effect_args ??= {};
      if (control.value === "") delete draft.effect_args[key];
      else draft.effect_args[key] = Number(control.value);
      dirty = true;
      status("有未写入的修改");
      renderItemPreview();
    };
    label.append(control);
    host.append(label);
  }
}

function renderItemPreview() {
  const card = $("item-preview");
  if (!card) return;
  const summary = el("div");
  summary.append(
    el("strong", draft.name || "未命名物品"),
    el(
      "small",
      catalog.item_schema.rarities[draft.rarity] + " · " + label(active.group),
    ),
  );
  const description = el("p");
  let descriptionText = draft.desc ? displayTerms(draft.desc) : "物品说明";
  const quantity = catalog.item_schema.specs[draft.use_kind]?.quantity;
  if (quantity && descriptionText.includes("{amount}")) {
    const camp = Math.max(1, Number(draft.camp) || 1);
    const defaults = catalog.item_schema.quantity_rules;
    const base = draft.effect_args?.base ?? defaults[quantity.base_rule] ?? quantity.base ?? 0;
    const perCamp = draft.effect_args?.per_camp ?? defaults[quantity.per_camp_rule] ?? 0;
    descriptionText = descriptionText.replaceAll("{amount}", String(base + camp * perCamp));
  }
  renderCopyPreview(description, descriptionText);
  summary.append(description);
  card.replaceChildren(icon(draft.icon_id), summary);
}
function renderSample(text = draft.text) {
  const host = $("sample");
  if (!host) return;
  text = displayTerms(text);
  const tokens = [
    ...text.matchAll(/%%|%[-+0-9.*]*[sdifxXc]|\{([a-zA-Z_]\w*)\}/g),
  ];
  const vals = new Map(
    [...host.querySelectorAll("input")].map((x) => [x.dataset.arg, x.value]),
  );
  host.replaceChildren();
  const out = el("div");
  out.className = "wide live";
  const args = new Map();
  let index = 0;
  for (const t of tokens) {
    if (t[0] === "%%") continue;
    const name = t[1] ?? "参数 " + ++index;
    if (args.has(name)) continue;
    const l = el("label", name),
      i = el("input");
    i.dataset.arg = name;
    i.value = vals.get(name) ?? (t[0].endsWith("d") ? "3" : name);
    l.className = "field";
    l.append(i);
    host.append(l);
    args.set(name, i);
    i.oninput = update;
  }
  function update() {
    let n = 0;
    const rendered = text.replace(
      /%%|%[-+0-9.*]*[sdifxXc]|\{([a-zA-Z_]\w*)\}/g,
      (token, name) =>
        token === "%%" ? "%" : args.get(name ?? "参数 " + ++n).value,
    );
    renderCopyPreview(out, rendered);
  }
  host.append(out);
  update();
}
function renderForm() {
  $("form").replaceChildren();
  $("preview").hidden = false;
  $("bigicon").replaceChildren();
  $("context").textContent = modules[tab] + " / " + label(active.group);
  $("title").textContent = creating
    ? "新建" + (tab === "items" ? "补给物品" : "草稿")
    : tab === "copy"
      ? "编辑文案"
      : active.title;
  $("key").textContent = creating
    ? ""
    : tab === "copy"
      ? JSON.parse(active.key).slice(1).join(" › ")
      : active.key;
  $("verify").hidden =
    ![
      "items",
      "stages",
      "humans",
      "monsters",
      "neighbors",
      "terms",
      ...editorial.filter((module) => module !== "occasions"),
    ].includes(tab) || creating;
  if (active.target) {
    $("preview").hidden = true;
    const link = el("button", "打开资料编辑");
    link.type = "button";
    link.onclick = () =>
      switchTab(active.target, active.key);
    section(active.group).append(link);
  } else if (creating && tab === "achievements") {
    const identity = section("功绩");
    field(identity, "name", "名称");
    field(identity, "id", "功绩 ID");
    field(identity, "desc", "说明", { wide: true, multi: true });
    field(identity, "kind", "达成条件", { options: {
      "": "交给 AI 完善",
      ...Object.fromEntries(Object.entries(catalog.achievement_schema.conditions).map(([kind, name]) => [kind, name + " (" + kind + ")"])),
    } });
    field(identity, "goal", "目标", { number: true });
    field(identity, "stage", "分组", { number: true, options: catalog.achievement_schema.groups });
    field(identity, "gold", "奖励金币", { number: true });
    field(identity, "wood", "奖励木材", { number: true });
    field(identity, "metals", "奖励秘银", { number: true });
  } else if (active.draftOnly) {
    $("preview").hidden = true;
    const identity = section("草稿");
    field(identity, "name", "名称");
    field(identity, "id", "计划使用的 ID");
  } else if (editorial.includes(tab)) {
    const f = section(active.group);
    if (active.note)
      f.append(Object.assign(el("p", active.note), { className: "wide meta" }));
    for (const [name, value] of Object.entries(draft)) {
      const options =
        name === "隐藏"
          ? { true: "隐藏", false: "显示" }
          : name === "分组"
            ? Object.fromEntries(
                catalog.records
                  .filter(
                    (r) =>
                      r.module === "achievements" && r.key.startsWith("group:"),
                  )
                  .map((r) => [r.key.split(":")[1], r.title]),
              )
            : undefined;
      field(f, name, name, {
        options,
        number: typeof value === "number",
        wide: typeof value === "string",
        multi:
          typeof value === "string" && tab !== "glossary" && name !== "名称",
      });
    }
    if (tab === "shared_npc") {
      section("参数预览").id = "sample";
      renderSample(draft["文字"]);
    }
  } else if (tab === "items") {
    $("bigicon").append(icon(draft.icon_id));
    let f = section("基本资料");
    field(f, "name", "正式名");
    field(f, "id", "物品 ID", { disabled: !creating });
    field(f, "rarity", "稀有度", { options: catalog.item_schema.rarities });
    field(f, "icon_id", "图标", {
      options: {
        ...Object.fromEntries(Object.keys(catalog.icons).map((k) => [k, k])),
        [draft.icon_id]: draft.icon_id,
        __ai_icon__: "让 AI 生成并注册",
      },
    });
    field(f, "desc", "物品说明", { wide: true, multi: true });
    f = section("商铺与使用");
    field(f, "camp", "营火等级", { number: true });
    field(f, "staple", "常备上架", { options: { true: "是", false: "否" } });
    field(f, "buy_base", "购买基价", { number: true });
    field(f, "sell_base", "寄售基价", { number: true });
    const choices =
      active.group === "supplies" ? { ...catalog.item_schema.effects } : {};
    choices.__ai_effect__ = "交给 AI 实现新效果";
    choices[draft.use_kind] =
      catalog.item_schema.specs[draft.use_kind]?.label ?? draft.use_kind;
    field(f, "use_kind", "使用效果", { options: choices });
    const amount = el("button", "在说明中插入产出数量");
    amount.id = "item-amount";
    amount.type = "button";
    amount.onclick = () => {
      const input = $("field-desc");
      input.setRangeText("{amount}", input.selectionStart, input.selectionEnd, "end");
      input.dispatchEvent(new Event("input"));
      input.focus();
    };
    const effectArgs = el("div");
    effectArgs.id = "item-effect-args";
    effectArgs.className = "wide";
    f.append(effectArgs, amount);
    renderEffectArguments();
    field(f, "use_label", "动作文字");
    field(f, "short", "行囊短说明", { wide: true });
    f = section("物品图鉴");
    field(f, "codex_source", "获取来源");
    field(f, "codex_jump", "前往页面", {
      options:
        draft.codex_jump === "camp"
          ? { ...catalog.item_schema.jumps, camp: "本阵（当前回退行囊）" }
          : catalog.item_schema.jumps,
    });
    field(f, "codex_short", "图鉴短说明", { wide: true });
    const card = el("div");
    card.id = "item-preview";
    card.className = "wide";
    section("物品详情预览").append(card);
    renderItemPreview();
  } else if (["humans", "monsters", "neighbors"].includes(tab)) {
    editPerson({
      record: active,
      draft,
      schema: catalog.people_schema,
      section,
      api,
      changed: () => {
        dirty = true;
        status("有未写入的修改");
      },
    });
  } else if (tab === "stages") {
    editStage({
      record: active,
      draft,
      schema: catalog.stage_schema,
      section,
      changed: () => {
        dirty = true;
        status("有未写入的修改");
      },
      renderArt: async () => {
        try {
          return (await api("stage-art", request())).image;
        } catch (e) {
          dialog("预览失败", e.message, false);
          return null;
        }
      },
    });
  } else {
    field(
      section(tab === "terms" ? "术语" : "原文"),
      "text",
      tab === "terms" ? "物品正式名" : "显示文字",
      { wide: true, multi: tab === "copy" },
    );
    if (tab === "copy") {
      const sample = section("参数预览");
      sample.id = "sample";
      renderSample();
    }
  }
  if (!active.target) {
    const task = aiQueue.get(taskKey(tab, active.key)) ?? pendingAI.get(taskKey(tab, active.key));
    const author = section("交给 AI 完善");
    const note = el("textarea");
    note.id = "ai-note";
    note.className = "form-control wide";
    note.setAttribute("aria-label", "交给 AI 完善");
    note.placeholder = "填写想要的效果、文案、图标构图或其他要求";
    note.maxLength = 4000;
    note.value = task?.note ?? task?.author_request ?? "";
    note.oninput = () => {
      dirty = true;
      status("有未写入的修改");
    };
    const video = el("input");
    video.type = "checkbox";
    video.id = "ai-video";
    video.checked = Boolean(task?.video);
    video.onchange = note.oninput;
    const label = el("label");
    label.append(video, document.createTextNode(" 制作演示视频"));
    author.append(note, label);
    if (tab === "achievements" && (creating || active.runtime === "achievement")) {
      const badgeLabel = el("label");
      const badge = el("input");
      badge.type = "checkbox";
      badge.id = "ai-badge";
      badge.checked = Boolean(task?.badge || task?.icon);
      badge.onchange = note.oninput;
      badgeLabel.append(badge, document.createTextNode(" 让 AI 生成并注册徽章"));
      author.append(badgeLabel);
    }
    if (task?.pending_validation) author.append(el("p", task.pending_validation));
  }
  $("handoff-open").hidden = Boolean(active.target);
  addTermPicker();
  $("refs").replaceChildren(
    ...active.files.map((f) =>
      Object.assign(el("div", f), { className: "ref" }),
    ),
  );
  if (!creating && !active.target) {
    const btn = el("button", "查找直接引用");
    btn.type = "button";
    btn.onclick = async () => {
      try {
        const refs = await api("references", { module: tab, key: active.key });
        dialog(
          "直接引用位置",
          refs.references.join("\n") || "按目录动态读取，没有匹配的字面键。",
          false,
        );
      } catch (e) {
        dialog("查询失败", e.message, false);
      }
    };
    $("refs").append(btn);
  }
  if (["items", "terms"].includes(tab) && !creating) {
    const b = el("button", tab === "terms" ? "打开对应物品" : "打开正式名");
    b.type = "button";
    b.onclick = () => {
      switchTab(tab === "items" ? "terms" : "items", active.key);
    };
    $("refs").append(b);
  }
}
function newEntry() {
  if (!okLeave()) return;
  const key = "draft_" + crypto.randomUUID().replaceAll("-", "").slice(0, 12);
  if (tab === "achievements") {
    const schema = catalog.achievement_schema;
    openRecord({
      key, title: "新建功绩", group: "功绩", revision: schema.revision,
      files: ["data/game_balance.json"],
      value: { id: "", name: "", desc: "", kind: "", goal: null, stage: 1, gold: 0, wood: 0, metals: 0 },
    }, true, true);
    $("field-name").focus();
    return;
  }
  if (tab !== "items") {
    const base = catalog.records.find((record) => !record.localDraft);
    if (!base) return;
    openRecord({ ...base, key, title: "新建草稿", draftOnly: true, value: { id: "", name: "" } }, true, true);
    $("field-name").focus();
    return;
  }
  const base = catalog.byKey.get("timber_bundle");
  openRecord(
    {
      ...base,
      key,
      title: "新建物品",
      value: {
        ...base.value,
        id: "",
        name: "",
        desc: "",
        short: "",
        codex_source: "",
        codex_short: "",
      },
    },
    true,
    true,
  );
  $("field-name").focus();
}
function dialog(title, text) {
  $("review-latest").hidden = true;
  $("dialogtitle").textContent = title;
  $("output").textContent = text;
  if (!$("dialog").open) $("dialog").showModal();
}
function request() {
  const name = creating ? (draft.id.trim() || active.key) : active.key;
  const previous = aiQueue.get(taskKey(tab, name))?.request;
  const payload = {
    module: tab, key: name, value: structuredClone(draft),
    revision: previous?.revision ?? active.revision,
    contract_revision: previous?.contract_revision ?? active.contract_revision, create: creating,
    draft_only: creating && (Boolean(active.draftOnly) || !draft.id.trim()),
  };
  if (tab === "stages" && !creating) {
    const schema = catalog.stage_schema;
    const wave = draft.scope === "inherit" ? active.home_wave : draft.wave_id;
    payload.dependencies = {
      stage: active.source, wave: schema.waves[wave] ?? null, home: active.base,
      board: schema.maps[draft.layout] ?? null,
      theme: schema.theme_sources[draft.theme] ?? null,
      landmark: schema.landmark_sources[draft.landmark] ?? null,
      shared: draft.scope === "shared" ? Object.keys(schema.routes).filter((key) => schema.routes[key] === wave) : [],
    };
    if (previous?.dependencies) {
      const baseline = previous.dependencies;
      payload.revision = previous.revision;
      Object.assign(payload.dependencies, {stage: baseline.stage, home: baseline.home});
      const prior = previous.value;
      const priorWave = prior.scope === "inherit" ? active.home_wave : prior.wave_id;
      if (priorWave === wave) payload.dependencies.wave = baseline.wave;
      if (prior.layout === draft.layout) payload.dependencies.board = baseline.board;
      if (prior.theme === draft.theme) payload.dependencies.theme = baseline.theme;
      if (prior.landmark === draft.landmark) payload.dependencies.landmark = baseline.landmark;
      if (priorWave === wave && prior.scope === draft.scope) payload.dependencies.shared = baseline.shared;
    }
  }
  return payload;
}
function queueCurrent() {
  const pending = request();
  const key = taskKey(tab, pending.key);
  if (creating && active.key && active.key !== pending.key) aiQueue.delete(taskKey(tab, active.key));
  aiQueue.set(key, {
    request: pending,
    title: active.title,
    files: active.files,
    before: aiQueue.get(key)?.before ?? active.value,
    draft_key: creating ? active.key : undefined,
    note: $("ai-note")?.value ?? "",
    video: $("ai-video")?.checked ?? false,
    badge: $("ai-badge")?.checked ?? false,
  });
}

async function refreshAITasks() {
  pendingAI = new Map((await api("ai-tasks")).map((entry) => [taskKey(entry.module, entry.id), entry]));
}

$("handoff-open").onclick = async () => {
  if (dirty || $("ai-note")?.value || $("ai-video")?.checked || $("ai-badge")?.checked) queueCurrent();
  if (!aiQueue.size && !pendingAI.size) {
    status("先修改条目或填写交给 AI 的要求");
    return;
  }
  const button = $("handoff-open");
  button.disabled = true;
  const results = new Map(pendingAI);
  const errors = [];
  let video = false, applied = 0;
  status("正在保存并生成任务书…");
  try {
    for (const [key, task] of aiQueue) {
      try {
        const result = await api("ai-save", task);
        results.set(key, result.entry);
        pendingAI = new Map(result.pending.map((entry) => [taskKey(entry.module, entry.id), entry]));
        video ||= task.video;
        applied += Number(result.applied);
        aiQueue.delete(key);
      } catch (error) {
        errors.push((task.request.key || task.title) + "  " + error.message);
      }
    }
    if (results.size) downloadHandoff([...results.values()], video || [...results.values()].some((entry) => entry.video));
    const key = request().key;
    if (!errors.length) {
      dirty = false;
      button.disabled = false;
      await switchTab(tab, key, true);
    }
    if (errors.length) {
      dialog("保存冲突或错误", errors.join("\n\n"));
      $("review-latest").hidden = creating || !aiQueue.has(taskKey(tab, active?.key));
    }
    status(errors.length ? "有条目未写入，草稿仍在编辑器中" : `已写入 ${applied} 项，${pendingAI.size} 项待 AI 完善。任务书已下载。`);
  } finally {
    button.disabled = false;
  }
};

$("preview").onclick = async () => {
  const button = $("preview");
  const record = active;
  const pending = request();
  button.disabled = true;
  status("正在检查变更…");
  try {
    const result = await api("preview", pending);
    if (active !== record) return;
    if (JSON.stringify(pending.value) !== JSON.stringify(draft)) {
      status("草稿已有新修改，请重新查看变更");
      return;
    }
    dialog("变更预览", result.diff || "没有改动。", false);
    status(dirty ? "有未写入的修改" : "");
  } catch (error) {
    if (active === record) {
      dialog("请检查输入", error.message, false);
      status("变更检查未通过");
    }
  } finally {
    button.disabled = false;
  }
};
$("review-latest").onclick = () => {
  if (!active || !confirm("打开磁盘版本会清除当前条目的待写入草稿。确定打开？")) return;
  aiQueue.delete(taskKey(tab, active.key));
  dirty = false;
  $("dialog").close();
  switchTab(tab, active.key, true);
};

$("verify").onclick = async () => {
  if (dirty) {
    status("请先写入修改，再运行验证");
    return;
  }
  const b = $("verify");
  b.disabled = true;
  status("Godot 正在验证…");
  try {
    const r = await api(
      "verify",
      tab === "stages"
        ? request()
        : { module: active.target ?? tab, key: active.key },
    );
    dialog(tab === "items" ? "隔离存档验证" : "运行验证", r.message, false);
    status("验证通过");
  } catch (e) {
    dialog("验证未通过", e.message, false);
    status("验证未通过");
  } finally {
    b.disabled = false;
  }
};
$("create").onclick = newEntry;
$("reload").onclick = () => switchTab(tab, active?.key, true);
$("show-list").onclick = () => {
  workspace.dataset.pane = "list";
  ($("records").querySelector('[aria-current="true"]') ?? $("search")).focus();
};
$("records").onclick = (event) => {
  const button = event.target.closest("button[data-key]");
  if (button && okLeave()) openRecord(catalog.byKey.get(button.dataset.key), false, true);
};
$("back").onclick = $("close").onclick = () => $("dialog").close();
for (const b of document.querySelectorAll("[data-tab]"))
  b.onclick = () => switchTab(b.dataset.tab);
function updateSearch() {
  page = 0;
  cancelAnimationFrame(searchFrame);
  searchFrame = requestAnimationFrame(() => {
    if (catalog) showList();
  });
}
$("search").oninput = $("filter").onchange = updateSearch;
$("prev").onclick = () => { page--; showList(); };
$("more").onclick = () => { page++; showList(); };
$("form").onsubmit = (e) => e.preventDefault();
window.addEventListener("beforeunload", (e) => {
  if (dirty) {
    e.preventDefault();
    e.returnValue = "";
  }
});
// Each document keeps its own lease so closing one tab leaves the others running.
const sessionId = crypto.randomUUID();
const reportSession = (active) => {
  void api("editor-session", { id: sessionId, active }, true).catch(() => {});
};
const keepSession = () => reportSession(true);
window.addEventListener("pageshow", keepSession);
window.addEventListener("pagehide", () => reportSession(false));
document.addEventListener("visibilitychange", () => {
  if (!document.hidden) keepSession();
});
setInterval(keepSession, 25_000);
keepSession();

const params = new URL(location.href).searchParams;
const person = params.get("person");
const stage = params.get("stage");
const requestedModule = params.get("module");
if (Object.hasOwn(modules, requestedModule)) {
  await switchTab(requestedModule, params.get("entry") ?? undefined);
} else if (stage) {
  await switchTab("stages", stage);
} else if (person) {
  const module = person.startsWith("Humans/") ? "humans"
    : person.startsWith("Monsters/") ? "monsters" : "neighbors";
  await switchTab(module, person);
} else {
  await switchTab("items");
}
