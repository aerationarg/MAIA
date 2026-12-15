# MAIA — Módulo Comercial / Cotizaciones: lógica completa

> Documento de referencia generado a partir del código de `index.html` (v.102). Las tablas de Supabase no tienen DDL en el repo: las **columnas están inferidas del código** (lo que el front lee/escribe). Todo está filtrado por `currentEmpresa` (`'AA'` / `'AS'`) salvo las tablas de clientes (compartidas entre empresas).

---

## 1. Mapa general

El "módulo de cotizaciones" son **4 solapas** del sector Comercial + las tablas de clientes:

| Solapa (id) | Panel HTML | Para qué sirve | Función de entrada |
|---|---|---|---|
| **Cotizaciones** (`cotizaciones`) | `#panel-cotizaciones` | Armar cotización, historial de cotizaciones, historial de ventas, cargar venta | `cotizHistorialRender(); cotizArmadoRender(); cotizCotizacionesRender()` |
| **Stock** (`stock`) | `#panel-stock` | Catálogo de productos con cantidades (stock, reserva, Coronel, revisión, alquiler) | `cotizCatalogoRender(); cotizMarcasCargar()` |
| **Lista de precios** (`cotiz-precios`) | `#panel-cotiz-precios` | Moneda, costo, precio de venta y PV1/PV2/PV AS por producto | `cotizPreciosRender(); cotizMarcasCargar()` |
| **Cfg Comercial** (`cfg-comercial`) | `#panel-cfg-comercial` | Plantilla Excel, carpeta SharePoint, Excel de Clientes y de Q, opciones de condiciones comerciales, % de descuento, exportar base | `cfgClientesLoad(); cotizPlantillaRender(); renderCotizCondicionesOpciones(); renderCotizDescuentos()` |
| Clientes (`clientes`) | `#panel-clientes` | ABM de clientes, contactos, sucursales, lugares de entrega (alimenta al armador) | — |

**Permisos por sector** (`SECTOR_TABS`): `Admin` ve todas; `Comercial` ve `rend, viajes, hallazgos, clientes, stock, cotiz-precios, cotizaciones, cfg-comercial`. El sector Procesos no las ve.

**Dashboard** (`dashCotizaciones`): tarjetas "Pendientes" (cantidad + monto ≈), "Vendidas este mes", "Perdidas este mes", tomando las últimas 300 cotizaciones de la empresa (monto = Σ cantidad × precio_unitario de ítems).

---

## 2. Modelo de datos (Supabase)

### 2.1 `cotizaciones` (una fila por cotización, filtrada por `empresa`)
| Columna | Contenido |
|---|---|
| `id` | PK |
| `empresa` | 'AA' / 'AS' |
| `created_at` | alta (orden del historial, desc) |
| `fecha` | fecha de la cotización (la del armador) |
| `q_numero` | texto, ej. `Q-1234` |
| `revision` | entero (0 = original; REVn si > 0) |
| `cliente`, `cliente_id` | nombre de empresa y FK a `clientes` (si se eligió del autocompletado) |
| `atencion`, `telefono`, `celular`, `email`, `sucursal` | datos del contacto |
| `referencia` | título/referencia de la oferta |
| `tipo_venta` | tipo (texto libre; sugerido desde valores existentes) |
| `moneda` | 'Dólar' / 'Peso' |
| `forma_pago`, `forma_cancelacion`, `plazo_entrega`, `validez_oferta`, `lugar_entrega` | condiciones comerciales |
| `garantia`, `observaciones` | textos largos |
| `firmante_nombre` | "Responsable" (sale como "Ing. …") |
| `items` | **JSON array** de ítems (ver 2.5) |
| `iva`, `subtotal`, `total` | numéricos |
| `estado` | `pendiente` / `vendida` / `perdida` |
| `motivo_triunfo` | motivo de venta/pérdida |
| `stock_reservado` | boolean: la cotización vendida tiene reserva de stock activa |
| `vendedor_nombre`, `creado_por_nombre` | autoría |

