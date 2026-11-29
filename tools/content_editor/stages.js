import { element as node } from "./dom.js";
const classes = { warrior: "战士", archer: "弓手", mage: "术士", tank: "重卫" };
const weather = {
  night_fireflies: "夜萤",
  none: "无",
  petals: "花瓣",
  leaves: "落叶",
  snow: "飘雪",
  fireflies: "流萤",
  rain: "细雨",
  spores: "孢子",
  ash: "飞灰",
  wind_sand: "风沙",
  sea_spray: "浪花",
  chaff: "谷屑",
  paper_slips: "纸片",
  cinders: "余烬",
  catkins: "柳絮",
};
const profiles = {
  "": "跟随主题",
  morning: "晨光",
  day: "白昼",
  dusk: "黄昏",
  night: "夜间",
};
function button(text, action) {
  const b = node("button", text);
  b.type = "button";
  b.onclick = action;
  return b;
}
function select(title, options, selected, change) {
  const label = node("label");
  label.className = "field";
  label.append(node("span", title));
  const input = node("select");
  for (const [id, text] of options) input.add(new Option(text, id));
  input.value = selected;
  input.onchange = () => change(input.value);
  label.append(input);
  return label;
}
function input(title, value, change, num = false) {
  const label = node("label");
  label.className = "field";
  label.append(node("span", title));
  const field = node("input");
  field.type = num ? "number" : "text";
  if (num) {
    field.min = "0";
    field.step = "any";
  }
  field.value = value;
  field.oninput = () =>
    change(
      num ? (field.value === "" ? null : Number(field.value)) : field.value,
    );
  label.append(field);
  return label;
}
export function editStage({
  record,
  draft,
  schema,
  section,
  changed,
  renderArt,
}) {
  let wi = 0,
    ei = 0;
  const clone = structuredClone;
  const art = section("棋盘与战场美术");
  function write(key, v) {
    draft[key] = v;
    changed();
    image.hidden = true;
  }
  const layoutOptions = [
    ["", "跟随关位默认 · " + schema.maps[record.default_layout].name],
    ...Object.entries(schema.maps).map(([id, m]) => [id, m.name + " · " + id]),
  ];
  art.append(
    select(
      "棋盘布局",
      layoutOptions,
      draft.inherit_layout ? "" : draft.layout,
      (v) => {
        write("layout", v || record.default_layout);
        draft.inherit_layout = !v;
        draw();
      },
    ),
    select(
      "战场主题",
      schema.themes.map((t) => [t, t]),
      draft.theme,
      (v) => write("theme", v),
    ),
    select("光照", Object.entries(profiles), draft.profile, (v) =>
      write("profile", v),
    ),
    select(
      "天气",
      [["", "跟随主题"], ...schema.weather.map((k) => [k, weather[k]])],
      draft.weather,
      (v) => write("weather", v),
    ),
    input(
      "雾量（0–1，留空继承）",
      draft.fog ?? "",
      (v) => write("fog", v),
      true,
    ),
  );
  let version = 0;
  const image = node("img");
  image.className = "stage-art wide";
  image.alt = "Godot 战场预览";
  image.hidden = true;
  const render = button("生成战场实景", async () => {
    render.disabled = true;
    render.textContent = "渲染中…";
    const token = version,
      settings = JSON.stringify(draft);
    try {
      const src = await renderArt();
      if (src && token === version && settings === JSON.stringify(draft)) {
        image.src = src;
        image.hidden = false;
      }
    } finally {
      render.disabled = false;
      render.textContent = "生成战场实景";
    }
  });
  art.append(render, image);
  const fieldset = section("波次与敌人");
  const scopes = [["local", "仅修改当前关卡"]];
  if (!record.overridden) scopes.push(["shared", "修改所有继承此模板的关卡"]);
  if (record.overridden) scopes.push(["inherit", "恢复继承共享模板"]);
  const scope = select("波次修改范围", scopes, draft.scope, (v) => {
    const original =
      draft.scope === "local" ? record.value.template : record.base;
    if (
      JSON.stringify(draft.template) !== JSON.stringify(original) &&
      !confirm("切换范围将重新载入波次，继续吗？")
    ) {
      scope.querySelector("select").value = draft.scope;
      return;
    }
    draft.scope = v;
    draft.template = clone(v === "local" ? record.value.template : record.base);
    wi = 0;
    ei = 0;
    changed();
    draw();
  });
  fieldset.append(scope);
  const info = node("p");
  info.className = "wide meta";
  fieldset.append(info);
  const panel = node("div");
  panel.className = "wide stage-panel";
  fieldset.append(panel);
  function draw() {
    ++version;
    image.hidden = true;
    const t = draft.template;
    panel.replaceChildren();
    panel.inert = draft.scope === "inherit";
    info.textContent =
      draft.scope === "shared"
        ? "共同使用此模板：" + record.shared.join("、")
        : draft.scope === "inherit"
          ? "保存后将移除本关覆盖，跟随共享模板。"
          : record.overridden
            ? "当前使用本关专属模板。"
            : "当前继承共享模板；编辑波次会为本关创建覆盖。";
    const values = node("div");
    values.className = "stage-fields";
    values.append(
      input("关卡说明", t.desc, (v) => {
        t.desc = v;
        changed();
      }),
      input(
        "强度倍率",
        t.scale,
        (v) => {
          t.scale = v;
          changed();
        },
        true,
      ),
    );
    if ("seconds" in t)
      values.append(
        input(
          "波次时限（秒）",
          t.seconds,
          (v) => {
            t.seconds = v;
            changed();
          },
          true,
        ),
      );
    panel.append(values);
    const waveBar = node("div");
    waveBar.className = "stage-actions";
    wi = Math.min(wi, t.waves.length - 1);
    const wave = t.waves[wi],
      enemies = wave.enemies;
    ei = Math.min(ei, enemies.length - 1);
    waveBar.append(
      select(
        "当前波次",
        t.waves.map((_, i) => [i, "第 " + (i + 1) + " 波"]),
        wi,
        (v) => {
          wi = Number(v);
          ei = 0;
          draw();
        },
      ),
    );
    const add = button("添加波次", () => {
      const e = clone(enemies[0]);
      delete e.boss;
      t.waves.push({ enemies: [e] });
      wi = t.waves.length - 1;
      ei = 0;
      changed();
      draw();
    });
    const remove = button("移除本波", () => {
      t.waves.splice(wi, 1);
      wi = Math.min(wi, t.waves.length - 1);
      ei = 0;
      changed();
      draw();
    });
    remove.disabled = t.waves.length <= 1;
    waveBar.append(add, remove);
    panel.append(waveBar);
    const grid = node("div");
    grid.className = "stage-grid";
    const map = schema.maps[draft.layout];
    grid.style.setProperty("--cols", map.width);
    function move(i, x, y) {
      if (
        !allowed(x, y, enemies[i].class_id) ||
        enemies.some((e, n) => n !== i && e.cell[0] === x && e.cell[1] === y)
      )
        return;
      enemies[i].cell = [x, y];
      ei = i;
      changed();
      draw();
    }
    function allowed(x, y, role = enemies[ei]?.class_id) {
      const terrain = map.terrain?.[y]?.[x] ?? ".";
      return (
        map.deployment[y][x] === "2" &&
        terrain !== "#" &&
        (terrain !== "F" || ["mage", "archer"].includes(role))
      );
    }
    let next;
    for (let y = 0; y < map.height; y++)
      for (let x = 0; x < map.width; x++) {
        const idx = enemies.findIndex(
            (e) => e.cell[0] === x && e.cell[1] === y,
          ),
          e = enemies[idx];
        if (!e && allowed(x, y, "warrior") && !next) next = [x, y];
        const cell = button(
          e
            ? e.boss
              ? "首"
              : classes[e.class_id][0]
            : (map.terrain?.[y]?.[x] ?? ".") === "#"
              ? "×"
              : (map.terrain?.[y]?.[x] ?? ".") === "F"
                ? "台"
                : "",
          () => {
            if (e) {
              ei = idx;
              draw();
            } else move(ei, x, y);
          },
        );
        cell.title = `(${x}, ${y})` + (e ? " " + classes[e.class_id] : "");
        cell.setAttribute("aria-label", cell.title);
        cell.dataset.cell = x + "," + y;
        cell.dataset.zone = map.deployment[y][x];
        cell.classList.toggle(
          "blocked",
          (map.terrain?.[y]?.[x] ?? ".") === "#",
        );
        cell.classList.toggle("selected", idx === ei);
        cell.draggable = !!e;
        cell.ondragstart = (ev) =>
          ev.dataTransfer.setData("text/plain", String(idx));
        cell.ondragover = (ev) => ev.preventDefault();
        cell.ondrop = (ev) => {
          ev.preventDefault();
          const raw = ev.dataTransfer.getData("text/plain");
          if (/^\d+$/.test(raw) && enemies[Number(raw)])
            move(Number(raw), x, y);
        };
        grid.append(cell);
      }
    panel.append(
      grid,
      node(
        "small",
        "选择或拖动敌人到敌方空格。蓝色为敌方部署区，× 为阻挡地形，高台只允许弓手和术士。",
      ),
    );
    const line = node("div");
    line.className = "stage-actions";
    const addEnemy = button("添加敌人", () => {
      enemies.push({ class_id: "warrior", cell: next, hp: 1, dmg: 1 });
      ei = enemies.length - 1;
      changed();
      draw();
    });
    addEnemy.disabled = enemies.length >= 5 || !next;
    const removeEnemy = button("移除敌人", () => {
      enemies.splice(ei, 1);
      changed();
      draw();
    });
    removeEnemy.disabled = enemies.length <= 1;
    line.append(
      select(
        "当前敌人",
        enemies.map((e, i) => [
          i,
          i + 1 + " · " + classes[e.class_id] + " (" + e.cell.join(", ") + ")",
        ]),
        ei,
        (v) => {
          ei = Number(v);
          draw();
        },
      ),
      addEnemy,
      removeEnemy,
    );
    panel.append(line);
    const e = enemies[ei],
      details = node("div");
    details.className = "stage-fields";
    details.append(
      select(
        "战斗职业",
        schema.classes.map((c) => [c, classes[c]]),
        e.class_id,
        (v) => {
          e.class_id = v;
          changed();
          draw();
        },
      ),
      input(
        "生命倍率",
        e.hp,
        (v) => {
          e.hp = v;
          changed();
        },
        true,
      ),
      input(
        "伤害倍率",
        e.dmg,
        (v) => {
          e.dmg = v;
          changed();
        },
        true,
      ),
    );
    if (t.duel)
      details.append(
        select(
          "首领",
          [
            ["no", "否"],
            ["yes", "是"],
          ],
          e.boss ? "yes" : "no",
          (v) => {
            if (v === "yes") e.boss = true;
            else delete e.boss;
            changed();
            draw();
          },
        ),
      );
    panel.append(details);
  }
  draw();
  if (record.landmark) {
    const l = section("舆图地标"),
      [x, y, w, h] = record.landmark.rect,
      cut = node("div");
    cut.className = "landmark";
    cut.style.backgroundImage = `url("/icon-image/${encodeURIComponent(record.landmark.key)}")`;
    cut.style.width = w + "px";
    cut.style.height = h + "px";
    cut.style.backgroundPosition = `-${x}px -${y}px`;
    l.append(
      cut,
      node("small", record.landmark.name + " · " + record.landmark.key),
    );
  }
}
