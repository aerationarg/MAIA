# Fuera de oficina: aprobar desde el mail con Power Automate

Cuando alguien envía una solicitud desde MAIA, a quien coordina su sector le llega un mail con **Aprobar / Rechazar**. Si aprueba, le llega lo mismo a RR.HH. La respuesta se escribe sola en la lista **Calendario** y MAIA la muestra.

Es un flujo **nuevo**. El del formulario viejo no se toca.

## Cómo conviven aprobar desde el mail y desde MAIA

Las dos formas escriben lo mismo en la lista (`Estado` y las columnas de respuesta). MAIA y el flujo se enteran uno del otro **a través de la lista**:

- **Aprueban por mail:** el flujo escribe en la lista y MAIA lo ve al abrir Fuera de oficina o con el botón ↻. Queda en el historial como "Aprobó (coordinador, por mail)".
- **Aprueban desde MAIA:** MAIA escribe en la lista y el flujo, que salta con cada cambio de `Estado`, manda el mail siguiente. Si el coordinador aprueba en MAIA, a RR.HH. le llega igual su mail de aprobación.
- **Límite:** el mail que ya se había enviado **no se puede retirar** de la bandeja de quien aprueba. Si responde después de que se resolvió en MAIA, el flujo no cambia nada (paso 6) y le avisa por mail.

> Esta guía no se probó en un Power Automate real. Si algo falla, abrí la ejecución en el historial del flujo y copiá el error del paso en rojo.

**Importante para pegar expresiones:** donde dice *expresión*, se pega en la pestaña **Expresión (fx)** del campo, sin `@` adelante. La única que lleva `@` es la condición del desencadenador. En cada paso, **cambiale el nombre a la acción** como se indica (⋯ → Cambiar nombre), sin espacios ni tildes: las expresiones usan esos nombres.

## 0. Antes de empezar

1. **Cuenta dueña del flujo:** tiene que poder editar la lista Calendario.
2. **Historial de versiones:** en la lista, marcá una fila → ⋯ → tiene que aparecer **Historial de versiones**. El paso 2 lo necesita. Si no aparece, hay que activar el control de versiones antes de seguir.

## 1. Desencadenador

Power Automate → **Crear** → **Flujo de nube automatizado**. Nombre: **MAIA - Aprobacion Fuera de oficina**.

Desencadenador: **SharePoint → Cuando se crea o se modifica un elemento**
- Dirección del sitio: `https://aerationargentina.sharepoint.com/sites/VacacionesyLicencias`
- Nombre de la lista: **Calendario**

En el desencadenador → **Configuración** → **Condiciones del desencadenador** → agregar:

```
@startsWith(coalesce(triggerOutputs()?['body/Estado'],''),'pendiente_')
```

Así solo salta con solicitudes de MAIA que esperan aprobación. Lo del formulario viejo no tiene Estado.

**No actives el "Control de simultaneidad".** Cada ejecución queda esperando la respuesta del mail: si se limita a una por vez, una solicitud sin contestar frena a todas las demás.

## 2. Ver si es una novedad

Sin este paso, cualquier cambio en una fila pendiente mandaría otro mail de aprobación (el propio MAIA modifica la fila apenas la crea, para completar "Empleado (N)").

**a)** **SharePoint → Obtener cambios de un elemento o un archivo (solo propiedades)** (en inglés, *Get changes for an item or a file (properties only)*). Nombre: **Cambios**
- Sitio y lista: los mismos del desencadenador.
- Id: contenido dinámico **ID**.
- Desde: contenido dinámico **Token de inicio de la ventana del desencadenador** (*Trigger Window Start Token*).
- Hasta: vacío.

**b)** **Control → Condición**. Nombre: **EsNovedad**
- Izquierda (*expresión*):
  ```
  or(equals(outputs('Cambios')?['body/ColumnHasChanged/Estado'],true),equals(outputs('Cambios')?['body/SinceVersionExisted'],false),equals(triggerOutputs()?['body/{VersionNumber}'],'1.0'))
  ```
- Operador: **es igual a**
- Derecha (*expresión*): `true`
- Nota: la segunda condición cubre las solicitudes nuevas. El flujo de escritura crea la fila y enseguida le completa la persona; el desencadenador junta las dos cosas en una ejecución en la versión 2.0, donde Estado figura sin cambios.
- Rama **Si es falso**: **Control → Terminar**, estado **Cancelado**.
- Rama **Si es verdadero**: vacía.

Todo lo que sigue va **debajo de la condición**, no adentro.

## 3. Datos y variables

**a)** **Operación de datos → Redactar**. Nombre: **Datos**. Entradas (*expresión*):

```
json(triggerOutputs()?['body/DatosMAIA'])
```

**b)** **Variables → Inicializar variable**. Nombre de la variable: `etapa`, tipo **Cadena**. Valor (*expresión*):

```
if(equals(triggerOutputs()?['body/Estado'],'pendiente_coord'),'coord','rrhh')
```

**c)** Otra **Inicializar variable**: `aprobadores`, tipo **Cadena**. Valor (*expresión*):