### 2.2 `cotizaciones_catalogo` (productos — Stock + Lista de precios)
`id, empresa, marca, modelo, codigo, descripcion`, cantidades `cantidad_stock, cantidad_reserva, cantidad_coronel, cantidad_revision, cantidad_alquiler` (Total = suma de las 5), y precios `moneda_lista` ('USD'/'ARS'), `costo`, `precio_lista` (= "Precio de venta").

### 2.3 `cotizaciones_historial_ventas` (una fila por ítem vendido)
`id, empresa, fecha, cliente, marca, modelo, descripcion, cantidad, precio_unitario, moneda ('USD'/'ARS'), q_numero, vendedor_nombre, tipo_venta, motivo_triunfo, forma_pago, forma_cancelacion, plazo_entrega, validez_oferta, catalogo_id, cotizacion_id, entregado, entregado_at, creado_por_nombre, created_at`.

### 2.4 `cotizaciones_revisiones`
`cotizacion_id, revision, snapshot (JSON del estado anterior completo), created_by_nombre, created_at`. Se inserta una fila cada vez que se **edita** una cotización ya generada.

### 2.5 Estructura de un ítem (`cotizaciones.items[]`)
Ítem normal:
```
{ cantidad, descripcion, precio_base (precio de lista), dto_item (% 0-100),
  precio_unitario = round(precio_base × (1 − dto_item/100), 2),
  catalogo_id, marca, modelo, origen_ia (bool), lista_vacia (bool) }
```
Ítem de descuento especial:
```
{ tipo:'descuento', dto_pct (1-100), cantidad:1, precio_unitario negativo,
  descripcion }   // siempre al final; el % se aplica sobre la suma de los ítems normales
```

### 2.6 Clientes (compartidas entre empresas)
- `clientes`: `id, nombre_empresa, rubro, tamano, descripcion, responsable_user_id, excel_responsable_valor`
- `clientes_contactos`: `cliente_id, nombre, apellido, cargo, email, celular`
- `clientes_sucursales`: `cliente_id, nombre`
- `clientes_lugares_entrega`: `cliente_id, texto`

### 2.7 Configuración global (`app_config`, vía `supaConfigGet/Set`; clave UNIQUE `key`)
| Clave | Valor |
|---|---|
| `cotiz_template_<emp>` | plantilla Excel F-COM-04 elegida (archivo SharePoint) |
| `cotiz_carpeta_<emp>` | JSON `{path, itemId, siteId, label}` carpeta destino |
| `cotiz_condicion_opciones_<campo>_<emp>` | JSON array de strings, `campo` ∈ forma_pago, forma_cancelacion, plazo_entrega, validez_oferta |
| `cotiz_dto_dto1_<emp>`, `cotiz_dto_dto2_<emp>`, `cotiz_dto_dtoAS_<emp>` | número (%), default 0 |
| (Excel de Clientes / Excel de Q / Personas) | referencias a archivos SharePoint (ver §9) |

---

## 3. Constantes y listas desplegables

