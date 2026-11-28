import { setupHandoff } from "./handoff.js";
import { editPerson } from "./people.js";
import { editStage } from "./stages.js";
const $ = (id) => document.getElementById(id);
const el = (tag, text) =>
  Object.assign(document.createElement(tag), { textContent: text ?? "" });
const modules = {
  items: "物品",
  stages: "远征关卡",
  humans: "人物",
  monsters: "魔物",
  neighbors: "邻里",
  copy: "文案",
  terms: "物品术语",
  achievements: "功绩",
  codex: "图鉴",
  glossary: "术语",
  shared_npc: "共用对白",
};
const editorial = ["achievements", "codex", "glossary", "shared_npc"];
const categories = { supplies: "补给", curios: "珍玩", gifts: "礼物" };
let catalog,
  tab = "items",
  active,
  draft,
  dirty = false,
  creating = false,
  limit = 80,
  proposal;
const status = (text) => ($("status").textContent = text);
async function api(path, payload) {
  const options = payload
    ? {
        method: "POST",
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
  const tile = el("span"),
    cell = el("span"),
    pos = catalog.icons[key] || [0, 0];
  tile.className = "tile";
  cell.className = "icon";
  cell.style.backgroundPosition = `-${pos[0] * 32}px -${pos[1] * 32}px`;
  tile.append(cell);
  return tile;
}
function okLeave() {
  return !dirty || confirm("放弃当前尚未写入的修改？");
}
function label(group) {
  return categories[group] || group;
}
function showList() {
  const q = $("search").value.toLowerCase(),
    group = $("filter").value;
  const rows = catalog.records.filter(
    (r) =>
      r.module === tab &&
      (!group || r.group === group) &&
      (r.title + " " + r.key + " " + JSON.stringify(r.value))
        .toLowerCase()
        .includes(q),
  );
  $("count").textContent = rows.length + " 条";
  $("records").replaceChildren();
  for (const r of rows.slice(0, limit)) {
    const b = el("button"),
      span = el("span");
    b.className =
      "record" + (active?.key === r.key && !creating ? " active" : "");
    if (tab === "items") b.append(icon(r.value.icon_id));
    span.append(
      el("strong", r.title),
      el("small", tab === "copy" ? r.group : r.key),
    );
    b.append(span);
    b.onclick = () => {
      if (okLeave()) openRecord(r);
    };
    $("records").append(b);
  }
  $("more").hidden = rows.length <= limit;
  return rows;
}
function groupOptions() {
  const f = $("filter");
  f.replaceChildren(
    new Option(
      tab === "stages"
        ? "全部地域"
        : ["humans", "monsters", "neighbors"].includes(tab)
          ? "全部分组"
          : "全部用途",
      "",
    ),
  );
  [
    ...new Set(
      catalog.records.filter((r) => r.module === tab).map((r) => r.group),
    ),
  ].forEach((g) => f.add(new Option(label(g), g)));
}
function openRecord(r, isNew = false) {
  active = r;
  const address = new URL(location.href);
  if (tab === "stages" && r) address.searchParams.set("stage", r.key);
  else address.searchParams.delete("stage");
  if (["humans", "monsters", "neighbors"].includes(tab) && r)
    address.searchParams.set("person", r.key);
  else address.searchParams.delete("person");
  if (editorial.includes(tab) && r) {
    address.searchParams.set("module", tab);
    address.searchParams.set("entry", r.key);
  } else {
    address.searchParams.delete("module");
    address.searchParams.delete("entry");
  }
  history.replaceState(null, "", address);
  creating = isNew;
  dirty = isNew;
  proposal = null;
  $("empty").hidden = !!r;
  $("detail").hidden = !r;
  if (r) {
    draft = structuredClone(r.value);
    renderForm();
    status(isNew ? "新物品尚未写入" : "");
  }
  showList();
}
function switchTab(target, preferred) {
  if (!okLeave()) return;
  tab = target;
  dirty = false;
  active = null;
  limit = 80;
  $("listtitle").textContent = modules[tab];
  $("create").hidden = tab !== "items";
  $("search").value = "";
  document
    .querySelectorAll("[data-tab]")
    .forEach((b) => b.classList.toggle("active", b.dataset.tab === tab));
  groupOptions();
  openRecord(preferred ?? showList()[0]);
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
    if (tab === "items") renderItemPreview();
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
  return text.replace(
    /\[\[term:([A-Z_]+(?:\/[a-zA-Z0-9_]+)?)\]\]/g,
    (token, id) => catalog.copy_terms[id] ?? token,
  );
}

function renderCopyPreview(host, text) {
  const parts = text.split(/(\[\[icon:[a-z0-9_]+\]\])/g);
  host.replaceChildren(
    ...parts.map((part, index) => {
      if (index % 2 === 0) return document.createTextNode(part);
      const id = part.slice(7, -2);
      const name = catalog.copy_terms[`RESOURCES/${id}`];
      if (!name) return document.createTextNode(part);
      const image = el("img");
      image.className = "inline-resource-icon";
      image.src = `/resource-icon/${id}`;
      image.alt = name;
      image.title = name;
      return image;
    }),
  );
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
  const options = el("datalist");
  options.id = "copy-term-options";
  for (const [id, name] of Object.entries(catalog.copy_terms))
    options.append(new Option(name, id));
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
    target.className = "wide";
    area.append(target);
  }
  area.append(input, options, insert, resource, insertIcon);
  const hint = el(
    "small",
    "指南、器物详情及已接入的消耗和奖励提示可显示图标。普通标签显示资材名称。",
  );
  hint.className = "wide meta";
  area.append(hint);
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
  renderCopyPreview(
    description,
    draft.desc ? displayTerms(draft.desc) : "物品说明",
  );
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
    ? "新建补给物品"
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
      ...editorial,
    ].includes(tab) || creating;
  if (active.target) {
    $("preview").hidden = true;
    const link = el("button", "打开资料编辑");
    link.type = "button";
    link.onclick = () =>
      switchTab(
        active.target,
        catalog.records.find(
          (r) => r.module === active.target && r.key === active.key,
        ),
      );
    section(active.group).append(link);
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
      options: Object.fromEntries(
        Object.keys(catalog.icons).map((k) => [k, k]),
      ),
    });
    field(f, "desc", "物品说明", { wide: true, multi: true });
    f = section("万屋与使用");
    field(f, "camp", "营火等级", { number: true });
    field(f, "staple", "常备上架", { options: { true: "是", false: "否" } });
    field(f, "buy_base", "购买基价", { number: true });
    field(f, "sell_base", "寄售基价", { number: true });
    const choices =
      active.group === "supplies" ? { ...catalog.item_schema.effects } : {};
    choices[draft.use_kind] =
      catalog.item_schema.effects[draft.use_kind] ?? draft.use_kind;
    field(f, "use_kind", "使用效果", { options: choices });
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
      if (!okLeave()) return;
      dirty = false;
      const id = active.key;
      switchTab(tab === "items" ? "terms" : "items");
      openRecord(catalog.records.find((r) => r.module === tab && r.key === id));
    };
    $("refs").append(b);
  }
}
function newItem() {
  if (!okLeave()) return;
  const base = catalog.records.find(
    (r) => r.module === "items" && r.key === "timber_bundle",
  );
  openRecord(
    {
      ...base,
      key: "",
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
  );
  $("field-name").focus();
}
function dialog(title, text, save) {
  $("dialogtitle").textContent = title;
  $("output").textContent = text;
  $("save").hidden = !save;
  if (!$("dialog").open) $("dialog").showModal();
}
function request() {
  return {
    module: tab,
    key: creating ? draft.id : active.key,
    value: draft,
    revision: active.revision,
    create: creating,
  };
}
async function refresh(key) {
  catalog = await api("catalog");
  groupOptions();
  const rows = showList();
  openRecord(
    catalog.records.find((r) => r.module === tab && r.key === key) ?? rows[0],
  );
}
setupHandoff(() => ({
  module: active.target ?? tab,
  id: creating ? String(draft.id ?? "").trim() : active.key,
  name: draft.name || draft["名称"] || active.title,
  state: dirty ? "未写入草稿" : "工作树快照",
  source_files: active.files,
  source_revision: active.revision,
  values: draft,
}));
$("preview").onclick = async () => {
  try {
    proposal = request();
    const r = await api("preview", proposal);
    dialog("变更预览", r.diff || "没有改动。", !!r.diff);
  } catch (e) {
    dialog("请检查输入", e.message, false);
  }
};
$("save").onclick = async () => {
  const b = $("save");
  b.disabled = true;
  try {
    const key = proposal.key;
    await api("save", proposal);
    dirty = false;
    await refresh(key);
    $("dialog").close();
    status("已写入工作树");
  } catch (e) {
    dialog("写入失败", e.message, false);
  } finally {
    b.disabled = false;
  }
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
$("create").onclick = newItem;
$("reload").onclick = () => {
  if (okLeave())
    refresh(active?.key).catch((e) => dialog("载入失败", e.message, false));
};
$("back").onclick = $("close").onclick = () => $("dialog").close();
for (const b of document.querySelectorAll("[data-tab]"))
  b.onclick = () => switchTab(b.dataset.tab);
for (const node of [$("search"), $("filter")])
  node.oninput = () => {
    limit = 80;
    showList();
  };
$("more").onclick = () => {
  limit += 80;
  showList();
};
$("form").onsubmit = (e) => e.preventDefault();
window.addEventListener("beforeunload", (e) => {
  if (dirty) {
    e.preventDefault();
    e.returnValue = "";
  }
});
try {
  catalog = await api("catalog");
  const params = new URL(location.href).searchParams;
  const stage = params.get("stage");
  const target = catalog.records.find(
    (r) =>
      (r.module === "stages" && r.key === stage) ||
      (r.module === params.get("module") && r.key === params.get("entry")) ||
      (["humans", "monsters", "neighbors"].includes(r.module) &&
        r.key === new URL(location.href).searchParams.get("person")),
  );
  switchTab(target?.module ?? "items", target);
} catch (e) {
  dialog("载入失败", e.message, false);
}