```
if(equals(variables('etapa'),'coord'),replace(triggerOutputs()?['body/AprobCoord'],',',';'),'MAIL-DE-RRHH')
```

Cambiá `MAIL-DE-RRHH` por el mail de quien aprueba en RR.HH. (si son varias personas, separadas por `;`). El del coordinador sale solo de la columna `AprobCoord`.

## 4. Aprobación

**Aprobaciones → Iniciar y esperar una aprobación**. Nombre: **Aprobacion**
- Tipo: **Aprobar o rechazar: el primero en responder**
- Título (*expresión*):
  ```
  concat('Fuera de oficina: ',outputs('Datos')?['nombre'],' - ',triggerOutputs()?['body/TipoSolicitud'],' (',if(equals(variables('etapa'),'coord'),'coordinador','RR.HH.'),')')
  ```
- Asignado a: la variable **aprobadores**
- Detalles: escribí los rótulos y, al lado de cada uno, insertá lo que indica la tabla. Dejá una línea en blanco entre renglones.

  | Rótulo | Qué va al lado |
  |---|---|
  | `Persona:` | *expresión* `outputs('Datos')?['nombre']` |
  | `Sector:` | *expresión* `outputs('Datos')?['sector']` |
  | `Tipo:` | contenido dinámico **TipoSolicitud** |
  | `Desde:` | *expresión* `formatDateTime(triggerOutputs()?['body/FechaInicio'],'dd/MM/yyyy')` |
  | `Hasta:` | *expresión* `formatDateTime(triggerOutputs()?['body/FechaFinal'],'dd/MM/yyyy')` |
  | `Días:` | *expresión* `concat(string(outputs('Datos')?['dias']),' ',if(equals(outputs('Datos')?['regimen'],'habiles'),'hábiles','corridos'))` |
  | `Comentarios:` | contenido dinámico **Comentarios** |
  | `Envío número:` | *expresión* `outputs('Datos')?['ronda']` |

- Vínculo del elemento (*expresión*): `concat('https://aerationarg.github.io/MAIA/?ooo=',triggerOutputs()?['body/ID'])` · Descripción: `Abrir la solicitud en MAIA`. El link abre MAIA directo en esa solicitud (en **Para aprobar** si a quien lo abre le toca resolverla).

En la acción → **Configuración** → **Tiempo de espera** (Timeout): `P29D`. Una ejecución dura como máximo 30 días.

## 5. Si el mail vence sin respuesta

La solicitud **sigue pendiente** y se puede resolver desde MAIA. Esta rama solo avisa.

1. En el **+** debajo de **Aprobacion** → **Agregar una rama paralela**.
2. En la rama nueva: **Office 365 Outlook → Enviar un correo electrónico (V2)**. Nombre: **AvisoVencido**
   - Para: variable **aprobadores**
   - Asunto: `Sigue pendiente una solicitud de Fuera de oficina`
   - Cuerpo: `El mail de aprobación venció. La solicitud sigue pendiente: aprobala o rechazala en MAIA, solapa Fuera de oficina, Para aprobar.`
3. En **AvisoVencido** → **Configurar ejecución posterior** (Run after): marcá **solo** "ha agotado el tiempo de espera" y desmarcá "es correcto".

Los pasos que siguen van en la **rama original**, debajo de **Aprobacion**.

## 6. Comprobar que sigue igual

Por si se resolvió o cambió desde MAIA mientras el mail esperaba.

**a)** **SharePoint → Obtener elemento**. Nombre: **ElementoActual**. Mismo sitio y lista, Id: **ID** del desencadenador.

**b)** **Control → Condición**. Nombre: **SigueIgual**
- Izquierda (*expresión*):
  ```
  and(equals(outputs('ElementoActual')?['body/Estado'],triggerOutputs()?['body/Estado']),equals(outputs('ElementoActual')?['body/DatosMAIA'],triggerOutputs()?['body/DatosMAIA']))
  ```
- **es igual a** (*expresión*) `true`
- **Si es falso**, dos acciones:
  1. **Office 365 Outlook → Enviar un correo electrónico (V2)**. Para (*expresión*): `first(outputs('Aprobacion')?['body/responses'])?['responder']?['email']`. Asunto: `Esa solicitud ya estaba resuelta`. Cuerpo: `Respondiste el mail de una solicitud que ya se había resuelto o cambiado desde MAIA. Tu respuesta no cambió nada.`
  2. **Terminar**, estado **Cancelado**.
- **Si es verdadero**: vacía. Lo que sigue va debajo de la condición.

## 7. El resultado

Tres acciones **Redactar**, en este orden:

| Nombre | Entradas (*expresión*) |
|---|---|
| **Respuesta** | `if(equals(outputs('Aprobacion')?['body/outcome'],'Approve'),'Aprobado','Rechazado')` |
| **Comentario** | `coalesce(first(outputs('Aprobacion')?['body/responses'])?['comments'],'')` |
| **NuevoEstado** | `if(equals(outputs('Respuesta'),'Aprobado'),if(equals(variables('etapa'),'coord'),'pendiente_rrhh','aprobada'),'rechazada')` |

## 8. Escribir en la lista