| Constante / lista | Valores | Dónde se usa |
|---|---|---|
| `COTIZ_STOCK_COLS` | Stock, Reserva, Coronel, Revisión, Alquiler → `cantidad_stock/reserva/coronel/revision/alquiler` | Columnas del catálogo y export |
| `COTIZ_CATALOGO_LIMITE` | 150 filas por página ("Ver más" / "Ver todo") | Stock |
| `COTIZ_MAX_ITEMS` | **14** (filas 12–25 de la plantilla) | Armador / Excel |
| `COTIZ_CONDICION_CAMPOS` | forma_pago "Forma de pago", forma_cancelacion "Forma de cancelación", plazo_entrega "Plazo de entrega", validez_oferta "Validez de la oferta" | Armador (combo con sugerencias) + Cfg Comercial (textareas, 1 opción por línea) |
| `COTIZ_DTO_CAMPOS` | dto1 "% Dto 1 (PV 1)", dto2 "% Dto 2 (PV 2)", dtoAS "% Dto AS (PV AS)" | Cfg Comercial + Lista de precios |
| Moneda (armador) | `Dólar`, `Peso` | select; mapeo a historial: Dólar→USD, Peso→ARS |
| Moneda (catálogo/lista) | `USD`, `ARS` | select |
| Estado de cotización | `pendiente`, `vendida`, `perdida` | historial de cotizaciones |
| Tipo de venta / Motivo | **No hay lista fija**: se arman de los valores ya cargados en `cotizaciones_historial_ventas` (se separan por coma; hasta 2000 filas — `cotizObtenerOpcionesHistorial`) | Desplegables de historial, "Cargar venta" y motivo al marcar perdida |
| Marcas | `<datalist id="cotiz-marcas-datalist">` cargado con `cotizMarcasCargar()` desde el catálogo | Stock y Lista de precios |
| `COTIZ_NOMBRE_STOP` | sa, srl, sas, sacif, saic, sacifia, sh, ltda, cia, de, del, la, el, los, las, y, e, en, argentina | Normalizar nombres de cliente al buscar por palabras |
| `COTIZ_CAMPOS_HISTORIAL` | cliente, atención, sucursal, teléfono, celular, e-mail, referencia, tipo de venta, moneda, forma de pago, forma de cancelación, plazo de entrega, lugar de entrega, garantía, validez, observaciones, responsable, IVA %, subtotal, total | Diff entre revisiones |

**Textos por defecto**
- `COTIZ_DEFAULT_GARANTIA`: "Para el caso de los motores eléctricos la garantía es 12 meses y la misma está supeditada a la verificación de la instalación eléctrica y protecciones de la planta (**Este servicio será cotizado a pedido del cliente)."
- `COTIZ_DEFAULT_OBSERVACIONES`: facturas canceladas dentro de los 10 días; tipo de cambio dólar/euro billete vendedor BNA del día previo al pago (Nota de Crédito/Débito por diferencia); plazos sujetos a recepción de OC, cobro de anticipo y aprobación técnica; bloque "Equipos importados" (precios según impuestos/derechos vigentes, trasladables; sujeto a OC/anticipo/aprobación; aceptación de OC supeditada al acceso al MULC).

---

## 4. Solapa Stock (catálogo)

- **Búsqueda** con filtros por marca, modelo, código, descripción. Filtro por palabras con PostgREST (`ilike`, `or()`, `and()` vía `cotizFiltroPalabras`; las letras con acento se reemplazan por `_` comodín).
- **Alta** (`+ Agregar producto`): código sugerido = `"AA" + (mayor número AA existente + 1)` respetando ceros a la izquierda; se crea con `moneda_lista:'USD'`.
- **Edición inline** de todos los campos; el 💾 de la fila guarda (**no autoguarda**). Eliminar con confirmación.
- **Total** = Stock + Reserva + Coronel + Revisión + Alquiler (calculado, solo lectura).
- **Reserva**: muestra ⓘ con detalle (Q + cliente + cantidad) de cotizaciones con `stock_reservado=true` que incluyen ese producto.
- Marcas para sugerir: datalist compartido.

## 5. Solapa Lista de precios

- Por producto: `moneda_lista` (USD/ARS), `costo`, `precio_lista` (**Precio de venta**).
- **PV 1 / PV 2 / PV AS** solo lectura: `cotizPVCalc(precio, pct) = precio × (1 − pct/100)` con los % globales de Cfg Comercial.
- Guardado por fila (`cotizPreciosGuardarFila`).

---

## 6. Solapa Cotizaciones

