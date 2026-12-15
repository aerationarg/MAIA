# Fuera de oficina: que MAIA escriba en la lista a través de Power Automate

Hoy MAIA escribe en la lista **Calendario** con la cuenta de cada persona, así que todos necesitan permiso de **edición** (y desde SharePoint podrían tocar solicitudes ajenas). Con este flujo, MAIA le pide cada cosa al flujo y **el flujo** escribe en la lista con la cuenta de su dueño. Nadie más necesita editar: **alcanza con leer** (MAIA sigue leyendo la lista directo para los saldos y el calendario).

Lo que pasa por el flujo: pedir, corregir y reenviar, aprobar o rechazar desde MAIA, cancelar, cancelar una autorizada y cambiar el tipo. Cuando el flujo crea o cambia una fila, **el flujo de aprobación por mail salta solo** (guía: `OOO - flujo de aprobacion por mail.md`): no hay que tocarlo.

> Esta guía **no se probó en un Power Automate real**. El botón **Probar conexión** (paso 6) es la primera prueba: si da verde, lo más delicado (identidad y permiso del navegador) anda.

**Cómo se cuida que no lo use cualquiera.** La dirección del flujo no alcanza: MAIA le manda además un token de Microsoft de la persona (solo con permiso `User.Read`, sirve únicamente para saber quién es). El flujo se lo muestra a Microsoft (`/me`), obtiene el mail verdadero y, antes de escribir, comprueba las reglas de abajo. Entradas seguras evita que el token quede en el historial de ejecuciones.

| Acción | El flujo la permite si… |
|---|---|
| `crear` | siempre, pero fuerza `Empleado` = tu mail y `Estado` = `pendiente_coord` |
| `corregir` | la solicitud es tuya y está `rechazada` |
| `cancelar` | es tuya y está pendiente o rechazada |
| `resolver` | etapa del coordinador: figurás en `AprobCoord` (y no es tuya) o sos de RR.HH./Admin · etapa de RR.HH.: sos de RR.HH./Admin |
| `cancelarAutorizada` | está autorizada (o es del formulario viejo) y sos de RR.HH./Admin, o es tuya y todavía no empezó |
| `cambiarTipo` | sos de RR.HH./Admin y no está pendiente |

## Atajo: importar el flujo ya armado

En vez de seguir los pasos 1 a 4 a mano, se puede importar el paquete `MAIA_FueraDeOficina_Escritura.zip` (no está en el repositorio: se pide a quien mantiene MAIA, o se rearma con `_harness/build_flujo_ooo.py`):

1. Power Automate → **Mis flujos** → **Importar** → **Importar paquete (heredado)** → subí el zip.
2. En **Configuración de importación**, elegí tu conexión de **SharePoint** (la cuenta dueña del flujo, ver paso 0) → **Importar**.
3. Abrí el flujo y revisá:
   - En la variable **rrhh** (arriba de todo), reemplazá los mails de ejemplo por los de RR.HH. y Admin, en minúsculas y separados por `;`.
   - En el desencadenador → **Configuración**: activá **Salidas seguras** / **Entradas seguras** (el paquete ya protege lo que sigue, no el desencadenador).
   - Que el **Comprobador de flujo** no marque errores. Si alguna acción de SharePoint pide volver a elegir la conexión, elegila.
4. Guardá, copiá la **Dirección URL HTTP POST** y seguí desde el paso 5.

El paquete hace todo con **Enviar una solicitud HTTP a SharePoint** (por nombre de lista y sitio), así que no depende de IDs de lista. Una diferencia con los pasos manuales: **Empleado (N)** se completa con un intento aparte (`Persona`); si falla, la solicitud queda cargada igual.

Lo que sigue (pasos 0 a 4) describe lo mismo armado a mano: sirve para entender qué hace cada parte, o si la importación falla.

## 0. Antes de empezar

1. **Cuenta dueña del flujo:** tiene que poder **editar** la lista Calendario, y conviene que sea una cuenta que no se dé de baja ni cambie de rol (si el dueño se va, MAIA deja de poder escribir).
2. El desencadenador **Cuando se recibe una solicitud HTTP** y la acción **HTTP** son premium, igual que el flujo de cumpleaños. El dueño necesita esa licencia.
3. Tené a mano los mails de las personas de **RR.HH.** y de **Admin** (los que aprueban y administran), en minúsculas.

