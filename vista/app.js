"use strict";

const state = {
  user: null,
  queries: [],
  selectedIndex: -1,
  connected: false,
  hasExplorerResults: false,
  lastReportSubmitted: false,
  adminEntity: "productos",
  adminRows: [],
  catalogs: null,
  modalContext: null,
};

const elements = {
  statusDot: document.querySelector("#statusDot"),
  connectionStatus: document.querySelector("#connectionStatus"),
  userSessionBar: document.querySelector("#userSessionBar"),
  userDisplayName: document.querySelector("#userDisplayName"),
  userRoleBadge: document.querySelector("#userRoleBadge"),
  logoutButton: document.querySelector("#logoutButton"),
  loginView: document.querySelector("#loginView"),
  loginForm: document.querySelector("#loginForm"),
  loginButton: document.querySelector("#loginButton"),
  loginError: document.querySelector("#loginError"),
  appWorkspace: document.querySelector("#appWorkspace"),
  modeBadge: document.querySelector("#modeBadge"),
  connectionCard: document.querySelector("#connectionCard"),
  connectForm: document.querySelector("#connectForm"),
  connectButton: document.querySelector("#connectButton"),
  adminSection: document.querySelector("#adminSection"),
  adminTabs: document.querySelector("#adminTabs"),
  adminCrudPanel: document.querySelector("#adminCrudPanel"),
  adminOpsPanel: document.querySelector("#adminOpsPanel"),
  adminSearch: document.querySelector("#adminSearch"),
  adminNewBtn: document.querySelector("#adminNewBtn"),
  adminTableArea: document.querySelector("#adminTableArea"),
  movementForm: document.querySelector("#movementForm"),
  paymentForm: document.querySelector("#paymentForm"),
  adminModal: document.querySelector("#adminModal"),
  adminModalForm: document.querySelector("#adminModalForm"),
  modalTitle: document.querySelector("#modalTitle"),
  modalFields: document.querySelector("#modalFields"),
  modalError: document.querySelector("#modalError"),
  modalCloseX: document.querySelector("#modalCloseX"),
  modalCancelBtn: document.querySelector("#modalCancelBtn"),
  modalSaveBtn: document.querySelector("#modalSaveBtn"),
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
    credentials: "same-origin",
    ...options,
  });
  const payload = await response.json();
  if (!response.ok) {
    throw new Error(payload.error || `Error HTTP ${response.status}`);
  }
  return payload;
}

async function postJson(path, body, method = "POST") {
  return requestJson(path, {
    method,
    headers: { "Content-Type": "application/json; charset=utf-8" },
    body: JSON.stringify(body),
  });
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
  }, 3800);
}

function applySessionUI(user) {
  state.user = user;
  const loggedIn = Boolean(user);
  elements.loginView.hidden = loggedIn;
  elements.appWorkspace.hidden = !loggedIn;
  elements.userSessionBar.hidden = !loggedIn;

  if (!loggedIn) {
    elements.adminSection.hidden = true;
    elements.connectionCard.hidden = true;
    setConnectionStatus(false, "Inicia sesión");
    return;
  }

  const isAdmin = user.rol === "ADMIN";
  elements.userDisplayName.textContent = `${user.nombre_completo} (${user.username})`;
  elements.userRoleBadge.textContent = isAdmin ? "Administrador" : "Usuario · Solo lectura";
  elements.userRoleBadge.className = `role-badge ${isAdmin ? "role-admin" : "role-user"}`;

  elements.modeBadge.className = `read-only-badge ${isAdmin ? "mode-admin" : ""}`;
  elements.modeBadge.replaceChildren();
  const dot = document.createElement("span");
  dot.setAttribute("aria-hidden", "true");
  dot.textContent = "●";
  elements.modeBadge.append(
    dot,
    document.createTextNode(
      isAdmin ? " Modo Administrador · Lectura y escritura" : " Modo Solo lectura · Consultas SELECT"
    )
  );

  elements.connectionCard.hidden = !isAdmin;
  elements.adminSection.hidden = !isAdmin;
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
  state.hasExplorerResults = false;
  for (const tab of elements.queryTabs.querySelectorAll(".query-tab")) {
    const active = tab.id === `query-tab-${index}`;
    tab.classList.toggle("active", active);
    tab.setAttribute("aria-selected", String(active));
    tab.tabIndex = active ? 0 : -1;
  }
  elements.queryTitle.textContent = query.title;
  elements.sqlText.textContent = query.sql;
  elements.runButton.disabled = !state.connected;
  elements.resultArea.replaceChildren(
    createEmptyState("Resultados de la consulta", "Ejecuta esta consulta para ver sus datos.")
  );
}

