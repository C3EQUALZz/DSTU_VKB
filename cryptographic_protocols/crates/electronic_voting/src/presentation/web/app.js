"use strict";

const byId = (id) => document.getElementById(id);
const panels = Array.from(document.querySelectorAll(".panel"));
const stages = Array.from(document.querySelectorAll("[data-panel]"));
const labels = { registered: "Зарегистрирован", authenticated: "Аутентификация пройдена", voted: "Бюллетень принят" };
const demoChoices = { 1: "for", 2: "against", 3: "abstain" };
const demoMasks = { 1: 5, 2: 7, 3: 11 };

let state = { phase: "setup" };
let selected = null;
let proof = null;
let receipt = null;
let busy = false;
let stopped = false;

async function request(action, fields = {}) {
  const response = await fetch("/api", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ action, ...fields }),
  });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error);
  return data;
}

function message(id, text = "") {
  const node = byId(id);
  node.textContent = text;
  node.hidden = !text;
}

async function run(action) {
  if (busy || stopped) return;
  busy = true;
  byId("error").hidden = true;
  byId("notice").hidden = true;
  document.querySelector("main").setAttribute("aria-busy", "true");
  try {
    await action();
  } catch (error) {
    const text = error instanceof TypeError
      ? "Связь с программой прервана. Проверьте, что её окно открыто."
      : error.message;
    message("error", text);
  } finally {
    busy = false;
    document.querySelector("main").removeAttribute("aria-busy");
  }
}

function showPanel(id) {
  for (const panel of panels) panel.hidden = panel.id !== id;
  for (const stage of stages) {
    if (stage.dataset.panel === id) stage.setAttribute("aria-current", "step");
    else stage.removeAttribute("aria-current");
  }
}

function element(tag, text) {
  const node = document.createElement(tag);
  node.textContent = text;
  return node;
}

function writeValues(id, pairs) {
  byId(id).replaceChildren(...pairs.flatMap(([label, value]) => [
    element("dt", label),
    element("dd", value),
  ]));
}

function setState(next) {
  state = next;
  const prepared = Boolean(state.voters);
  const published = Boolean(state.publication);
  stages.find((button) => button.dataset.panel === "voting").disabled = !prepared;
  stages.find((button) => button.dataset.panel === "tally").disabled = !prepared;
  byId("use-publication").disabled = !published;
  byId("tamper").disabled = !published;
  if (prepared) {
    if (selected === null) selectVoter(state.voters.find((voter) => voter.status !== "voted")?.id ?? state.voters[0].id);
    renderVoting();
    renderTally();
  }
}

function showElection(next) {
  selected = null;
  proof = null;
  receipt = null;
  byId("publication").value = "";
  byId("verification").hidden = true;
  setState(next);
  showPanel("voting");
}

function selectVoter(id) {
  if (id !== selected) {
    selected = id;
    receipt = null;
    proof = null;
    byId("vote-form").reset();
    byId("proof-block").open = false;
    byId("receipt-block").open = false;
    byId("mask-details").open = state.demo;
    if (state.demo) {
      document.querySelector('input[name="choice"][value="' + demoChoices[id] + '"]').checked = true;
      byId("mask").value = demoMasks[id];
    }
  }
  renderVoting();
}

function renderVoting() {
  const chosen = state.voters.find((voter) => voter.id === selected);
  const count = state.accepted + " из " + state.voters.length;
  byId("voting-summary").textContent = "Принято бюллетеней " + count + ".";
  writeValues("voting-key", [["Модуль m", state.key.m], ["Показатель e", state.key.e]]);
  byId("mask-bound").textContent = state.mask_max;
  byId("mask").max = state.mask_max;
  byId("to-tally").disabled = state.accepted === 0;
  byId("voters").replaceChildren(...state.voters.map((voter) => {
    const button = element("button", "");
    button.type = "button";
    button.setAttribute("aria-pressed", String(voter.id === selected));
    button.append(element("span", voter.name), element("small", labels[voter.status]));
    button.addEventListener("click", () => selectVoter(voter.id));
    const item = element("li", "");
    item.append(button);
    return item;
  }));
  byId("selected-name").textContent = chosen.name;
  byId("authenticate").disabled = state.phase !== "voting" || chosen.status === "voted";
  byId("authenticate").textContent = chosen.status === "authenticated" ? "Повторить аутентификацию" : "Пройти аутентификацию";
  byId("choice-fields").disabled = state.phase !== "voting" || chosen.status !== "authenticated";
  byId("proof-block").hidden = proof?.id !== selected;
  byId("receipt-block").hidden = receipt?.id !== selected;
}

