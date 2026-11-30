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
  dashboardUpdated: document.querySelector("#dashboardUpdated"),
  reportForm: document.querySelector("#reportForm"),
  reportButton: document.querySelector("#reportButton"),
  reportResult: document.querySelector("#reportResult"),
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
  if (elements.reportButton) elements.reportButton.disabled = !connected;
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

const chartColors = ["#1769aa", "#35a7a0", "#e5a84b", "#7a64ad", "#d65d75", "#5b8e4f", "#6e8291", "#b56b32", "#4d78b8", "#ba4e9d"];

function prepareCanvas(canvas) {
  const width = canvas.parentElement.clientWidth - 28;
  const height = Number(canvas.getAttribute("height") || 220);
  const ratio = window.devicePixelRatio || 1;
  canvas.width = width * ratio;
  canvas.height = height * ratio;
  canvas.style.width = `${width}px`;
  canvas.style.height = `${height}px`;
  const context = canvas.getContext("2d");
  context.setTransform(ratio, 0, 0, ratio, 0, 0);
  return { context, width, height };
}

function renderLegend(containerId, labels, values) {
  const container = document.querySelector(`#${containerId}`);
  if (!container) return;
  container.replaceChildren();
  const total = values.reduce((sum, value) => sum + value, 0);
  labels.forEach((label, index) => {
    const item = document.createElement("span");
    const dot = document.createElement("i");
    dot.className = "legend-dot";
    dot.style.background = chartColors[index % chartColors.length];
    const percentage = total > 0 ? Math.round((values[index] / total) * 100) : 0;
    item.append(dot, document.createTextNode(`${label}: ${values[index]} (${percentage}%)`));
    container.append(item);
  });
}

function drawBarChart(canvasId, legendId, items, horizontal = false) {
  const canvas = document.querySelector(`#${canvasId}`);
  if (!canvas) return;
  const { context, width, height } = prepareCanvas(canvas);
  context.clearRect(0, 0, width, height);
  const labels = items.map((item) => String(item.label));
  const values = items.map((item) => Number(item.value || 0));
  renderLegend(legendId, labels, values);
  if (!items.length) {
    context.fillStyle = "#718498";
    context.font = "12px Segoe UI";
    context.fillText("Sin datos", 12, height / 2);
    return;
  }
  const pad = { left: 42, right: 12, top: 12, bottom: 44 };
  const max = Math.max(...values, 1);
  const chartWidth = width - pad.left - pad.right;
  const chartHeight = height - pad.top - pad.bottom;
  context.strokeStyle = "#e2e8ef";
  context.lineWidth = 1;
  context.font = "10px Segoe UI";
  context.fillStyle = "#687d8f";
  for (let step = 0; step <= 4; step++) {
    const y = pad.top + chartHeight - (chartHeight * step / 4);
    context.beginPath(); context.moveTo(pad.left, y); context.lineTo(width - pad.right, y); context.stroke();
    context.fillText(String(Math.round(max * step / 4)), 6, y + 3);
  }
  const slot = chartWidth / values.length;
  values.forEach((value, index) => {
    const barWidth = Math.max(slot * 0.58, 8);
    const barHeight = chartHeight * value / max;
    const x = pad.left + slot * index + (slot - barWidth) / 2;
    const y = pad.top + chartHeight - barHeight;
    context.fillStyle = chartColors[index % chartColors.length];
    context.fillRect(x, y, barWidth, barHeight);
    context.fillStyle = "#263f53";
    context.font = "bold 10px Segoe UI";
    context.textAlign = "center";
    context.fillText(String(value), x + barWidth / 2, Math.max(y - 5, 10));
    context.fillStyle = "#64798b";
    context.font = "9px Segoe UI";
    const label = labels[index].length > 13 ? `${labels[index].slice(0, 12)}…` : labels[index];
    context.fillText(label, x + barWidth / 2, height - 16);
  });
  context.textAlign = "start";
}