const chartColors = ["#1769aa", "#35a7a0", "#e5a84b", "#7a64ad", "#d65d75", "#5b8e4f", "#6e8291", "#b56b32", "#4d78b8", "#ba4e9d"];

function prepareCanvas(canvas) {
  const width = Math.max((canvas.parentElement.clientWidth || 320) - 28, 200);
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

function drawBarChart(canvasId, legendId, items) {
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
  if (!state.user || !state.connected) return;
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

async function runSelectedExplorerQuery() {
  if (!state.user || !state.connected || state.selectedIndex < 0) return;
  elements.runButton.disabled = true;
  elements.runButton.textContent = "Consultando…";
  try {
    const results = await requestJson("/api/queries/run", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams({ index: String(state.selectedIndex) }),
    });
    state.hasExplorerResults = true;
    renderResults(results);
    setConnectionStatus(true, `Conectado`);
  } catch (error) {
    elements.resultArea.replaceChildren();
    const message = document.createElement("div");
    message.className = "error-state";
    message.textContent = error.message;
    elements.resultArea.append(message);
    showToast(error.message, true);
  } finally {
    elements.runButton.textContent = "▶ Ejecutar consulta";
    elements.runButton.disabled = !state.connected;
  }
}

async function runActiveReport() {
  if (!state.user || !state.connected) return;
  elements.reportButton.disabled = true;
  elements.reportButton.textContent = "Generando…";
  try {
    const data = await requestJson("/api/reports", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8" },
      body: new URLSearchParams(new FormData(elements.reportForm)),
    });
    state.lastReportSubmitted = true;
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
}

// ------------------------------------------------------------------
// MÓDULO DE ADMINISTRACIÓN RBAC (SOLO ADMIN)
// ------------------------------------------------------------------
const ADMIN_ENTITIES = {
  productos: {
    label: "Producto",
    endpoint: "/api/admin/productos",
    idKeys: ["id_producto"],
    columns: [
      { key: "id_producto", label: "ID" },
      { key: "sku", label: "SKU" },
      { key: "nombre", label: "Producto" },
      { key: "categoria", label: "Categoría" },
      { key: "precio_unitario", label: "Precio" },
      { key: "unidad_medida", label: "Unidad" },
      { key: "activo", label: "Estado", type: "bool" },
    ],
    fields: (isEdit) => [
      { name: "sku", label: "SKU", type: "text", required: true, maxLength: 30 },
      { name: "nombre", label: "Nombre", type: "text", required: true, maxLength: 120 },
      { name: "precio_unitario", label: "Precio unitario", type: "number", step: "0.01", min: "0.01", required: true },
      {
        name: "unidad_medida",
        label: "Unidad de medida",
        type: "select",
        required: true,
        options: ["UNIDAD", "CAJA", "PAQUETE", "LITRO", "KILOGRAMO"].map((v) => ({ value: v, text: v })),
      },
      {
        name: "id_categoria",
        label: "Categoría",
        type: "select",
        required: true,
        options: (state.catalogs?.categorias || []).map((c) => ({ value: String(c.id_categoria), text: c.nombre })),
      },
      {
        name: "activo",
        label: "Estado",
        type: "select",
        options: [{ value: "1", text: "ACTIVO" }, { value: "0", text: "INACTIVO" }],
      },
      { name: "descripcion", label: "Descripción", type: "text", maxLength: 255, fullSpan: true },
    ],
  },
  "reglas-reorden": {
    label: "Regla de reorden",
    endpoint: "/api/admin/reglas-reorden",
    idKeys: ["id_almacen", "id_producto"],
    columns: [
      { key: "almacen", label: "Almacén" },
      { key: "sku", label: "SKU" },
      { key: "producto", label: "Producto" },
      { key: "stock_minimo", label: "Stock mín." },
      { key: "punto_reorden", label: "Punto reorden" },
      { key: "stock_maximo", label: "Stock máx." },
      { key: "stock_disponible", label: "Stock disp." },
      { key: "en_alerta", label: "Alerta", type: "alert" },
    ],
    fields: (isEdit) => [
      ...(isEdit
        ? []
        : [
            {
              name: "id_almacen",
              label: "Almacén",
              type: "select",
              required: true,
              options: (state.catalogs?.almacenes || []).map((a) => ({ value: String(a.id_almacen), text: a.nombre })),
            },
            {
              name: "id_producto",
              label: "Producto",
              type: "select",
              required: true,
              options: (state.catalogs?.productos || []).map((p) => ({ value: String(p.id_producto), text: `${p.sku} · ${p.nombre}` })),
            },
          ]),
      { name: "stock_minimo", label: "Stock mínimo", type: "number", min: "0", step: "1", required: true },
      { name: "punto_reorden", label: "Punto de reorden", type: "number", min: "0", step: "1", required: true },
      { name: "stock_maximo", label: "Stock máximo", type: "number", min: "0", step: "1", required: true },
    ],
  },
  lotes: {
    label: "Lote",
    endpoint: "/api/admin/lotes",
    idKeys: ["id_lote"],
    columns: [
      { key: "id_lote", label: "ID" },
      { key: "sku", label: "SKU" },
      { key: "producto", label: "Producto" },
      { key: "numero_lote", label: "Nro. Lote" },
      { key: "fecha_fabricacion", label: "Fabricación" },
      { key: "fecha_vencimiento", label: "Vencimiento" },
      { key: "estado_calidad", label: "Calidad" },
      { key: "activo", label: "Estado", type: "bool" },
    ],
    fields: (isEdit) => [
      ...(isEdit
        ? []
        : [
            {
              name: "id_producto",
              label: "Producto",
              type: "select",
              required: true,
              options: (state.catalogs?.productos || []).map((p) => ({ value: String(p.id_producto), text: `${p.sku} · ${p.nombre}` })),
            },
          ]),
      { name: "numero_lote", label: "Número de lote", type: "text", required: true, maxLength: 80 },
      { name: "fecha_fabricacion", label: "Fecha fabricación", type: "date" },
      { name: "fecha_vencimiento", label: "Fecha vencimiento", type: "date" },
      {
        name: "estado_calidad",
        label: "Estado de calidad",
        type: "select",
        required: true,
        options: ["PENDIENTE", "APROBADO", "RECHAZADO", "VENCIDO"].map((v) => ({ value: v, text: v })),
      },
      {
        name: "activo",
        label: "Estado",
        type: "select",
        options: [{ value: "1", text: "ACTIVO" }, { value: "0", text: "INACTIVO" }],
      },
    ],
  },
  proveedores: {
    label: "Proveedor",
    endpoint: "/api/admin/proveedores",
    idKeys: ["id_proveedor"],
    columns: [
      { key: "id_proveedor", label: "ID" },
      { key: "nombre", label: "Nombre" },
      { key: "nit", label: "NIT" },
      { key: "telefono", label: "Teléfono" },
      { key: "correo", label: "Correo" },
      { key: "activo", label: "Estado", type: "bool" },
    ],
    fields: () => [
      { name: "nombre", label: "Nombre", type: "text", required: true, maxLength: 100 },
      { name: "nit", label: "NIT", type: "text", required: true, maxLength: 20 },
      { name: "telefono", label: "Teléfono", type: "text", required: true, maxLength: 25 },
      { name: "correo", label: "Correo", type: "email", maxLength: 120 },
      { name: "direccion", label: "Dirección", type: "text", required: true, maxLength: 200, fullSpan: true },
      {
        name: "activo",
        label: "Estado",
        type: "select",
        options: [{ value: "1", text: "ACTIVO" }, { value: "0", text: "INACTIVO" }],
      },
    ],
  },
  clientes: {
    label: "Cliente",
    endpoint: "/api/admin/clientes",
    idKeys: ["id_cliente"],
    columns: [
      { key: "id_cliente", label: "ID" },
      { key: "nombre", label: "Nombre" },
      { key: "nit", label: "NIT" },
      { key: "telefono", label: "Teléfono" },
      { key: "correo", label: "Correo" },
      { key: "activo", label: "Estado", type: "bool" },
    ],
    fields: () => [
      { name: "nombre", label: "Nombre", type: "text", required: true, maxLength: 100 },
      { name: "nit", label: "NIT", type: "text", required: true, maxLength: 20 },
      { name: "telefono", label: "Teléfono", type: "text", maxLength: 25 },
      { name: "correo", label: "Correo", type: "email", maxLength: 120 },
      { name: "direccion", label: "Dirección", type: "text", maxLength: 200, fullSpan: true },
      {
        name: "activo",
        label: "Estado",
        type: "select",
        options: [{ value: "1", text: "ACTIVO" }, { value: "0", text: "INACTIVO" }],
      },
    ],
  },
  transportistas: {
    label: "Transportista",
    endpoint: "/api/admin/transportistas",
    idKeys: ["id_transportista"],
    columns: [
      { key: "id_transportista", label: "ID" },
      { key: "nombre", label: "Nombre" },
      { key: "nit", label: "NIT" },
      { key: "telefono", label: "Teléfono" },
      { key: "activo", label: "Estado", type: "bool" },
    ],
    fields: () => [
      { name: "nombre", label: "Nombre", type: "text", required: true, maxLength: 100 },
      { name: "nit", label: "NIT", type: "text", required: true, maxLength: 20 },
      { name: "telefono", label: "Teléfono", type: "text", required: true, maxLength: 25 },
      {
        name: "activo",
        label: "Estado",
        type: "select",
        options: [{ value: "1", text: "ACTIVO" }, { value: "0", text: "INACTIVO" }],
      },
    ],
  },
};

function populateSelect(selectEl, items, getValue, getLabel, emptyLabel) {
  if (!selectEl) return;
  selectEl.replaceChildren();
  if (!items.length && emptyLabel) {
    const opt = document.createElement("option");
    opt.value = "";
    opt.textContent = emptyLabel;
    selectEl.append(opt);
    return;
  }
  for (const item of items) {
    const opt = document.createElement("option");
    opt.value = getValue(item);
    opt.textContent = getLabel(item);
    selectEl.append(opt);
  }
}

async function loadAdminCatalogs() {
  if (!state.user || state.user.rol !== "ADMIN") return;
  const catalogs = await requestJson("/api/admin/catalogos");
  state.catalogs = catalogs;

  populateSelect(
    elements.movementForm.elements.namedItem("id_empleado"),
    catalogs.empleados,
    (e) => String(e.id_empleado),
    (e) => `${e.nombre_completo} (${e.almacen})`
  );
  populateSelect(
    elements.movementForm.elements.namedItem("id_ubicacion"),
    catalogs.ubicaciones,
    (u) => String(u.id_ubicacion),
    (u) => `${u.etiqueta} [${u.almacen}]`
  );
  populateSelect(
    elements.movementForm.elements.namedItem("id_lote"),
    catalogs.lotes,
    (l) => String(l.id_lote),
    (l) => `${l.sku} · ${l.producto} (${l.numero_lote})`
  );
  populateSelect(
    elements.paymentForm.elements.namedItem("id_documento"),
    catalogs.documentos_pendientes,
    (d) => String(d.id_documento),
    (d) => `${d.numero_documento} · ${d.contraparte} (Saldo: ${d.saldo_pendiente})`,
    "Sin documentos pendientes"
  );
  populateSelect(
    elements.paymentForm.elements.namedItem("id_empleado"),
    catalogs.empleados,
    (e) => String(e.id_empleado),
    (e) => `${e.nombre_completo} (${e.almacen})`
  );
}

function renderAdminTable() {
  const cfg = ADMIN_ENTITIES[state.adminEntity];
  if (!cfg) return;
  const filter = elements.adminSearch.value.trim().toLowerCase();
  const filtered = filter
    ? state.adminRows.filter((row) =>
        Object.values(row).some((val) => val !== null && String(val).toLowerCase().includes(filter))
      )
    : state.adminRows;

  elements.adminTableArea.replaceChildren();
  if (!filtered.length) {
    elements.adminTableArea.append(
      createEmptyState("Sin coincidencias", "No hay registros que coincidan con el filtro.")
    );
    return;
  }

  const wrap = document.createElement("div");
  wrap.className = "result-scroll";
  const table = document.createElement("table");
  const thead = document.createElement("thead");
  const headerRow = document.createElement("tr");
  for (const col of cfg.columns) {
    const th = document.createElement("th");
    th.textContent = col.label;
    headerRow.append(th);
  }
  const actionTh = document.createElement("th");
  actionTh.textContent = "Acción";
  headerRow.append(actionTh);
  thead.append(headerRow);

  const tbody = document.createElement("tbody");
  for (const row of filtered) {
    const tr = document.createElement("tr");
    for (const col of cfg.columns) {
      const td = document.createElement("td");
      const raw = row[col.key];
      if (col.type === "bool") {
        const badge = document.createElement("span");
        const active = Boolean(raw);
        badge.className = `badge-pill ${active ? "badge-ok" : "badge-off"}`;
        badge.textContent = active ? "ACTIVO" : "INACTIVO";
        td.append(badge);
      } else if (col.type === "alert") {
        const badge = document.createElement("span");
        const alertOn = Boolean(raw);
        badge.className = `badge-pill ${alertOn ? "badge-warn" : "badge-ok"}`;
        badge.textContent = alertOn ? "EN ALERTA" : "NORMAL";
        td.append(badge);
      } else {
        td.textContent = raw === null || raw === undefined ? "—" : String(raw);
      }
      tr.append(td);
    }
    const actionTd = document.createElement("td");
    const editBtn = document.createElement("button");
    editBtn.type = "button";
    editBtn.className = "button button-subtle button-sm";
    editBtn.textContent = "Editar";
    editBtn.addEventListener("click", () => openAdminModal(state.adminEntity, row));
    actionTd.append(editBtn);
    tr.append(actionTd);
    tbody.append(tr);
  }

  table.append(thead, tbody);
  wrap.append(table);
  const count = document.createElement("p");
  count.className = "row-count";
  count.textContent = `${filtered.length.toLocaleString("es")} registros`;
  elements.adminTableArea.append(wrap, count);
}

async function loadAdminEntity(entity) {
  if (!state.user || state.user.rol !== "ADMIN") return;
  state.adminEntity = entity;
  for (const btn of elements.adminTabs.querySelectorAll(".query-tab")) {
    btn.classList.toggle("active", btn.dataset.entity === entity);
  }
  const isOps = entity === "operaciones";
  elements.adminCrudPanel.hidden = isOps;
  elements.adminOpsPanel.hidden = !isOps;
  if (isOps) {
    await loadAdminCatalogs();
    return;
  }

  const cfg = ADMIN_ENTITIES[entity];
  const payload = await requestJson(cfg.endpoint);
  state.adminRows = payload.rows || [];
  renderAdminTable();
}

function openAdminModal(entity, existingRow = null) {
  const cfg = ADMIN_ENTITIES[entity];
  if (!cfg) return;
  const isEdit = existingRow !== null;
  state.modalContext = { entity, isEdit, existingRow };
  elements.modalTitle.textContent = isEdit ? `Editar ${cfg.label}` : `Nuevo ${cfg.label}`;
  elements.modalError.hidden = true;
  elements.modalFields.replaceChildren();

  for (const fieldDef of cfg.fields(isEdit)) {
    const label = document.createElement("label");
    if (fieldDef.fullSpan) label.className = "full-span";
    label.append(document.createTextNode(fieldDef.label));

    let input;
    if (fieldDef.type === "select") {
      input = document.createElement("select");
      for (const optDef of fieldDef.options) {
        const opt = document.createElement("option");
        opt.value = optDef.value;
        opt.textContent = optDef.text;
        input.append(opt);
      }
      if (isEdit && existingRow[fieldDef.name] !== undefined && existingRow[fieldDef.name] !== null) {
        if (fieldDef.name === "activo") {
          input.value = existingRow.activo ? "1" : "0";
        } else {
          input.value = String(existingRow[fieldDef.name]);
        }
      }
    } else {
      input = document.createElement("input");
      input.type = fieldDef.type || "text";
      if (fieldDef.step) input.step = fieldDef.step;
      if (fieldDef.min) input.min = fieldDef.min;
      if (fieldDef.maxLength) input.maxLength = fieldDef.maxLength;
      if (isEdit && existingRow[fieldDef.name] !== undefined && existingRow[fieldDef.name] !== null) {
        input.value = String(existingRow[fieldDef.name]).slice(0, fieldDef.type === "date" ? 10 : 500);
      }
    }
    input.name = fieldDef.name;
    if (fieldDef.required) input.required = true;
    label.append(input);
    elements.modalFields.append(label);
  }

  elements.adminModal.showModal();
}

async function refreshAllViewsAfterWrite() {
  const tasks = [refreshDashboard(), loadAdminCatalogs()];
  if (state.adminEntity !== "operaciones") {
    tasks.push(loadAdminEntity(state.adminEntity));
  }
  if (state.hasExplorerResults) {
    tasks.push(runSelectedExplorerQuery());
  }
  if (state.lastReportSubmitted) {
    tasks.push(runActiveReport());
  }
  await Promise.all(tasks);
}

// ------------------------------------------------------------------
// EVENTOS DE INTERFAZ
// ------------------------------------------------------------------
elements.loginForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  elements.loginError.hidden = true;
  elements.loginButton.disabled = true;
  elements.loginButton.textContent = "Verificando…";
  try {
    const form = new FormData(elements.loginForm);
    const payload = await postJson("/api/login", {
      username: form.get("username"),
      password: form.get("password"),
    });
    elements.loginForm.reset();
    await bootstrapAuthenticatedSession(payload.user);
    showToast(`Bienvenido, ${payload.user.nombre_completo}.`);
  } catch (error) {
    elements.loginError.textContent = error.message;
    elements.loginError.hidden = false;
  } finally {
    elements.loginButton.disabled = false;
    elements.loginButton.textContent = "Iniciar sesión";
  }
});