**Importante para pegar expresiones:** donde dice *expresión*, se pega en la pestaña **Expresión (fx)** del campo, sin `@` adelante, y **en una sola línea**. En cada paso, **cambiale el nombre a la acción** como se indica (⋯ → Cambiar nombre), sin espacios ni tildes: las expresiones usan esos nombres.

## 1. Desencadenador

Power Automate → **Crear** → **Flujo de nube instantáneo** → desencadenador **Cuando se recibe una solicitud HTTP**. Nombre del flujo: **MAIA - Fuera de oficina (escritura)**.

- **Quién puede desencadenar el flujo:** Cualquiera.
- Esquema JSON del cuerpo: dejalo vacío.
- En el desencadenador → **Configuración**: activá **Entradas seguras** (*Secure Inputs*). Si aparece **Control de simultaneidad**, activalo con grado **1** (así dos pedidos a la vez no se pisan).

## 2. Variables

Dos acciones **Variables → Inicializar variable**, justo debajo del desencadenador:

| Nombre | Tipo | Valor |
|---|---|---|
| `rrhh` | Cadena | los mails de RR.HH. y Admin, en minúsculas y separados por `;` (ej. `uno@empresa.com;dos@empresa.com`) |
| `respuesta` | Cadena | `{"ok":false,"error":"El flujo falló. Avisale a quien administra MAIA."}` |

`rrhh` es la lista de quién puede aprobar como RR.HH. y hacer cambios administrativos: cuando cambie RR.HH., se actualiza acá.

## 3. Todo lo demás va adentro de un Ámbito

Debajo de las variables: **Control → Ámbito** (*Scope*). Nombre: **Proceso**. Todo lo de este paso va **adentro**.

**a)** **Operación de datos → Redactar**. Nombre: **Pedido**. Entradas (*expresión*):

```
json(string(triggerBody()))
```

**b)** **HTTP**. Nombre: **Yo**. Método **GET** · URI `https://graph.microsoft.com/v1.0/me` · Encabezados: nombre `Authorization`, valor (*expresión*):

```
concat('Bearer ',outputs('Pedido')?['token'])
```

En la acción → **Configuración** → activá **Entradas seguras** y **Salidas seguras**. Autenticación: ninguna.

**c)** Tres **Redactar** más:

| Nombre | Entradas (*expresión*) |
|---|---|
| **Quien** | `toLower(coalesce(body('Yo')?['mail'],body('Yo')?['userPrincipalName']))` |
| **Accion** | `outputs('Pedido')?['accion']` |
| **EsRRHH** | `contains(split(variables('rrhh'),';'),outputs('Quien'))` |

**d)** **Control → Cambiar** (*Switch*). Nombre: **PorAccion**. Activo: *expresión* `outputs('Accion')`. Tres ramas:

### Caso `ping`
**Variables → Establecer variable**: `respuesta` =
```
concat('{"ok":true,"quien":"',outputs('Quien'),'"}')
```

### Caso `crear`
**SharePoint → Crear elemento**. Nombre: **Crear**. Sitio `https://aerationargentina.sharepoint.com/sites/VacacionesyLicencias`, lista **Calendario**. Campos (todos *expresión* salvo `Estado`):

| Campo | Valor |
|---|---|
| Título (Empleado) | `outputs('Quien')` |
| Fecha Inicio | `outputs('Pedido')?['campos']?['FechaInicio']` |
| Fecha Final | `outputs('Pedido')?['campos']?['FechaFinal']` |
| TipoSolicitud | `outputs('Pedido')?['campos']?['TipoSolicitud']` |
| Estado | texto fijo `pendiente_coord` |
| AprobCoord | `outputs('Pedido')?['campos']?['AprobCoord']` |
| Comentarios | `outputs('Pedido')?['campos']?['Comentarios']` |
| DatosMAIA | `outputs('Pedido')?['campos']?['DatosMAIA']` |
| Empleado (N) Claims | `concat('i:0#.f|membership|',outputs('Quien'))` |