function drawPieChart(canvasId, legendId, items) {
  const canvas = document.querySelector(`#${canvasId}`);
  if (!canvas) return;
  const { context, width, height } = prepareCanvas(canvas);
  context.clearRect(0, 0, width, height);
  const labels = items.map((item) => String(item.label));
  const values = items.map((item) => Number(item.value || 0));
  renderLegend(legendId, labels, values);
  const total = values.reduce((sum, value) => sum + value, 0);
  if (!total) {
    context.fillStyle = "#718498";
    context.font = "12px Segoe UI";
    context.fillText("Sin datos", width / 2 - 22, height / 2);
    return;
  }
  const centerX = width / 2;
  const centerY = height / 2 - 2;
  const radius = Math.min(width, height) * 0.34;
  let start = -Math.PI / 2;
  values.forEach((value, index) => {
    const angle = value / total * Math.PI * 2;
    context.beginPath();
    context.moveTo(centerX, centerY);
    context.arc(centerX, centerY, radius, start, start + angle);
    context.closePath();
    context.fillStyle = chartColors[index % chartColors.length];
    context.fill();
    if (angle > 0.18) {
      const middle = start + angle / 2;
      context.fillStyle = "#fff";
      context.font = "bold 10px Segoe UI";
      context.textAlign = "center";
      context.fillText(`${Math.round(value / total * 100)}%`, centerX + Math.cos(middle) * radius * 0.62, centerY + Math.sin(middle) * radius * 0.62 + 3);
    }
    start += angle;
  });
  context.textAlign = "start";
}

function drawLineChart(canvasId, legendId, items) {
  const canvas = document.querySelector(`#${canvasId}`);
  if (!canvas) return;
  const { context, width, height } = prepareCanvas(canvas);
  context.clearRect(0, 0, width, height);
  const labels = items.map((item) => String(item.label));
  const values = items.map((item) => Number(item.value || 0));
  renderLegend(legendId, labels, values);
  if (!items.length) {
    context.fillStyle = "#718498";
    context.font = "12px Segoe UI";
    context.fillText("Sin datos", 12, height / 2);
    return;
  }
  const pad = { left: 42, right: 16, top: 18, bottom: 38 };
  const max = Math.max(...values, 1);
  const chartWidth = width - pad.left - pad.right;
  const chartHeight = height - pad.top - pad.bottom;
  context.strokeStyle = "#e2e8ef";
  context.fillStyle = "#687d8f";
  context.font = "10px Segoe UI";
  for (let step = 0; step <= 4; step++) {
    const y = pad.top + chartHeight - chartHeight * step / 4;
    context.beginPath(); context.moveTo(pad.left, y); context.lineTo(width - pad.right, y); context.stroke();
    context.fillText(String(Math.round(max * step / 4)), 6, y + 3);
  }
  context.beginPath();
  values.forEach((value, index) => {
    const x = pad.left + (values.length === 1 ? chartWidth / 2 : chartWidth * index / (values.length - 1));
    const y = pad.top + chartHeight - chartHeight * value / max;
    if (index === 0) context.moveTo(x, y); else context.lineTo(x, y);
  });
  context.strokeStyle = "#1769aa";
  context.lineWidth = 3;
  context.stroke();
  values.forEach((value, index) => {
    const x = pad.left + (values.length === 1 ? chartWidth / 2 : chartWidth * index / (values.length - 1));
    const y = pad.top + chartHeight - chartHeight * value / max;
    context.beginPath(); context.arc(x, y, 4, 0, Math.PI * 2); context.fillStyle = "#e5a84b"; context.fill();
    context.fillStyle = "#263f53"; context.font = "bold 9px Segoe UI"; context.textAlign = "center"; context.fillText(String(value), x, y - 8);
    context.fillStyle = "#64798b"; context.font = "9px Segoe UI";
    context.fillText(labels[index], x, height - 14);
  });
  context.textAlign = "start";
}