elements.logoutButton.addEventListener("click", async () => {
  try {
    await postJson("/api/logout", {});
  } catch {
    // Limpiar sesión local incluso si el servidor ya expiró la sesión
  }
  applySessionUI(null);
  showToast("Sesión cerrada.");
});

elements.adminTabs.addEventListener("click", async (event) => {
  const btn = event.target.closest(".query-tab");
  if (!btn || !btn.dataset.entity) return;
  try {
    await loadAdminEntity(btn.dataset.entity);
  } catch (error) {
    showToast(error.message, true);
  }
});

elements.adminSearch.addEventListener("input", renderAdminTable);
elements.adminNewBtn.addEventListener("click", () => openAdminModal(state.adminEntity, null));
elements.modalCloseX.addEventListener("click", () => elements.adminModal.close());
elements.modalCancelBtn.addEventListener("click", () => elements.adminModal.close());

elements.adminModalForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  if (!state.modalContext) return;
  const { entity, isEdit, existingRow } = state.modalContext;
  const cfg = ADMIN_ENTITIES[entity];
  const formData = new FormData(elements.adminModalForm);
  const body = Object.fromEntries(formData.entries());

  let url = cfg.endpoint;
  let method = "POST";
  if (isEdit) {
    const idPath = cfg.idKeys.map((k) => existingRow[k]).join("/");
    url = `${cfg.endpoint}/${idPath}`;
    method = "PUT";
  }

  elements.modalError.hidden = true;
  elements.modalSaveBtn.disabled = true;
  elements.modalSaveBtn.textContent = "Guardando…";
  try {
    const result = await postJson(url, body, method);
    elements.adminModal.close();
    showToast(result.message || "Registro guardado correctamente.");
    await refreshAllViewsAfterWrite();
  } catch (error) {
    elements.modalError.textContent = error.message;
    elements.modalError.hidden = false;
  } finally {
    elements.modalSaveBtn.disabled = false;
    elements.modalSaveBtn.textContent = "Guardar cambios";
  }
});