### 6.1 Armar cotización (estado `cotizArmado`)
Campos del armador:
| Campo | Notas |
|---|---|
| `cliente` (+ `cliente_id`) | Autocompletado contra `clientes.nombre_empresa` (`ilike`, máx. 8). Al elegir uno: precarga primer **contacto**, **lugar de entrega** y **sucursal**, y las **condiciones comerciales de la última venta** a ese cliente. |
| `q_numero` | **Automático**: siguiente número al mayor de la col. E de la hoja "Q-" del Excel de Q (analizando filas con datos A–D). Editable (`_qManual`); si se pone uno ya usado, pide confirmación (`cotizQYaUsado`). |
| `referencia`, `tipo_venta` | Texto; tipo con sugerencias del historial |
| `atencion` | Texto + desplegable de contactos del cliente |
| `sucursal` | Desplegable de sucursales del cliente |
| `fecha` | Por defecto hoy |
| `telefono`, `celular`, `email` | Se completan con el contacto elegido |
| `moneda` | Dólar / Peso |
| `forma_pago`, `forma_cancelacion`, `plazo_entrega`, `validez_oferta` | `campoConSugerencias`: input libre + lista desplegable con **todas** las opciones configuradas (no se filtra por lo tipeado). Al salir del campo, si el valor no está en las opciones, ofrece guardarlo en Cfg Comercial. |
| `lugar_entrega` | Texto + desplegable de lugares del cliente |
| `firmante_nombre` | "Responsable" = usuario actual |
| `garantia`, `observaciones` | Preseteados con los textos por defecto (§3) |
| `iva` | 21 por defecto |
| `subtotal`, `total` | Automáticos; editables a mano (`_subtotalManual`, `_totalManual`) con botón ↺ para volver a automático |
| Control interno | `_editandoId`, `_revisionAnterior`, `_mantenerVersion` |

### 6.2 Ítems
- Máx. **14** ítems (filas 12–25 de la plantilla). El descuento especial cuenta como ítem.
- **Buscador de ítems** (`cotizArmadoBuscarItems`), dos grupos:
  1. **"Vendido antes"**: del historial de ventas, prioriza los del cliente actual (tope 40).
  2. **"Stock — elegí qué precio usar"**: del catálogo, con opciones **PV, PV 1, PV 2, PV AS**; si no hay precio: "Sin precio — agregar igual".
- **+ Agregar ítem manual**: opcionalmente da de alta el producto en el catálogo (prompts marca/modelo/código/descripción/precio/moneda). Si un ítem de stock se agrega sin precio, ofrece cargarlo a la Lista de precios.
- **Cálculos por ítem**: `precio_unitario = round(precio_base × (1 − dto_item/100), 2)`; importe = cantidad × precio_unitario.
- **Descuento especial**: ítem final con `dto_pct` (1–100) aplicado sobre la **suma de ítems normales**; cantidad 1, precio negativo.
- **Totales**: `subtotal = Σ importes` (si no es manual); `IVA monto = total − subtotal`; `total = subtotal + subtotal×iva/100` (si no es manual).

### 6.3 Armar con IA (`cotizArmadoDesdeArchivos`)
- Entradas: archivos (pdf, docx, xlsx, xls, jpg, png) y/o texto pegado.
- Llamada forzada a Claude (`propLlamarForzado`) con herramienta `COTIZ_TOOL_EXTRAER` → devuelve: cliente, atención, teléfono, celular, email, referencia, moneda, sucursal, forma_pago, forma_cancelacion, plazo_entrega, lugar_entrega, validez_oferta, observaciones e `items[]` (cantidad, marca, modelo, codigo, descripcion, precio_unitario|null).
- **Matching de producto** (`cotizIaBuscarCoincidencia`): puntaje por código/modelo/ids/tokens; ≥ 0.9 se toma directo; si no, la IA elige entre candidatos (`COTIZ_TOOL_ELEGIR_PRODUCTO`). Busca primero en catálogo y luego en historial de ventas.
- **Matching de cliente** (`cotizIaBuscarCliente` + `cotizIaAplicarCliente`, tool `COTIZ_TOOL_ELEGIR_CLIENTE`): elige cliente, y contacto (por email/nombre), sucursal y lugar de entrega.
- Los ítems cargados por IA se marcan 🤖 (de stock / vendido antes / sin coincidencia).

