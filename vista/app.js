"use strict";

const state = {
  queries: [],
  selectedIndex: -1,
  connected: false,
};

const elements = {
  statusDot: document.querySelector("#statusDot"),
  connectionStatus: document.querySelector("#connectionStatus"),
  connectForm: document.querySelector("#connectForm"),
  connectButton: document.querySelector("#connectButton"),
  queryTabs: document.querySelector("#queryTabs"),
  queryCount: document.querySelector("#queryCount"),
  queryTitle: document.querySelector("#queryTitle"),
  sqlText: document.querySelector("#sqlText"),
  runButton: document.querySelector("#runButton"),
  resultArea: document.querySelector("#resultArea"),
  toast: document.querySelector("#toast"),
};

let toastTimeout;

async function requestJson(path, options = {}) {
  const response = await fetch(path, {
    cache: "no-store",
    ...options,
  });
  const payload = await response.json();
  if (!response.ok) {
    throw new Error(payload.error || `Error HTTP ${response.status}`);
  }
  return payload;
}

function setConnectionStatus(connected, message) {
  state.connected = connected;
  elements.statusDot.className = `status-dot ${connected ? "online" : "offline"}`;
  elements.connectionStatus.textContent = message;
  elements.runButton.disabled = !connected || state.selectedIndex < 0;
}

function showToast(message, isError = false) {
  window.clearTimeout(toastTimeout);
  elements.toast.textContent = message;
  elements.toast.className = `toast visible${isError ? " error" : ""}`;
  toastTimeout = window.setTimeout(() => {
    elements.toast.className = "toast";
  }, 3600);
}

function renderQueryTabs() {
  elements.queryTabs.replaceChildren();
  elements.queryCount.textContent = `${state.queries.length} consultas`;
  for (const query of state.queries) {
    const tab = document.createElement("button");
    tab.type = "button";
    tab.className = "query-tab";
    tab.id = `query-tab-${query.index}`;
    tab.role = "tab";
    tab.textContent = query.title;
    tab.addEventListener("click", () => selectQuery(query.index));
    elements.queryTabs.append(tab);
  }
  if (state.queries.length > 0) {
    selectQuery(0);
  }
}

function selectQuery(index) {
  const query = state.queries.find((item) => item.index === index);
  if (!query) return;
  state.selectedIndex = index;
  for (const tab of elements.queryTabs.querySelectorAll(".query-tab")) {
    const active = tab.id === `query-tab-${index}`;
    tab.classList.toggle("active", active);
    tab.setAttribute("aria-selected", String(active));
    tab.tabIndex = active ? 0 : -1;
  }
  elements.queryTitle.textContent = query.title;
  elements.sqlText.textContent = query.sql;
  elements.runButton.disabled = !state.connected;
  elements.resultArea.replaceChildren(createEmptyState(
    "Resultados de la consulta",
    "Ejecuta esta consulta para ver sus datos."
  ));
}

function createEmptyState(title, message) {
  const box = document.createElement("div");
  box.className = "empty-state";
  const icon = document.createElement("span");
  icon.className = "empty-icon";
  icon.setAttribute("aria-hidden", "true");
  icon.textContent = "⌕";
  const heading = document.createElement("strong");
  heading.textContent = title;
  const description = document.createElement("span");
  description.textContent = message;
  box.append(icon, heading, description);
  return box;
}

function renderResults(results) {
  elements.resultArea.replaceChildren();
  if (results.length === 0) {
    elements.resultArea.append(createEmptyState("Sin filas", "La consulta no devolvió resultados."));
    return;
  }

  for (const result of results) {
    const container = document.createElement("section");
    container.className = "result-section";
    const tableWrap = document.createElement("div");
    tableWrap.className = "result-scroll";
    const table = document.createElement("table");
    const thead = document.createElement("thead");
    const headerRow = document.createElement("tr");
    for (const column of result.columns) {
      const th = document.createElement("th");
      th.scope = "col";
      th.textContent = column;
      headerRow.append(th);
    }
    thead.append(headerRow);
    const tbody = document.createElement("tbody");
    for (const row of result.rows) {
      const tr = document.createElement("tr");
      for (const value of row) {
        const td = document.createElement("td");
        td.textContent = value === null ? "—" : String(value);
        tr.append(td);
      }
      tbody.append(tr);
    }
    table.append(thead, tbody);
    tableWrap.append(table);
    const count = document.createElement("p");
    count.className = "row-count";
    count.textContent = `${result.rows.length.toLocaleString("es")} filas`
      + (result.truncated ? " (se muestran las primeras 2,000)" : "");
    container.append(tableWrap, count);
    elements.resultArea.append(container);
  }
}

elements.connectForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = new FormData(elements.connectForm);
  elements.connectButton.disabled = true;
  elements.connectButton.textContent = "Conectando…";
  setConnectionStatus(false, "Conectando…");
  try {
    await requestJson("/api/connect", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams(form),
    });
    elements.connectForm.elements.password.value = "";
    setConnectionStatus(true, `Conectado a ${elements.connectForm.elements.database.value}`);
    showToast("Conexión a MySQL establecida.");
  } catch (error) {
    setConnectionStatus(false, "Sin conexión");
    showToast(error.message, true);
  } finally {
    elements.connectButton.disabled = false;
    elements.connectButton.textContent = "Conectar";
  }
});

elements.runButton.addEventListener("click", async () => {
  if (!state.connected || state.selectedIndex < 0) return;
  elements.runButton.disabled = true;
  elements.runButton.textContent = "Consultando…";
  setConnectionStatus(true, "Ejecutando consulta…");
  try {
    const results = await requestJson("/api/queries/run", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams({ index: String(state.selectedIndex) }),
    });
    renderResults(results);
    setConnectionStatus(true, "Conectado");
  } catch (error) {
    elements.resultArea.replaceChildren();
    const message = document.createElement("div");
    message.className = "error-state";
    message.textContent = error.message;
    elements.resultArea.append(message);
    setConnectionStatus(true, "Error de consulta");
    showToast(error.message, true);
  } finally {
    elements.runButton.textContent = "▶ Ejecutar consulta";
    elements.runButton.disabled = !state.connected;
  }
});

async function start() {
  try {
    const config = await requestJson("/api/config");
    for (const [name, value] of Object.entries(config)) {
      const field = elements.connectForm.elements.namedItem(name);
      if (field && value) field.value = value;
    }
    const queries = await requestJson("/api/queries");
    state.queries = queries;
    renderQueryTabs();
    const status = await requestJson("/api/status");
    setConnectionStatus(status.connected, status.connected ? "Conectado" : "Sin conexión");
  } catch (error) {
    setConnectionStatus(false, "Error del servidor");
    elements.queryTitle.textContent = "No se pudo iniciar la interfaz";
    showToast(error.message, true);
  }
}

start();