elements.movementForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  const body = Object.fromEntries(new FormData(elements.movementForm).entries());
  try {
    const res = await postJson("/api/admin/movimientos", body, "POST");
    showToast(res.message);
    elements.movementForm.elements.namedItem("observacion").value = "";
    await refreshAllViewsAfterWrite();
  } catch (error) {
    showToast(error.message, true);
  }
});

elements.paymentForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  const body = Object.fromEntries(new FormData(elements.paymentForm).entries());
  try {
    const res = await postJson("/api/admin/pagos", body, "POST");
    showToast(res.message);
    elements.paymentForm.elements.namedItem("referencia").value = "";
    await refreshAllViewsAfterWrite();
  } catch (error) {
    showToast(error.message, true);
  }
});

elements.reportForm.addEventListener("submit", async (event) => {
  event.preventDefault();
  if (!state.connected) {
    showToast("Sin conexión a MySQL.", true);
    return;
  }
  await runActiveReport();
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
    await refreshAllViewsAfterWrite();
    showToast("Conexión a MySQL actualizada.");
  } catch (error) {
    setConnectionStatus(false, "Sin conexión");
    showToast(error.message, true);
  } finally {
    elements.connectButton.disabled = false;
    elements.connectButton.textContent = "Reconectar";
  }
});

elements.runButton.addEventListener("click", runSelectedExplorerQuery);

async function bootstrapAuthenticatedSession(user) {
  applySessionUI(user);
  const config = await requestJson("/api/config");
  for (const [name, value] of Object.entries(config)) {
    const field = elements.connectForm.elements.namedItem(name);
    if (field && typeof value === "string" && value) field.value = value;
  }

  const queries = await requestJson("/api/queries");
  state.queries = queries;
  renderQueryTabs();

  const status = await requestJson("/api/status");
  setConnectionStatus(
    status.connected,
    status.connected ? `Conectado a ${status.database || "MySQL"}` : "Sin conexión"
  );

  if (status.connected) {
    await refreshDashboard();
    if (user.rol === "ADMIN") {
      await loadAdminCatalogs();
      await loadAdminEntity(state.adminEntity);
    }
  }
}

async function start() {
  try {
    const me = await requestJson("/api/me");
    await bootstrapAuthenticatedSession(me.user);
  } catch {
    applySessionUI(null);
  }
}

start();
window.setInterval(refreshDashboard, 60_000);
window.addEventListener("resize", () => {
  window.clearTimeout(window.__wmsResizeTimer);
  window.__wmsResizeTimer = window.setTimeout(refreshDashboard, 250);
});