**Control → Condición**. Nombre: **EsCoordinador**: la variable **etapa** **es igual a** `coord`.

Van **dos** acciones **SharePoint → Actualizar elemento**, una en cada rama. En las dos: mismo sitio y lista, Id: **ID** del desencadenador. Si pide **Título** (Empleado), poné el contenido dinámico **Título** del desencadenador.

**Rama Si es verdadero** (nombre **ActualizarJefe**):

| Campo | Valor |
|---|---|
| Estado | *expresión* `outputs('NuevoEstado')` |
| Rta Jefe | elegir **Escribir un valor personalizado** → *expresión* `outputs('Respuesta')` |
| Fecha Jefe | *expresión* `utcNow()` |
| Comentario Jefe | *expresión* `outputs('Comentario')` |

**Rama Si es falso** (nombre **ActualizarRRHH**):

| Campo | Valor |
|---|---|
| Estado | *expresión* `outputs('NuevoEstado')` |
| Rta RRHH | **Escribir un valor personalizado** → *expresión* `outputs('Respuesta')` |
| Fecha RRHH | *expresión* `utcNow()` |
| Comentarios RRHH | *expresión* `outputs('Comentario')` |

**Todos los demás campos, vacíos.** No toques `DatosMAIA`: MAIA agrega solo al historial lo que se respondió por mail.

Cuando el coordinador aprueba, el Estado pasa a `pendiente_rrhh`, el flujo salta de nuevo y le manda la aprobación a RR.HH.

## 9. Avisarle a quien pidió

Debajo de la condición **EsCoordinador**: **Office 365 Outlook → Enviar un correo electrónico (V2)**. Nombre: **AvisoPersona**
- Para: contenido dinámico **Título** del desencadenador (puede figurar como **Empleado**; es el mail de la persona)
- Asunto (*expresión*):
  ```
  concat('Tu solicitud de ',triggerOutputs()?['body/TipoSolicitud'],': ',if(equals(outputs('NuevoEstado'),'aprobada'),'autorizada',if(equals(outputs('NuevoEstado'),'rechazada'),'rechazada','aprobada por tu coordinador, falta RR.HH.')))
  ```
- Cuerpo: `Fechas:` + las expresiones de Desde y Hasta del paso 4, `Comentario:` + **Salidas** de **Comentario**, y `El detalle está en MAIA, solapa Fuera de oficina. Si fue rechazada, la podés corregir y reenviar desde ahí.`

Guardá y pasá el **Comprobador de flujo**: tiene que dar sin errores.

## 10. Activar en MAIA

En **Cfg Fuera de oficina → Aprobación y avisos**, tildar las dos:
- **Avisar por campanita y por mail**
- **Quien aprueba recibe un mail de aprobación de Power Automate**

Así, a quien aprueba MAIA le avisa solo por la campanita (el mail lo manda el flujo). Lo que se resuelve desde MAIA y las cancelaciones las avisa MAIA; lo que se resuelve desde el mail lo avisa el flujo.

## Permisos de la lista (antes de habilitar "Nueva solicitud" a todos)

MAIA **lee** la lista con la cuenta de cada persona (el sitio es un grupo privado: quien no tenga acceso no puede ver sus días). Para **escribir**, lo recomendado es el flujo de escritura (`OOO - flujo de escritura.md`): MAIA le pide cada cambio al flujo y el flujo escribe con la cuenta de su dueño, así que a las personas les alcanza con **lectura** y nadie puede editar solicitudes ajenas desde SharePoint.

Si no se usa ese flujo, MAIA escribe directo con la cuenta de cada persona y hace falta dar edición:

| Opción | Qué implica |
|---|---|
| Dar edición sobre la lista a todos | Simple, pero cualquiera puede modificar desde SharePoint las solicitudes de otros, o marcarse la suya como aprobada. |
| Edición para todos **solo de lo que cada uno creó** (Configuración avanzada → permisos de nivel de elemento: leer todo, editar lo propio), y a coordinadores y RR.HH. un permiso sobre la lista que les deje editar todo (Diseño) | Nadie toca lo ajeno. Cada uno todavía podría editar su propia fila desde SharePoint; queda en el historial de versiones. Las filas del formulario viejo las creó el flujo, así que esas solo las podrían cancelar coordinadores o RR.HH. |

Los permisos los cambia quien administra el sitio. Después de cambiarlos, probar con una persona que no sea miembro: abrir Fuera de oficina en MAIA.

## Si algo falla

| Síntoma | Revisar |
|---|---|
| No salta | La condición del desencadenador, la lista elegida y que la fila tenga `Estado` con `pendiente_…`. Puede tardar unos minutos. |
| Falla **Cambios** | El control de versiones de la lista (paso 0). |
| Siempre termina en **EsNovedad** | En la ejecución, mirá la salida de **Cambios** y elegí desde el contenido dinámico "Ha cambiado la columna: Estado". |
| Falla **Datos** | La columna `DatosMAIA` tiene que ser de texto sin formato. |
| Falla **Aprobacion** | Que `aprobadores` tenga mails válidos de la organización. |
| Falla **Actualizar** | Que la cuenta dueña del flujo pueda editar la lista. |