async function refreshDashboard() {
  if (!state.connected) return;
  try {
    const data = await requestJson("/api/dashboard", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams(),
    });
    drawPieChart("chartWarehouses", "legendWarehouses", data.warehouses);
    drawPieChart("chartMovements", "legendMovements", data.movements);
    drawBarChart("chartStates", "legendStates", data.states);
    drawBarChart("chartTopProducts", "legendTopProducts", data.top_products);
    drawLineChart("chartMonthly", "legendMonthly", data.monthly);
    elements.dashboardUpdated.textContent = `Actualizado ${new Date().toLocaleTimeString("es")}`;
  } catch (error) {
    elements.dashboardUpdated.textContent = "No se pudo actualizar";
    showToast(error.message, true);
  }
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

function renderReport(payload) {
  elements.reportResult.replaceChildren();
  if (!payload.rows || payload.rows.length === 0) {
    elements.reportResult.append(createEmptyState("Reporte sin filas", "No existen registros para los criterios seleccionados."));
    return;
  }
  const columns = Object.keys(payload.rows[0]);
  const tableWrap = document.createElement("div");
  tableWrap.className = "result-scroll";
  const table = document.createElement("table");
  const thead = document.createElement("thead");
  const headerRow = document.createElement("tr");
  columns.forEach((column) => {
    const th = document.createElement("th");
    th.textContent = column;
    headerRow.append(th);
  });
  thead.append(headerRow);
  const tbody = document.createElement("tbody");
  payload.rows.forEach((row) => {
    const tr = document.createElement("tr");
    columns.forEach((column) => {
      const td = document.createElement("td");
      td.textContent = row[column] === null ? "—" : String(row[column]);
      tr.append(td);
    });
    tbody.append(tr);
  });
  table.append(thead, tbody);
  tableWrap.append(table);
  const count = document.createElement("p");
  count.className = "row-count";
  count.textContent = `${payload.rows.length.toLocaleString("es")} registros`;
  elements.reportResult.append(tableWrap, count);
}

elements.reportForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  if (!state.connected) {
    showToast("Conéctate antes de generar reportes.", true);
    return;
  }
  elements.reportButton.disabled = true;
  elements.reportButton.textContent = "Generando…";
  try {
    const data = await requestJson("/api/reports", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams(new FormData(elements.reportForm)),
    });
    renderReport(data);
  } catch (error) {
    elements.reportResult.replaceChildren();
    const message = document.createElement("div");
    message.className = "error-state";
    message.textContent = error.message;
    elements.reportResult.append(message);
  } finally {
    elements.reportButton.textContent = "Generar reporte";
    elements.reportButton.disabled = !state.connected;
  }
});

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
    elements.reportButton.disabled = false;
    await refreshDashboard();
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
      if (field && typeof value === "string" && value) field.value = value;
    }
    const fromField = elements.reportForm.elements.namedItem("from");
    const toField = elements.reportForm.elements.namedItem("to");
    if (fromField && !fromField.value) fromField.value = "2026-08-31";
    if (toField && !toField.value) toField.value = "2026-11-30";

    const queries = await requestJson("/api/queries");
    state.queries = queries;
    renderQueryTabs();
    const status = await requestJson("/api/status");
    const statusText = status.connected
      ? `Conectado a ${status.database || "MySQL"}`
      : "Sin conexión";
    setConnectionStatus(status.connected, statusText);
    if (status.connected) {
      await refreshDashboard();
    }
  } catch (error) {
    setConnectionStatus(false, "Error del servidor");
    elements.queryTitle.textContent = "No se pudo iniciar la interfaz";
    showToast(error.message, true);
  }
}

start();
window.setInterval(refreshDashboard, 60_000);
window.addEventListener("resize", () => {
  window.clearTimeout(window.__wmsResizeTimer);
  window.__wmsResizeTimer = window.setTimeout(refreshDashboard, 250);
});