### 6.4 Generación (`cotizArmadoGenerar` → `cotizGenerarXlsxBlob`)
1. Protección anti doble clic (`_cotizArmadoGenerando`).
2. Genera el XLSX **editando el XML** de `xl/worksheets/sheet1.xml` de la plantilla F-COM-04 (hoja "Modelo AA") con JSZip (no SheetJS), con fórmulas y valores cacheados; se borra `calcChain`.
3. Mapa de celdas:

| Celda | Contenido |
|---|---|
| C1 | `CLIENTE: …` |
| E1 | Q |
| C3 | Atención |
| C4 / E4 | Teléfono / fecha dd/mm/aaaa |
| C5 | Celular |
| C6 / E6 | E-mail / moneda |
| C30 | Forma de pago |
| C32 | Forma de cancelación |
| C34 | Plazo de entrega |
| C36 | Lugar de entrega |
| B38 | Garantía |
| C41 | Validez de la oferta |
| A44 | Observaciones |
| D49 | `Ing. <firmante>` |
| Filas 12–25 | A nº, B cantidad, C descripción, D precio unitario, E `=B*D` |
| E26 | Subtotal (`SUM(E12:E25)` si automático) |
| D27 / E27 | IVA % / monto IVA (= total − subtotal) |
| E28 | Total (`E26+E27` si automático) |

4. **Nombre**: `Q<nº> <Cliente> <Referencia>[ REVn]`.
5. **SharePoint**: sube a `‹carpeta›/‹Cliente›/Q-XXXX - ‹Referencia›/`; si no hay carpeta configurada, **descarga local**. Además genera un **PDF** de solo la hoja "Modelo AA" (copia por Graph, borra otras hojas, `?format=pdf`).
6. **Guarda** en `cotizaciones` (estado `pendiente`, `vendedor_nombre`, `creado_por_nombre`, `items` JSON, iva/subtotal/total, `revision`).
7. **Excel de Q** (hoja "Q-"): agrega fila nueva (A fecha, B iniciales, C cliente, D referencia, E Q-nº) por tabla de Excel o rango copiando formato de fila modelo; si se edita, actualiza C y D.

### 6.5 Edición y revisiones
- ✎ editar solo cotizaciones **pendientes**: recarga el armador (`_editandoId`).
- Al regenerar: se guarda snapshot en `cotizaciones_revisiones` y se hace PATCH con `revision + 1` (o la misma si se marca **"Mantener versión"**); libera la reserva vieja si existía.
- 🕒 muestra el historial de cambios con `cotizDiffEstados` (campo por campo de `COTIZ_CAMPOS_HISTORIAL` + resumen de ítems: cantidad y total antes → después).

### 6.6 Historial de cotizaciones (últimas 100, `created_at` desc)
Columnas: Fecha, Cliente, Q (+REVn), Ítems (tooltip), Total, Moneda, Estado, Vendedor, Tipo, Motivo, ⓘ condiciones, Acciones.

Acciones: ✓ vendida · ✕ perdida (con desplegable de motivo) · ↺ volver a pendiente · ✎ editar (solo pendientes) · 🕒 historial de cambios · ⬇ descargar · 🗑 eliminar.

### 6.7 Máquina de estados y stock (`cotizCotizacionAplicarEstado`)
```
pendiente ──✓ vendida──▶ vendida ──↺──▶ pendiente
    │                      │
    └──✕ perdida──▶ perdida ──↺──▶ pendiente
```
- **→ vendida**: inserta **una fila por ítem** en `cotizaciones_historial_ventas` (con `cotizacion_id`, `catalogo_id`, condiciones comerciales). **Reserva de stock** (`cotizCotizacionReservarStock`): por cada ítem con `catalogo_id`, `cantidad_stock −= X` y `cantidad_reserva += X` (avisa si queda negativo) y `stock_reservado = true`.
- **→ perdida / ↺ pendiente con reserva activa**: `cotizCotizacionLiberarReserva(items, session, aStock=true)` devuelve la cantidad a stock y apaga `stock_reservado`.
- Helper común: `cotizAjustarCantidadCatalogo(items, session, campo, factor)`.