function renderTally() {
  const publication = state.publication;
  byId("before-close").hidden = Boolean(publication);
  byId("published").hidden = !publication;
  byId("close-summary").textContent = "Принято бюллетеней: " + state.accepted + " из " + state.voters.length + ". После публикации приём голосов завершится.";
  byId("close-voting").disabled = state.accepted === 0;
  if (!publication) return;
  const result = publication.result;
  byId("counts").replaceChildren(...[
    ["За", result.votes_for], ["Против", result.against], ["Воздержались", result.abstained],
  ].map(([label, count]) => {
    const box = element("div", "");
    box.className = "count";
    const progress = document.createElement("progress");
    progress.value = count;
    progress.max = state.accepted;
    progress.setAttribute("aria-label", label);
    box.append(element("strong", count), element("span", label), progress);
    return box;
  }));
  writeValues("tally-calculations", [
    ["Разложение Q", "2^" + result.votes_for + " × 3^" + result.against + " × " + result.control],
    ["Контрольное число R", result.control],
  ]);
  byId("ballots").replaceChildren(...publication.ballots.map((ballot) => {
    const row = element("tr", "");
    row.append(...[ballot.voter_id, ballot.name, ballot.f].map((value) => element("td", value)));
    return row;
  }));
}

function loadPublication(publication) {
  byId("publication").value = JSON.stringify(publication, null, 2);
  byId("verification").hidden = true;
}

async function verify() {
  let publication;
  try {
    publication = JSON.parse(byId("publication").value);
  } catch {
    throw new Error("Проверьте синтаксис JSON или откройте файл публикации заново.");
  }
  const report = await request("verify", { publication });
  const verdict = byId("verdict");
  verdict.textContent = report.valid ? "Опубликованный итог подтверждён" : "Опубликованный итог не подтверждён";
  verdict.className = report.valid ? "passed" : "failed";
  byId("checks").replaceChildren(...report.checks.map((check) => {
    const item = element("li", "");
    const result = element("strong", check.passed ? "✓" : "×");
    result.className = check.passed ? "passed" : "failed";
    result.setAttribute("aria-label", check.passed ? "Выполнено" : "Ошибка");
    item.append(result, element("span", check.label));
    return item;
  }));
  writeValues("verification-values", [
    ["Восстановленное Q", report.q],
    ["Шифрование Qᵉ mod m", report.encrypted_q],
    ["Произведение F mod m", report.f],
  ]);
  byId("verification").hidden = false;
}

for (const stage of stages) {
  stage.addEventListener("click", () => {
    message("error");
    message("notice");
    showPanel(stage.dataset.panel);
  });
}