Si **Empleado (N) Claims** da error al guardar o ejecutar, **dejalo vacío**: MAIA reconoce a la persona por el mail del Título.

Después, **Establecer variable** `respuesta` (*expresión*):
```
concat('{"ok":true,"id":"',string(outputs('Crear')?['body/ID']),'"}')
```

### Caso predeterminado (todo lo demás: corregir, cancelar, resolver, cancelarAutorizada, cambiarTipo)

**1.** **SharePoint → Obtener elemento**. Nombre: **ElementoActual**. Mismo sitio y lista. Id (*expresión*): `int(outputs('Pedido')?['id'])`

**2.** Cuatro **Redactar**:

| Nombre | Entradas (*expresión*) |
|---|---|
| **Estado** | `coalesce(outputs('ElementoActual')?['body/Estado'],'')` |
| **EsDueno** | `equals(toLower(coalesce(outputs('ElementoActual')?['body/Title'],'')),outputs('Quien'))` |
| **EsCoord** | `contains(split(toLower(coalesce(outputs('ElementoActual')?['body/AprobCoord'],'')),','),outputs('Quien'))` |
| **Permitido** | *(la de abajo)* |

**Permitido** (una sola línea):

```
if(equals(outputs('Accion'),'corregir'),and(outputs('EsDueno'),equals(outputs('Estado'),'rechazada')),if(equals(outputs('Accion'),'cancelar'),and(outputs('EsDueno'),contains(createArray('pendiente_coord','pendiente_rrhh','rechazada'),outputs('Estado'))),if(equals(outputs('Accion'),'resolver'),or(and(equals(outputs('Estado'),'pendiente_coord'),or(outputs('EsRRHH'),and(outputs('EsCoord'),not(outputs('EsDueno'))))),and(equals(outputs('Estado'),'pendiente_rrhh'),outputs('EsRRHH'))),if(equals(outputs('Accion'),'cancelarAutorizada'),and(or(equals(outputs('Estado'),'aprobada'),equals(outputs('Estado'),'')),or(outputs('EsRRHH'),and(outputs('EsDueno'),greater(ticks(outputs('ElementoActual')?['body/FechaInicio']),ticks(utcNow()))))),if(equals(outputs('Accion'),'cambiarTipo'),and(outputs('EsRRHH'),not(startsWith(outputs('Estado'),'pendiente'))),false)))))
```

**3.** **Control → Condición**. Nombre: **EsPermitido**. Izquierda (*expresión*) `outputs('Permitido')` · **es igual a** · `true`.

**Si es verdadero:**

- **SharePoint → Enviar una solicitud HTTP a SharePoint** (*Send an HTTP request to SharePoint*). Nombre: **Escribir**. Dirección del sitio: la misma. Método: **POST**.
  - URI (*expresión*): `concat('_api/web/lists/getbytitle(''Calendario'')/items(',outputs('Pedido')?['id'],')')`
  - Encabezados:

    | Nombre | Valor |
    |---|---|
    | Accept | `application/json;odata=nometadata` |
    | Content-Type | `application/json;odata=nometadata` |
    | IF-MATCH | `*` |
    | X-HTTP-Method | `MERGE` |

  - Cuerpo (*expresión*): `string(outputs('Pedido')?['campos'])`

  Esta acción escribe tal cual los campos que manda MAIA (los mismos nombres internos que ya usa), incluidas las columnas que hay que vaciar (`null`).
- **Establecer variable** `respuesta` = `{"ok":true}`

**Si es falso:** **Establecer variable** `respuesta` =
```
{"ok":false,"error":"No tenés permiso para hacer eso, o la solicitud ya cambió de estado. Actualizá con ↻ y probá de nuevo."}
```

## 4. La respuesta (fuera del Ámbito)

Debajo del Ámbito **Proceso**, no adentro: **Solicitud → Respuesta** (*Response*). Nombre: **Responder**.

- Código de estado: `200`
- Encabezados: `Content-Type` = `application/json` · `Access-Control-Allow-Origin` = `https://aerationarg.github.io`
- Cuerpo: la variable **respuesta**