### 6.8 Historial de ventas
- Filtros: `cotiz-hist-buscar`, `cotiz-hist-cliente`, `cotiz-hist-tipo`.
- Edición inline por campo (PATCH). Opciones de Tipo de venta / Motivo desde valores existentes.
- **Marcar entregada**: libera la reserva **sin reponer stock** (el equipo salió); si todas las hermanas de la cotización quedan entregadas, `stock_reservado = false`.
- **Eliminar** una venta: repone `cantidad_stock`.
- **Cargar una venta** (formulario manual): fecha, cliente, Q, vendedor, marca, modelo, cantidad, precio, moneda (USD/ARS), tipo, motivo, descripción. Mínimo obligatorio: cliente + descripción + precio.

---

## 7. Cfg Comercial

- **Exportar base comercial** (`comercialExportarExcel`): Excel `Base comercial <emp> - <fecha>.xlsx` con hojas *Stock y precios, Clientes, Contactos, Sucursales, Lugares de entrega, Cotizaciones, Ítems de cotizaciones, Historial de ventas* (todas las columnas excepto ids internos).
- **Excel de Clientes**: archivo SharePoint, col. C de "Hoja1" (importación/sync de clientes).
- **Excel de Q**: archivo SharePoint, hoja "Q-" (col. E = nº de Q, col. D = referencia).
- **Personas**: listado de personas/iniciales (columna B del Excel de Q).
- **Plantilla de cotización**: selector de archivo (`cotizPlantillaSelect`, clave `cotiz_template_<emp>`).
- **Carpeta SharePoint** destino (`cotiz_carpeta_<emp>`).
- **Opciones de condiciones comerciales**: 4 textareas (una opción por línea), guardado al salir del campo (`onblur`).
- **% de descuento** PV 1 / PV 2 / PV AS: 3 numéricos (paso 0.01).

---

## 8. Flujo de punta a punta

1. Cfg Comercial: plantilla + carpeta + Excel de Q + opciones + % descuento (una vez).
2. Stock y Lista de precios: cargar catálogo y precios.
3. Cotizaciones → Armar: cliente (precarga contactos/condiciones) → ítems (manual / stock / vendido antes / IA) → descuentos → condiciones → **Generar**.
4. Resultado: XLSX + PDF en SharePoint, fila en `cotizaciones` (pendiente), fila en Excel de Q.
5. Seguimiento: ✓ vendida (historial + reserva) / ✕ perdida (libera) / ✎ edición con revisión.
6. Entrega: "Marcar entregada" en historial de ventas.

---

## 9. Dependencias externas

- **Supabase** (PostgREST): tablas §2, `app_config`.
- **Microsoft Graph / SharePoint**: plantilla, carpeta, Excel de Q, Excel de Clientes, PDF.
- **Anthropic API** (desde el navegador): extracción con IA, elección de producto y cliente.
- **JSZip** (XLSX por XML) y **SheetJS** (solo exportación de base comercial).

## 10. Límites

14 ítems por cotización · 150 productos por página · últimas 100 cotizaciones · 8 sugerencias de cliente · 40 "vendido antes" · 2000 filas para opciones de tipo/motivo · 300 cotizaciones en el dashboard.

---

## 11. Puntos a tener en cuenta (observaciones del código)

- Tipo de venta y motivo **no tienen catálogo fijo**; se aprenden del historial (conviene normalizar a mano si hay variantes).
- Moneda con dos vocabularios (Dólar/Peso en cotización, USD/ARS en catálogo e historial) con mapeo explícito.
- Las condiciones comerciales no tienen validación: son texto libre con sugerencias.
- El DDL de las tablas no está versionado en el repo; si se quiere replicar el módulo, hace falta exportarlo de Supabase.
