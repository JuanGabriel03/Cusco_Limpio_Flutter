<div align="center">

<img src="assets/images/icono_cusco_limpio.png" alt="Icono de Cusco Limpio" width="112">

# Cusco Limpio

**Reportes ciudadanos, atención municipal y rutas de recolección en la provincia del Cusco**

![Flutter](https://img.shields.io/badge/Flutter-Android-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Auth%20%C2%B7%20PostgreSQL%20%C2%B7%20Storage-18654A?logo=supabase&logoColor=white)
![Versión](https://img.shields.io/badge/Versi%C3%B3n-8.6-176B52)
[![Verificación Flutter](https://github.com/JuanGabriel03/Cusco_Limpio_Flutter/actions/workflows/flutter_ci.yml/badge.svg?branch=main)](https://github.com/JuanGabriel03/Cusco_Limpio_Flutter/actions/workflows/flutter_ci.yml)

[Flujo de atención](#flujo) · [Rutas y horarios](#rutas) · [Instalación](#instalar) · [Supabase](#backend) · [Pruebas](#pruebas) · [Demostración](#demo)

</div>

## 1. ¿Qué problema resuelve?

Un vecino encuentra residuos acumulados en una esquina. Puede tomar una foto y avisar dónde están, pero ¿cómo sabe quién atenderá el problema o si ya se recogieron?

**Cusco Limpio** reúne en una misma ficha la ubicación del problema, la fotografía inicial, la brigada responsable, los cambios de estado y la evidencia de la limpieza. La municipalidad puede contrastar el antes y el después antes de cerrar el caso. El ciudadano consulta el resultado sin tener que crear otro reporte.

La aplicación distingue **la recolección habitual de los vecinos** de **la atención de incidencias puntuales**. Si un reporte cae cerca de un recorrido existente, el sistema sugiere aprovecharlo. La municipalidad conserva la decisión de asignar el trabajo.

> Proyecto académico funcional orientado a Android. No es un servicio oficial de las municipalidades. Los circuitos y horarios del catálogo son referencias del proyecto, no un registro de la posición de camiones en tiempo real.

### Qué cambió desde la primera versión

| Antes | Ahora · versión 8.6 |
|---|---|
| Cuentas y reportes almacenados en un solo dispositivo | Supabase Auth, perfiles en PostgreSQL y datos compartidos según los permisos de cada sesión. |
| El reporte se consultaba en una lista local | La app muestra el registro cuando Supabase confirma su creación, carga las imágenes en segundo plano y escucha cambios del servidor. |
| Tres recorridos ilustrativos unidos por segmentos | 26 circuitos de referencia con geometría por calles y 234 accesos numerados en ocho distritos. |
| La atención se marcaba desde una pantalla | La brigada envía una fotografía y una nota. La municipalidad verifica la evidencia y decide el cierre. |
| Los puntos nuevos se añadían al recorrido de ejemplo | Se propone la ruta cercana del distrito sin cambiar el circuito habitual ni asignar automáticamente al personal. |

## 2. Perfiles y responsabilidades

| Perfil | Pantalla de inicio | ¿Qué puede hacer? |
|---|---|---|
| **Ciudadano** | Inicio | Registrar una incidencia, adjuntar la foto, ubicar el punto, consultar el mapa, revisar sus reportes, estados y horarios. |
| **Municipalidad** | Panel municipal | Revisar los casos de su distrito, asignar una brigada, gestionar circuitos y paradas, comprobar la evidencia, cerrar o rechazar un reporte según corresponda. |
| **Recolector** | Mi jornada | Consultar tareas de su brigada, ver la dirección y la fotografía inicial, iniciar la atención y enviar evidencia del trabajo realizado. |
| **Administrador** | Panel admin | Consultar indicadores generales, revisar perfiles, gestionar accesos, roles, distritos y membresías de brigada. Las invitaciones y otras operaciones administrativas requieren servicios de servidor. |

**La cuenta administrativa gestiona el acceso; la municipalidad coordina el trabajo diario.** El registro público corresponde al ciudadano. El perfil y la brigada no se eligen libremente al iniciar sesión. Una cuenta de recolector necesita una membresía activa para ver las tareas de su equipo.

<a id="flujo"></a>
## 3. Flujo de atención de un reporte

```mermaid
flowchart TD
    A["Ciudadano: ubicación, descripción y foto"] --> B["Pendiente"]
    B --> C{"Revisión municipal"}
    C -->|No procede| D["Rechazado"]
    C -->|Asigna brigada| E["Asignado"]
    E --> F["Recolector: En atención"]
    F --> G["Foto del resultado y nota de trabajo"]
    G --> H["Por verificar"]
    H --> I{"¿La municipalidad acepta la evidencia?"}
    I -->|Sí| J["Solucionado"]
    I -->|Falta evidencia válida| K["Se mantiene abierto para revisión"]
    K --> H
```

| Estado en la app | Código en la base de datos | Qué significa |
|---|---|---|
| Pendiente | `pending` | Se registró el reporte y falta asignar una brigada. |
| Asignado | `assigned` | La municipalidad eligió un equipo responsable. |
| En atención | `in_progress` | El recolector inició el trabajo. |
| Por verificar | `verifying` | El recolector presentó la evidencia de la visita. Falta la revisión municipal. |
| Solucionado | `resolved` | La municipalidad revisó la atención y confirmó el cierre. |
| Rechazado | `rejected` | La municipalidad descartó la incidencia. No equivale a una limpieza realizada. |

La pantalla del recolector pide una fotografía de **hasta 10 MB** y una descripción del trabajo de **al menos 10 caracteres**. El envío no cierra el reporte. Para marcarlo como solucionado, la municipalidad debe poder abrir la evidencia y confirmar la revisión.

### Ejemplo: acumulación de bolsas en San Jerónimo

1. El ciudadano selecciona el distrito, marca la esquina y registra la incidencia con una foto.
2. La municipalidad abre la ficha y compara el punto con sus circuitos disponibles. Si corresponde, asigna la brigada sugerida; también puede elegir otra.
3. El recolector entra a **Mis puntos**, abre la tarea, revisa la referencia y comienza la atención.
4. Tras retirar las bolsas, adjunta la foto del lugar limpio y describe el trabajo. El estado pasa a **Por verificar**.
5. La municipalidad compara las imágenes, revisa el historial y confirma el cierre. El ciudadano puede consultar **Solucionado** en su reporte.

## 4. Registro, ubicación y seguimiento

- **Registro y acceso:** correo y contraseña, confirmación según la configuración de Auth, recuperación de contraseña y consulta del perfil activo.
- **Nuevo reporte:** fotografía de cámara o galería, tipo de residuo, descripción, distrito, dirección y coordenadas. La aplicación genera el título a partir del tipo y la referencia.
- **Ubicación:** permite buscar una dirección, elegir una sugerencia, usar el botón de GPS o marcar manualmente un punto. Si la referencia es aproximada, se puede ajustar el marcador antes de enviar.
- **Seguimiento:** la ficha muestra el identificador, la fecha, la prioridad, la brigada, el historial disponible y las fotografías que la cuenta tiene permiso de consultar.
- **Actualización:** al iniciar sesión o volver a la aplicación se vuelven a solicitar datos. Además de las suscripciones a cambios, hay una recarga de respaldo cada 30 segundos. La latencia depende de la conexión y de la configuración de Supabase.

Si el servidor registra el reporte pero falla la carga de la foto, la app informa del problema. **Revisa primero el historial antes de volver a enviar el mismo caso** para evitar duplicados.

<a id="rutas"></a>
## 5. Rutas por calles y horarios

### Dos vistas para el recolector

| En **Mis puntos** | Qué aparece en el mapa |
|---|---|
| **Ruta de recolección habitual** | Circuito asignado a la brigada, paradas numeradas, distancia y horario. La línea naranja sigue las calles. Los marcadores morados identifican incidencias cercanas asignadas, sin alterar el orden habitual. |
| **Incidencias asignadas** | Tareas específicas que la municipalidad encargó al equipo. Con dos o más ubicaciones se puede pedir un recorrido entre ellas. |

La opción **Ver todos los puntos** encuadra paradas y desvíos. Al tocar una parada de la lista, el mapa se acerca a su acceso en la vía. La municipalidad puede crear un circuito, añadir paradas, editar horarios, asignar una brigada y publicar el recorrido. Las referencias locales de muestra no se publican como rutas municipales.

### ¿Cómo se sugiere una brigada?

Se comparan los recorridos disponibles **del mismo distrito**. Cuando existe una geometría vial, se mide la distancia aproximada al tramo más cercano. Si falta el trazado se consideran las paradas por separado: no se inventa una calle entre ellas.

La regla inicial considera cercanos los puntos a **300 m** o menos en el grupo urbano y a **500 m** o menos en Ccorca, Poroy y Saylla. Son umbrales configurables de proximidad, no distancia de conducción. Si el punto queda fuera del umbral, se sugiere evaluar una atención extraordinaria. La sugerencia por sí sola **no cambia la brigada ni el estado**.

### Cobertura del catálogo

| Distrito | Circuitos | Paradas |
|---|---:|---:|
| Cusco | 4 | 36 |
| Ccorca | 2 | 18 |
| Poroy | 2 | 18 |
| San Jerónimo | 4 | 36 |
| San Sebastián | 4 | 36 |
| Santiago | 4 | 36 |
| Saylla | 2 | 18 |
| Wanchaq | 4 | 36 |
| **Total** | **26** | **234** |

Consulta el [detalle por sector, horario y distancia](HORARIOS_Y_CIRCUITOS.csv). Las rutas que ve cada usuario pueden variar según los recorridos guardados, sus permisos y su brigada.

### Horario semanal de referencia · hora de Cusco

| Días | Hora de recolección |
|---|---|
| Lunes y miércoles | De **05:00 a 06:00** |
| Martes, jueves, viernes, sábado y domingo | A las **21:00** |

El mismo calendario de referencia se aplica a los ocho distritos cuando faltan horarios completos o los registros anteriores tienen valores pendientes. Un horario municipal personalizado y completo tiene prioridad. El turno de noche solo indica la hora de inicio.

### Del punto de referencia al recorrido por calles

1. La app conserva el orden de visita y consulta el [catálogo vial](assets/roads/cusco.json) por las coordenadas de las paradas.
2. Si coincide con uno de los 26 circuitos incluidos, utiliza la línea precalculada y muestra los accesos ajustados a la vía. No cambia las coordenadas originales de los reportes.
3. Si se cambia el orden, se agregan puntos o se solicita otro recorrido, puede consultar **OSRM**. Si el servicio no devuelve un camino válido, conserva los marcadores y ofrece **Reintentar** en vez de dibujar un atajo entre manzanas.

**Ejemplo reproducible:** el circuito San Jerónimo · Suroeste del catálogo conecta nueve paradas con 72 coordenadas de trazado y mide aproximadamente 4,04 km. Se puede comprobar en el [catálogo de geometrías](assets/roads/cusco.json) y el [CSV de circuitos](HORARIOS_Y_CIRCUITOS.csv).

> La carretera calculada para un vehículo no garantiza acceso de un camión. De las 234 referencias, 13 están a más de 100 m del acceso vial mostrado; la mayor diferencia es de unos 186 m en Poroy. Los circuitos necesitan validación en campo. El sistema no optimiza el orden de las paradas, no mide el tráfico y no sigue camiones por GPS.

## 6. Arquitectura y tecnologías

```mermaid
flowchart LR
    A["App Flutter para Android"] --> B["Supabase Auth"]
    A --> C["PostgreSQL: perfiles, reportes, brigadas y circuitos"]
    A --> D["Storage: fotos y evidencias"]
    C -->|Realtime| A
    A --> E["Funciones administrativas"]
    A --> F["GPS, cámara y galería"]
    A --> G["Buscador y mapa"]
    A --> H["Catálogo vial local"]
    A -->|Recorridos sin coincidencia| I["OSRM"]
```

| Componente | Uso |
|---|---|
| Flutter y Dart | Pantallas, formularios, navegación por perfil y estado con `ChangeNotifier`. |
| Supabase Flutter | Autenticación, PostgreSQL, archivos, suscripciones Realtime y llamadas a funciones. |
| `flutter_map` y `latlong2` | Mapas, marcadores, distancias y encuadre del trazado. |
| OpenStreetMap y CARTO | Mapa base. CARTO es opcional. |
| Photon, Overpass y Geoapify | Búsqueda de calles y referencias, sugerencias y consulta de direcciones. Geoapify es opcional. |
| OSRM y `http` | Cálculo vehicular por red vial para puntos sin trazado incluido. |
| `geolocator`, `image_picker` y `path_provider` | Ubicación, captura o selección de fotos y manejo de archivos en el dispositivo. |
| `flutter_test` y GitHub Actions | Pruebas locales y verificación de los cambios del repositorio. |

### Estructura del proyecto

```text
Cusco_Limpio_Flutter/
├── lib/
│   ├── main.dart                 Pantallas, reportes, evidencias y sincronización
│   ├── auth.dart                 Sesiones, perfiles, recuperación y personal
│   ├── address_search.dart       Búsqueda de direcciones y referencias
│   ├── district_data.dart        Distritos y códigos UBIGEO
│   ├── district_routes.dart      Circuitos, paradas y persistencia en Supabase
│   ├── route_matching.dart       Cercanía del reporte al circuito
│   ├── collection_schedule.dart   Turnos y hora de Perú
│   ├── road_routing.dart         Catálogo de geometrías y consulta a OSRM
│   └── road_widgets.dart         Trazado sobre calles, horarios y reintentos
├── assets/
│   ├── data/circuitos_26.json    Referencias de las paradas
│   ├── roads/cusco.json          Trazados y accesos por la red vial
│   └── images/                   Identidad visual y recursos de la app
├── android/                      Proyecto nativo, permisos e icono
├── config/example.json           Plantilla de configuración del cliente
├── sql/                          Diagnósticos de versiones anteriores
├── test/                         Pruebas unitarias y de widgets
├── .github/workflows/            Verificación en GitHub Actions
├── HORARIOS_Y_CIRCUITOS.csv      Sectores, distancias y horarios
├── pubspec.yaml                  Versión, dependencias y recursos
└── pubspec.lock                  Versiones de dependencias resueltas
```

<a id="instalar"></a>
## 7. Instalación y ejecución en Android

**Requisitos:** Git, Flutter estable con las versiones de Dart y Flutter indicadas en [pubspec.lock](pubspec.lock), Android Studio, SDK de Android y un teléfono con depuración USB autorizada o un emulador. Esta entrega se ha preparado para Android. No se ha validado la ejecución en navegador o iOS.

### 7.1. Clonar y preparar

```powershell
git clone https://github.com/JuanGabriel03/Cusco_Limpio_Flutter.git
cd Cusco_Limpio_Flutter
flutter doctor -v
flutter pub get
flutter devices
```

Abre la raíz que contiene `pubspec.yaml`, no solo la carpeta `android`. En Windows, [EJECUTAR_EN_ANDROID.bat](EJECUTAR_EN_ANDROID.bat) comprueba el entorno, descarga dependencias y ejecuta pruebas. **No instala la aplicación por sí solo.**

### 7.2. Configurar el cliente

Si recibiste una copia de trabajo con el archivo local ya preparado, pasa al paso 7.3. El archivo no viaja a GitHub.

Un clon nuevo incluye [config/example.json](config/example.json), sin los valores de un proyecto real. Si ya tienes un archivo local, **no lo reemplaces**. Si no lo tienes, ejecuta:

```powershell
if (!(Test-Path config/local.json)) { Copy-Item config/example.json config/local.json }
notepad config/local.json
```

Completa los dos campos con los datos de cliente de tu proyecto Supabase:

| Campo | Valor |
|---|---|
| `SUPABASE_URL` | URL del proyecto al que pertenece la base de datos. |
| `SUPABASE_PUBLISHABLE_KEY` | Clave publicable del cliente de ese mismo proyecto. |

La app lee estos valores durante la compilación. El archivo local está excluido de Git; la plantilla sí se versiona. No uses una clave administrativa en la app. Si faltan los valores, la aplicación muestra instrucciones en lugar de intentar iniciar sesión.

### 7.3. Ejecutar en el celular

Ejecuta el siguiente comando desde la raíz con el emulador encendido o el teléfono conectado.

```powershell
flutter run --dart-define-from-file=config/local.json
```

Si hay varios dispositivos conectados, agrega `-d ID_DEL_DISPOSITIVO` al comando y sustituye el identificador por el que muestra `flutter devices`. En Android Studio, usa la misma opción `--dart-define-from-file=config/local.json` en **Additional run args** de la configuración Flutter.

**Variables opcionales:** `GEOAPIFY_KEY` para ampliar la búsqueda, `CARTO_BASEMAP_KEY` para el mapa de CARTO y `OSRM_BASE_URL` para seleccionar un servidor compatible con el perfil `driving`. Pueden agregarse como campos del mismo JSON. La URL base del motor de rutas no lleva barra final.

<a id="backend"></a>
## 8. Qué necesita Supabase

Este repositorio contiene el **cliente Flutter**. No es una copia de la base de datos ni un instalador completo del servidor. Si ya trabajas con el proyecto configurado de la 8.6, actualizar el código no exige recrear cuentas, restablecer contraseñas ni ejecutar SQL.

Para conectar otra instancia, revisa estos componentes antes de probar el flujo completo:

| Área | Recursos que espera el cliente |
|---|---|
| Identidad | Auth con correo y contraseña, perfiles activos en `profiles` y enlace de retorno `cuscolimpio://auth-callback` para Android. |
| Organización | `districts`, `brigades`, `brigade_members`. |
| Incidencias | `reports`, `report_photos`, `report_events`, `collection_visits`. |
| Circuitos | `collection_routes`, `collection_points`, orden de las paradas y relación con distrito y brigada. |
| Fotografías | Almacenamiento en `report-evidence` y `collection-evidence`. El cliente consulta las imágenes con enlaces temporales firmados. |
| Actualizaciones | Suscripciones a cambios de `reports`, `collection_visits`, `collection_routes` y `collection_points`. |
| Funciones administrativas | `invite-staff`, `admin-account-transition` y, solo para entornos de prueba autorizados, `provision-demo-staff`. |

Las políticas de acceso por fila y de almacenamiento deben limitar cada operación según usuario, distrito y brigada. La creación de perfiles, el historial y el cambio de estado al guardar una visita requieren las reglas correspondientes en el servidor. El [directorio SQL](sql/) contiene comprobaciones parciales; **no reconstruye** el esquema, los permisos, los datos ni las funciones.

<a id="pruebas"></a>
## 9. Pruebas e integración continua

```powershell
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter test test/roads_v86_test.dart
flutter test --coverage
```

El último comando genera `coverage/lcov.info` si termina correctamente. La carpeta de cobertura no se versiona.

| Qué se comprueba | Cómo se comprueba |
|---|---|
| Perfiles | Identificación de los cuatro roles y tratamiento de valores desconocidos. |
| Reportes | Conservación de campos, distinción de casos de prueba, títulos y referencias sin duplicar. |
| Direcciones | Comportamiento del buscador y referencias manuales. |
| Proximidad | Distancia a tramos, límites por distrito y ausencia de conexiones ficticias cuando falta el trazado. |
| Circuitos | Carga de 26 geometrías, orden de 234 accesos y descarte de recorridos antiguos cuando se mueven paradas. |
| Horarios | Cobertura de la semana, hora de Perú, conservación de horarios propios y diseño en pantalla angosta. |

La preparación 8.6 para GitHub pasó **34 pruebas locales** (31 de la versión 8.6 y tres de compatibilidad con el modelo actual). Algunas usan datos de ejemplo: no verifican permisos reales del servidor. La autenticación, las fotografías, la sincronización entre teléfonos y la instalación del APK deben comprobarse aparte.

El [workflow de Flutter](.github/workflows/flutter_ci.yml) se ejecuta en cambios y solicitudes de integración dirigidas a `main`. Instala Flutter, resuelve dependencias, revisa el formato de forma no bloqueante, analiza el código y ejecuta las pruebas. El resultado de cada commit se consulta en [Actions](https://github.com/JuanGabriel03/Cusco_Limpio_Flutter/actions).

<a id="demo"></a>
## 10. Guion de demostración y pruebas manuales

Usa cuentas de prueba autorizadas de la **misma jurisdicción**, una brigada activa, un circuito asignado y fotografías sin datos personales. No muestres correos, claves ni sesiones en la proyección.

| Paso | Perfil y acción | Resultado que se debe observar |
|---:|---|---|
| 1 | Ciudadano: registra un reporte con foto y ubicación cerca de una parada en San Jerónimo. | El caso aparece como pendiente. Anota su identificador para seguirlo desde las otras cuentas. |
| 2 | Municipalidad: busca el caso por su referencia, revisa la sugerencia y asigna la brigada. | El caso pasa a asignado. La sugerencia no realiza el cambio por sí sola. |
| 3 | Recolector: abre **Mis puntos**, alterna entre las incidencias asignadas y el recorrido habitual. | Se distinguen las tareas y el circuito por calles. Si el caso está cerca, aparece también como marcador adicional. |
| 4 | Recolector: inicia la atención, toma la foto final y escribe qué trabajo hizo. | El reporte queda por verificar, no cerrado. |
| 5 | Municipalidad: revisa ambas fotografías y confirma la solución. | El ciudadano puede ver el estado final y consultar el historial disponible. |
| 6 | Administrador: revisa el perfil y la brigada del recolector. | Se comprueba la separación entre la administración de accesos y la operación municipal. |

**Prueba de contraste:** repite el caso con una ubicación alejada del circuito. Debe cambiar la sugerencia de proximidad, no el responsable ni el recorrido habitual. Intenta también verificar un caso sin evidencia visible: la pantalla municipal no debe permitir cerrarlo como solucionado.

## 11. Problemas frecuentes

| Síntoma | Qué revisar primero |
|---|---|
| La app pide configurar Supabase | Verifica que exista `config/local.json` y que hayas usado `--dart-define-from-file` al ejecutar. Reinicia la ejecución después de modificar las variables. |
| La sesión se crea pero no abre el panel correcto | Revisa el perfil activo, el rol, el distrito y los permisos de lectura de esa cuenta. |
| El recolector no ve un circuito | Comprueba que su membresía esté activa y que la ruta esté asignada a su brigada. Ver un ejemplo local no equivale a tener una ruta municipal asignada. |
| El marcador no coincide con la puerta | Confirma el punto sobre el mapa. Una dirección aproximada o un acceso vehicular no equivale necesariamente a la entrada del predio. |
| Faltan cambios de otro dispositivo | Comprueba la red, la configuración de Realtime y la visibilidad de la fila para la cuenta actual. |
| Se ve la ficha, pero no la imagen | Revisa la carga del archivo, la ruta en Storage y los permisos del usuario antes de repetir el registro. |

## 12. Privacidad, límites y próximos pasos

Las fotografías y coordenadas pueden identificar personas o domicilios. Evita incluir rostros, placas, documentos o interiores. La búsqueda y el cálculo de rutas no incluidas pueden enviar texto o coordenadas a servicios cartográficos externos. El mapa de fondo, la sincronización y las fotografías remotas requieren conexión.

No publiques contraseñas, archivos de firma, archivos de configuración local, claves de servidor ni listados de cuentas. Las variables compiladas forman parte del cliente: separarlas de Git **no las convierte en secretos**. Los permisos efectivos deben comprobarse en el servidor.

Antes de un uso municipal real quedan cuatro tareas prioritarias:

- Validar los accesos y sentidos de circulación con cada brigada, sobre todo donde la referencia original queda lejos de la vía.
- Mantener migraciones completas y reproducibles del servidor, con pruebas de permisos entre distritos.
- Probar el recorrido completo en dos dispositivos Android, incluyendo pérdidas de conexión y fallos al subir fotos.
- Acordar con las municipalidades los horarios, las rutas autorizadas y los plazos de conservación de evidencias.

## 13. Fuentes y créditos

- Desarrollo: [Flutter](https://docs.flutter.dev/) · [Dart](https://dart.dev/guides) · [Supabase para Flutter](https://supabase.com/docs/guides/getting-started/quickstarts/flutter) · [GitHub Actions](https://docs.github.com/actions).
- Cartografía: [flutter_map](https://pub.dev/packages/flutter_map) · [OpenStreetMap](https://www.openstreetmap.org/copyright) · [CARTO](https://carto.com/).
- Direcciones y recorrido: [Photon](https://github.com/komoot/photon) · [Overpass](https://wiki.openstreetmap.org/wiki/Overpass_API) · [Geoapify](https://www.geoapify.com/) · [OSRM](https://project-osrm.org/).
- Datos viales © colaboradores de OpenStreetMap. Las geometrías derivadas a partir de estos datos se distribuyen bajo [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Esta atribución corresponde a los datos cartográficos, no establece una licencia para todo el software.
- Contexto institucional: [Ministerio del Ambiente del Perú](https://www.gob.pe/minam). Su inclusión como referencia no implica patrocinio ni integración con sistemas públicos.

---

<div align="center">

**Cusco Limpio · Cusco, Perú · 2026**
Proyecto académico de desarrollo de software · Flutter para Android

</div>