byId("demo").addEventListener("click", () => run(async () => showElection(await request("demo"))));
byId("manual").addEventListener("change", (event) => {
  byId("manual-fields").disabled = !event.target.checked;
});
byId("setup-form").addEventListener("submit", (event) => {
  event.preventDefault();
  run(async () => {
    const names = byId("names").value.split(/\r?\n/).map((name) => name.trim()).filter(Boolean);
    const manual = byId("manual").checked ? {
      p: byId("prime-p").value,
      q: byId("prime-q").value,
      e: byId("exponent").value,
      mask_max: Number(byId("mask-max").value),
    } : null;
    showElection(await request("setup", { names, manual }));
  });
});
byId("authenticate").addEventListener("click", () => run(async () => {
  const id = selected;
  const data = await request("authenticate", { voter_id: id });
  if (id === selected) {
    proof = { id };
    const key = data.state.voters.find((voter) => voter.id === id).key;
    writeValues("proof", [
      ["Модуль избирателя mᵢ", key.m], ["Показатель eᵢ", key.e],
      ["Одноразовый вызов s", data.proof.s],
      ["Ответ g = sᵈⁱ mod mᵢ", data.proof.g],
      ["Проверка gᵉⁱ mod mᵢ", data.proof.s_recovered],
    ]);
    byId("proof-block").open = true;
    message("notice", "Ответ совпал с вызовом Центра. Теперь можно голосовать.");
  }
  setState(data.state);
}));
byId("vote-form").addEventListener("submit", (event) => {
  event.preventDefault();
  run(async () => {
    const id = selected;
    const choice = new FormData(event.currentTarget).get("choice");
    const mask = byId("mask").value;
    const data = await request("cast", { voter_id: id, choice, mask: mask ? Number(mask) : null });
    if (id === selected) {
      receipt = { id };
      writeValues("receipt", [
        ["Код выбора bᵢ", data.receipt.b], ["Множитель qᵢ", data.receipt.q],
        ["tᵢ = bᵢ × qᵢ", data.receipt.t], ["fᵢ = tᵢᵉ mod m", data.receipt.f],
      ]);
      byId("receipt-block").open = true;
    }
    setState(data.state);
    message("notice", "Центр принял зашифрованный бюллетень.");
  });
});
byId("to-tally").addEventListener("click", () => showPanel("tally"));
byId("close-voting").addEventListener("click", () => run(async () => {
  setState(await request("close"));
  const report = await request("verify", { publication: state.publication });
  const result = state.publication.result;
  writeValues("tally-calculations", [
    ["Произведение F mod m", report.f],
    ["Q = Fᵈ mod m", report.q],
    ["Разложение Q", "2^" + result.votes_for + " × 3^" + result.against + " × " + result.control],
    ["Контрольное число R", result.control],
  ]);
}));
byId("to-verify").addEventListener("click", () => run(async () => {
  loadPublication(state.publication);
  showPanel("verify");
  await verify();
}));
byId("download").addEventListener("click", () => {
  const file = new Blob([JSON.stringify(state.publication, null, 2) + "\n"], { type: "application/json" });
  const url = URL.createObjectURL(file);
  const link = document.createElement("a");
  link.href = url;
  link.download = "voting-publication.json";
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
});
byId("use-publication").addEventListener("click", () => loadPublication(state.publication));
byId("tamper").addEventListener("click", () => run(async () => {
  const copy = JSON.parse(JSON.stringify(state.publication));
  if (copy.result.votes_for > 0) {
    copy.result.votes_for -= 1;
    copy.result.against += 1;
  } else if (copy.result.against > 0) {
    copy.result.against -= 1;
    copy.result.votes_for += 1;
  } else {
    copy.result.abstained -= 1;
    copy.result.votes_for += 1;
  }
  loadPublication(copy);
  await verify();
}));
byId("publication").addEventListener("input", () => {
  byId("verification").hidden = true;
  message("error");
});
byId("import").addEventListener("change", (event) => {
  const file = event.target.files[0];
  if (!file) return;
  run(async () => {
    try {
      if (file.size > 120 * 1024) throw new Error("Размер файла должен быть не больше 120 КиБ.");
      byId("publication").value = await file.text();
      byId("verification").hidden = true;
      await verify();
    } finally {
      event.target.value = "";
    }
  });
});
byId("verify-form").addEventListener("submit", (event) => {
  event.preventDefault();
  run(async () => {
    byId("verification").hidden = true;
    await verify();
  });
});
byId("shutdown").addEventListener("click", () => run(async () => {
  await request("shutdown");
  stopped = true;
  for (const panel of panels) panel.hidden = true;
  for (const stage of stages) stage.disabled = true;
  byId("shutdown").disabled = true;
  message("notice", "Программа завершила работу. Эту вкладку можно закрыть.");
}));

run(async () => {
  setState(await request("state"));
  if (state.phase === "voting") showPanel("voting");
  if (state.phase === "closed") showPanel("tally");
});
