import { element as tag } from "./dom.js";
const titles = {
  ambient: "闲谈",
  choice: "支持这方的选项",
  win: "得到支持的回应",
  pout: "对方得到支持时的回应",
  topic: "双方共用的话题",
  skill_name: "招式名",
  story: "故事",
  bio: "介绍",
  personality: "性格",
  habit: "习惯",
  clue: "线索",
  bond_note: "关系寄语",
  greet_verb: "问候动作",
  gift_name: "心愿礼",
  gift_label: "赠礼动作",
  gift_reply: "赠礼回应",
  wish_reply: "心愿回应",
  clear: "晴天",
  rain: "雨天",
  snow: "下雪",
  fog: "有雾",
  summer_sun: "盛夏",
  rainbow: "雨后长虹",
  evening: "傍晚",
  late_night: "深夜",
  repeat: "再次互动",
  label: "名称",
  verb: "动作",
  line: "对白",
  reply: "回应",
  great_tag: "上佳结果",
  good_tag: "普通结果",
  great_line: "上佳回应",
  good_line: "普通回应",
  morning: "清晨",
  midday: "白天",
  night: "入夜",
  hp: "生命",
  atk: "攻击",
  def: "防御",
  interval: "攻击间隔",
  range: "射程",
  hp_step: "生命成长",
  atk_step: "攻击成长",
  warrior: "战士",
  archer: "弓手",
  mage: "术士",
  tank: "重卫",
  boss: "区域首领",
};
const groups = {
  profile: "基本资料",
  greetings: "情境问候",
  bond_lines: "关系对白",
  moments: "时节互动",
  extra_moments: "时节互动",
  play: "同乐",
  play_games: "同乐",
  favor: "托付",
  daily_favors: "托付",
  venue_acts: "场所互动",
  npc_lessons: "技艺请教",
  social_pairs: "邻里闲谈",
};
const title = (k) => titles[k] ?? k;
function edit(parent, name, value, callback, options = {}) {
  const label = tag("label");
  label.className = "field" + (options.wide ? " wide" : "");
  label.append(tag("span", name));
  let field;
  if (options.choices) {
    field = tag("select");
    for (const [k, text] of Object.entries(options.choices))
      field.add(new Option(text, k));
  } else if (options.num) {
    field = tag("input");
    field.type = "number";
    field.step = options.integer ? "1" : "any";
    field.min = "0";
  } else field = tag(options.single ? "input" : "textarea");
  field.value = value;
  field.oninput = () =>
    callback(
      options.num
        ? field.value === ""
          ? null
          : Number(field.value)
        : field.value,
    );
  label.append(field);
  parent.append(label);
  return field;
}
function btn(name, fn) {
  const b = tag("button", name);
  b.type = "button";
  b.onclick = fn;
  return b;
}
function note(parent, text) {
  const p = tag("p", text);
  p.className = "wide meta";
  parent.append(p);
}
function animation(record, section, api) {
  const area = section("角色动画"),
    stage = tag("div"),
    canvas = tag("canvas");
  stage.className = "actor-stage wide";
  stage.append(canvas);
  area.append(stage);
  canvas.width = 384;
  canvas.height = 184;
  const ctx = canvas.getContext("2d");
  let generation = 0,
    frame = 0,
    timer,
    clip,
    sheet,
    playing = false;
  function show() {
    ctx.clearRect(0, 0, 384, 184);
    if (!sheet) return;
    const ratio = Math.min(5, 368 / clip.width, 168 / clip.height);
    const scale = ratio >= 1 ? Math.floor(ratio) : ratio,
      w = clip.width * scale,
      h = clip.height * scale;
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(
      sheet,
      frame * clip.width,
      0,
      clip.width,
      clip.height,
      (384 - w) / 2,
      (184 - h) / 2,
      w,
      h,
    );
  }
  function step() {
    clearTimeout(timer);
    if (!canvas.isConnected || !playing || !sheet) return;
    show();
    timer = setTimeout(() => {
      if (!clip.loop && frame === clip.durations.length - 1) {
        playing = false;
        play.textContent = "重播";
        return;
      }
      frame = (frame + 1) % clip.durations.length;
      step();
    }, clip.durations[frame] * 1000);
  }
  const select = edit(
    area,
    "动作",
    record.animations.includes("idle") ? "idle" : record.animations[0],
    load,
    {
      choices: Object.fromEntries(
        record.animations.map((n) => [
          n,
          {
            idle: "待机",
            run: "奔跑",
            death: "倒下",
            hit: "受击",
            jump: "跳跃",
          }[n] ?? n,
        ]),
      ),
    },
  );
  const play = btn("播放", () => {
    if (!sheet) {
      load(select.value, true);
      return;
    }
    playing = !playing;
    if (playing && play.textContent === "重播") frame = 0;
    play.textContent = playing ? "暂停" : "播放";
    step();
  });
  area.append(play);
  const msg = tag("small");
  msg.className = "wide meta";
  area.append(msg);
  async function load(action, auto = false) {
    const id = ++generation;
    clearTimeout(timer);
    playing = false;
    sheet = null;
    show();
    play.disabled = true;
    msg.textContent = "读取动画…";
    try {
      const result = await api("actor-clip", { key: record.key, action });
      const img = new Image();
      img.src = result.image;
      await img.decode();
      if (id !== generation || !canvas.isConnected) return;
      clip = result;
      sheet = img;
      frame = 0;
      show();
      playing = auto || !matchMedia("(prefers-reduced-motion: reduce)").matches;
      play.textContent = playing ? "暂停" : "播放";
      msg.textContent = action + " · " + clip.durations.length + " 帧";
      step();
    } catch (e) {
      if (id === generation) msg.textContent = e.message;
    } finally {
      if (id === generation) play.disabled = false;
    }
  }
  // Fetch only after this editor has been attached to the document.
  load(select.value);
}
function monster(record, draft, schema, section, changed) {
  const host = section("远征出场");
  note(
    host,
    "更换席位会影响该地域所有使用此职业的波次。首领称号由区域单独定义。",
  );
  const references = tag("div");
  references.className = "wide stage-links";
  for (const key of record.stages) {
    const a = tag("a", key);
    a.href = "/?stage=" + key;
    references.append(a);
  }
  if (!record.stages.length) references.textContent = "当前没有出场关卡。";
  host.append(references);
  const positions = [];
  schema.regions.forEach((r, i) => {
    for (const [k, v] of Object.entries(r.lineup))
      if (v === record.key) positions.push([i, k]);
  });
  let [i, k] = positions[0] ?? [0, "warrior"];
  const pane = tag("div");
  pane.className = "wide people-grid";
  host.append(pane);
  function render() {
    pane.replaceChildren();
    edit(
      pane,
      "地域",
      i,
      (v) => {
        i = Number(v);
        render();
      },
      {
        choices: Object.fromEntries(schema.regions.map((r, n) => [n, r.name])),
      },
    );
    edit(
      pane,
      "战斗席位",
      k,
      (v) => {
        k = v;
        render();
      },
      {
        choices: Object.fromEntries(
          Object.keys(schema.regions[i].lineup).map((s) => [s, title(s)]),
        ),
      },
    );
    const original = schema.regions[i].lineup[k],
      change = draft.assignments.find((a) => a.region === i && a.slot === k);
    const choices =
      original === record.key
        ? schema.monsters
        : { [original]: schema.monsters[original], [record.key]: record.title };
    edit(
      pane,
      "席位魔物",
      change?.visual ?? original,
      (visual) => {
        draft.assignments = draft.assignments.filter(
          (a) => a.region !== i || a.slot !== k,
        );
        if (visual !== original)
          draft.assignments.push({ region: i, slot: k, visual });
        changed();
        render();
      },
      { choices },
    );
    for (const a of draft.assignments)
      note(
        pane,
        schema.regions[a.region].name +
          " · " +
          title(a.slot) +
          "：" +
          schema.monsters[schema.regions[a.region].lineup[a.slot]] +
          " → " +
          schema.monsters[a.visual],
      );
  }
  render();
}
function neighbor(record, draft, schema, section, changed) {
  let host = section("邻里档案");
  note(
    host,
    record.title_text +
      " · " +
      record.group +
      (record.keepsake ? " · 信物：" + record.keepsake : ""),
  );
  for (const [key, label] of [["name", "姓名"], ["title", "头衔"]]) {
    edit(host, label, draft[key], (value) => {
      draft[key] = value;
      changed();
    });
  }
  edit(
    host,
    "入住营火等级",
    draft.unlock_camp,
    (v) => {
      draft.unlock_camp = v;
      changed();
    },
    { num: true, integer: true },
  );
  host = section("每日作息");
  for (const [period, entry] of Object.entries(draft.schedule)) {
    edit(
      host,
      title(period) + " · 场所",
      entry.venue,
      (v) => {
        entry.venue = v;
        changed();
      },
      { choices: schema.venues },
    );
    edit(host, title(period) + " · 活动", entry.activity, (v) => {
      entry.activity = v;
      changed();
    });
  }
  host = section("资料与对白");
  const buckets = {};
  for (const path of Object.keys(draft.texts)) {
    const [group] = path.split("/");
    (buckets[group] ??= []).push(path);
  }
  let group = Object.hasOwn(buckets, "greetings")
      ? "greetings"
      : Object.keys(buckets)[0],
    line = buckets[group][0];
  const pane = tag("div");
  pane.className = "wide people-grid";
  host.append(pane);
  function render() {
    pane.replaceChildren();
    edit(
      pane,
      "文案用途",
      group,
      (g) => {
        group = g;
        line = buckets[g][0];
        render();
      },
      {
        choices: Object.fromEntries(
          Object.keys(buckets).map((k) => [k, groups[k] ?? k]),
        ),
      },
    );
    edit(
      pane,
      "情境或字段",
      line,
      (k) => {
        line = k;
        render();
      },
      {
        choices: Object.fromEntries(
          buckets[group].map((k) => [
            k,
            k
              .split("/")
              .slice(1)
              .map((x) => schema.pairs[x] ?? schema.venues[x] ?? title(x))
              .join(" · "),
          ]),
        ),
      },
    );
    const preview = tag("p");
    preview.className = "wide live";
    const display = () => {
      const use = line.split("/").at(-1);
      const speaker =
        {
          topic: "共同话题",
          choice: "玩家选项",
          verb: "动作",
          label: "名称",
          good_tag: "普通结果",
          great_tag: "上佳结果",
        }[use] ?? record.title;
      preview.textContent = speaker + "　「" + draft.texts[line] + "」";
    };
    edit(
      pane,
      "文字",
      draft.texts[line],
      (v) => {
        draft.texts[line] = v;
        changed();
        display();
      },
      { wide: true },
    );
    if (group !== "profile") {
      display();
      pane.append(preview);
    }
  }
  render();
}
export function editPerson({ record, draft, schema, section, changed, api }) {
  if (record.module === "neighbors") {
    neighbor(record, draft, schema, section, changed);
    return;
  }
  const identity = section("正式名");
  edit(
    identity,
    "角色正式名",
    draft.name,
    (v) => {
      draft.name = v;
      changed();
    },
    { single: true },
  );
  note(identity, "正式名保存在角色表中。");
  animation(record, section, api);
  if (record.module === "humans") {
    const f = section("招募与职业");
    edit(
      f,
      "所属职业",
      draft.pool,
      (v) => {
        draft.pool = v;
        changed();
      },
      { choices: schema.jobs },
    );
    if (record.default_for) {
      note(
        f,
        "这是「" +
          schema.jobs[record.default_for] +
          "」的默认形象。以下职业属性由该原型的成员共用。",
      );
      for (const [k, v] of Object.entries(draft.archetype))
        edit(
          f,
          k === "skill" ? "职业招式名" : k === "role" ? "职业部署定位" : title(k),
          v,
          (n) => {
            draft.archetype[k] = n;
            changed();
          },
          {
            num: typeof v === "number",
            integer: ["hp", "atk", "def"].includes(k),
          },
        );
    }
  } else monster(record, draft, schema, section, changed);
  const f = section("图鉴资料");
  for (const [k, v] of Object.entries(draft.profile))
    edit(
      f,
      title(k),
      v,
      (n) => {
        draft.profile[k] = n;
        changed();
      },
      { wide: k === "story" },
    );
  if (record.module === "monsters")
    edit(
      f,
      "图鉴短文（可选）",
      draft.lore,
      (v) => {
        draft.lore = v;
        changed();
      },
      { wide: true },
    );
}