En **Responder** → **Configurar ejecución posterior** (*Run after*): marcá **las cuatro** (es correcto, ha fallado, se omitió, ha agotado el tiempo de espera). Así, aunque algo falle adentro, MAIA recibe una respuesta y muestra el mensaje en lugar de quedarse esperando.

El encabezado `Access-Control-Allow-Origin` es lo que le permite al navegador leer la respuesta. MAIA manda el pedido como `text/plain` para que el navegador no haga la consulta previa (CORS) que Power Automate no contesta.

Guardá y pasá el **Comprobador de flujo**.

## 5. Pegar la dirección en MAIA

Abrí el desencadenador y copiá **Dirección URL HTTP POST**. En MAIA: **Cfg Fuera de oficina → Escritura por Power Automate** → pegala → **Probar conexión**.

- Verde: *«Funciona. El flujo te reconoce como tu@mail»*. Tiene que ser **tu mail de MAIA**. Si el flujo te reconoce con otro mail (alias, otro dominio), las solicitudes no coinciden y el flujo te va a rechazar.
- Rojo *«No recibí respuesta del flujo…»*: dirección mal pegada, o falta el encabezado del paso 4.

La dirección queda guardada en la configuración de MAIA, que la leen las personas con sesión iniciada. No es un secreto suficiente por sí solo: lo que cuida al flujo es el token de Microsoft de cada pedido. **No la pongas en el repositorio público.**

Desde ese momento **todo** lo que MAIA escribe en la lista pasa por el flujo. Para volver a escribir directo, vaciá el campo.

## 6. Probar y recién después cerrar los permisos

Con la dirección cargada, desde MAIA (Admin): pedí algo corto, rechazalo, corregilo y reenviá, aprobá, y cancelá. Mirá en **Historial de ejecuciones** del flujo que cada paso salga en verde y que el flujo de aprobación por mail haya saltado.

Recién entonces, que quien administra el sitio cambie los permisos de la lista:

| Quién | Permiso en la lista Calendario |
|---|---|
| Todas las personas de MAIA | **Lectura** |
| Dueño del flujo de escritura y del de aprobación | **Edición** |

Hay una consecuencia que conviene tener presente: quien tenga lectura puede abrir la lista en SharePoint y **ver las solicitudes y comentarios de todos** (por ejemplo, una licencia por enfermedad). MAIA ya lee la lista completa con la cuenta de cada persona, así que esto ya era así; si preocupa, se puede pedir que los comentarios de ese tipo no se detallen.

Probá con una persona que **no** sea miembro del sitio: tiene que poder abrir Fuera de oficina y ver sus días, y no poder editar nada desde SharePoint.

## Qué no cubre

- El flujo comprueba **quién sos y qué rol tenés**, no que los datos que mandás sean razonables: alguien con rol (por ejemplo un coordinador) que arme un pedido a mano podría escribir campos que MAIA no escribiría. El riesgo ya es mucho menor que dar edición a todos, y queda registrado en el historial de versiones de la lista.
- El control de "quién es coordinador" sale de la columna `AprobCoord`, que escribe MAIA al crear la solicitud. El flujo no puede consultar los perfiles de MAIA.
- La lista de `rrhh` hay que mantenerla a mano en el flujo.

## Si algo falla

| Síntoma | Revisar |
|---|---|
| *No recibí respuesta del flujo* | Que la dirección esté completa (termina en `sig=…`), el encabezado `Access-Control-Allow-Origin` del paso 4 y que el flujo esté **activado**. |
| *El flujo falló* | Abrí la ejecución en el historial y mirá qué paso está en rojo. |
| Falla **Yo** | El token no llegó o venció: recargá MAIA e iniciá sesión con Microsoft de nuevo. Que el cuerpo del pedido sea JSON (paso 3a). |
| Falla **Crear** | Los nombres de columnas; si es **Empleado (N) Claims**, dejalo vacío. |
| Falla **Escribir** | El error de SharePoint está en la salida: suele ser el nombre de una columna, o que el dueño del flujo no pueda editar la lista. |
| *No tenés permiso para hacer eso* | Que tu mail figure en `rrhh` (si sos de RR.HH.), que el mail que ves en *Probar conexión* sea el de MAIA, y que la solicitud siga en el estado que MAIA mostraba (↻). |
