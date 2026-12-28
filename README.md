# Data Warehouse de Recuperaciones — laboratorio POC

## Objetivo y resultado

Construimos una prueba de concepto para aprender cómo integrar información de Recuperaciones, conservar cortes históricos y consumir indicadores con Power BI. Utilizamos un CSV con dos registros simulados, una base SQL Server y un paquete SSIS desarrollado paso a paso en Visual Studio. El paquete terminó correctamente, la conciliación del lote coincidió y Power BI importó dos filas. La conexión real a DBCMAC y la automatización productiva quedan pendientes.

## Arquitectura y flujo

```mermaid
flowchart LR
    FUT[DBCMAC - fuente futura] -.-> ETL
    CSV[CSV simulado] --> ETL[SSIS - extracción y transformación]
    ETL --> STG[(Staging)]
    STG --> VAL[SQL - validación e integración]
    VAL --> DIM[Dimensiones]
    VAL --> FACT[(Hechos históricos)]
    DIM --> BI[Vista BI]
    FACT --> BI
    BI --> PBI[Power BI Desktop]
    ETL --> AUD[(Auditoría de lotes)]
    VAL --> AUD
```

| Etapa | Herramienta u objeto | Propósito |
|---|---|---|
| Origen | CSV simulado | Practicar con datos de ejemplo. |
| Extracción | Origen de archivo plano SSIS | Leer registros y separar columnas. |
| Transformación | Columna derivada SSIS | Adaptar tipos de datos e identificar el lote. |
| Recepción | `stg.IndicadorRecuperaciones` | Guardar filas recibidas antes de integrarlas. |
| Integración | `etl.usp_CargarIndicadorRecuperaciones` | Validar y cargar dimensiones y hechos. |
| Almacenamiento | Esquema `dw` | Conservar información por corte. |
| Auditoría | `audit.LoteCarga` | Registrar estado y cantidades de cada ejecución. |
| Consumo | `bi.vw_IndicadorRecuperaciones` | Presentar datos para análisis. |
| Visualización | Power BI Desktop | Importar indicadores y crear informes. |

## 1. Herramientas y entorno

- SQL Server Express, instancia `DESKTOP-4RQ4DMK\SQLEXPRESS`.
- SSMS para desarrollar SQL y validar información.
- Visual Studio con la extensión Microsoft SQL Server Integration Services Projects 2022+.
- Power BI Desktop para importar datos de la vista.
- Base `POC_DW_Recuperaciones`, autenticación integrada de Windows.

En otro equipo se debe utilizar el nombre de instancia que corresponda.

## 2. Construcción del Data Warehouse

Ejecutamos en SSMS los scripts siguientes, en orden:

| Script | Resultado |
|---|---|
| [00_CreateDatabase.sql](sql/deploy/00_CreateDatabase.sql) | Crea la base. |
| [01_CreateModel.sql](sql/deploy/01_CreateModel.sql) | Crea esquemas, staging, auditoría, dimensiones y hechos. |
| [02_CreateETL.sql](sql/deploy/02_CreateETL.sql) | Crea los procedimientos de inicio y carga. |
| [03_CreateBI.sql](sql/deploy/03_CreateBI.sql) | Crea la vista analítica. |
| [04_LoadSample.sql](sql/deploy/04_LoadSample.sql) | Permite practicar una carga manual desde el CSV. Revisar ruta y delimitador de fila del archivo. |
| [01_DataQuality.sql](sql/tests/01_DataQuality.sql) | Verifica unicidad, cantidades y conciliación. |

La carga manual permitió comprobar el modelo antes de incorporar SSIS.

### Esquemas

- `stg`: recepción y validación de filas por lote.
- `dw`: dimensiones y hechos.
- `etl`: procedimientos de integración.
- `audit`: seguimiento de ejecuciones.
- `bi`: vista para Power BI.

### Modelo dimensional (estrella)

```mermaid
flowchart TD
    F[DimFecha] -->|Fecha snapshot| H[FactRecuperacionSnapshot]
    F -->|Fecha cierre| H
    A[DimAgencia] --> H
    N[DimAnalista] --> H
    C[DimCartera] --> H
```

El grano es una fila por **fecha de snapshot + fecha de cierre + agencia + analista + cartera**. La fecha permite comparar cortes históricos; las demás dimensiones describen a quién corresponde la medición.

La tabla de hechos conserva saldos, montos de mora, conteos y Mora Impacto. Los porcentajes se calculan a partir de montos. En Power BI se debe seleccionar el corte que se quiere analizar, pues los saldos de diferentes snapshots no son sumables en el tiempo. Los conteos de clientes agregados también requieren validar posibles duplicidades entre grupos.

Más detalles en [MODELO_DIMENSIONAL.md](docs/MODELO_DIMENSIONAL.md).

## 3. Construcción del ETL en SSIS

Proyecto: `ssis/ETL_Recuperaciones/ETL_Recuperaciones.dtproj`. Solución: `ssis/ETL_Recuperaciones/ETL_Recuperaciones.slnx`. Paquete: [Package.dtsx](ssis/ETL_Recuperaciones/Package.dtsx).

### Flujo de control

```mermaid
flowchart TD
    I[1. Iniciar Lote - Execute SQL Task] -->|Éxito| S[2. Cargar Staging - Data Flow Task]
    S -->|Éxito| W[3. Cargar Data Warehouse - Execute SQL Task]
```

Las flechas verdes establecen el orden de ejecución y permiten avanzar después de que la tarea anterior finaliza correctamente.

### Conexiones y variable

| Elemento | Configuración |
|---|---|
| OLE DB | Microsoft OLE DB Driver for SQL Server, `DESKTOP-4RQ4DMK\SQLEXPRESS`, `POC_DW_Recuperaciones`, autenticación Windows. |
| Archivo plano | `CN_CSV_Recuperaciones_V2`, archivo `data/indicador_recuperaciones_sample.csv`. |
| CSV | Delimitado por coma, UTF-8 (65001), regional inglés de EE. UU., encabezado en primera fila, delimitadores de encabezado y filas `{CR}{LF}`. |
| Variable | `User::LoteId`, tipo `String`, ámbito `Package`. |

El identificador del lote conecta las tres tareas y permite localizar las filas de una ejecución independientemente de las cargas anteriores.

### Tarea 1 — Iniciar Lote

En Execute SQL Task, seleccionar la conexión OLE DB y la consulta:

```sql
DECLARE @LoteId uniqueidentifier = NEWID();
EXEC etl.usp_IniciarLote @LoteId = @LoteId, @Proceso = 'SSIS';
SELECT CONVERT(varchar(36), @LoteId) AS LoteId;
```

`ResultSet = Single row`. En Conjunto de resultados, asociar la posición `0` con `User::LoteId`. Así se registra la ejecución y se guarda el identificador en el paquete.

### Tarea 2 — Cargar Staging

```mermaid
flowchart TD
    CSV[Origen de archivo plano] --> D[Columna derivada: LoteId y tipos de texto]
    D --> O[Destino OLE DB: carga rápida]
    O --> S[(stg.IndicadorRecuperaciones)]
```

En Columna derivada agregamos las siguientes columnas nuevas:

| Nueva columna | Expresión SSIS |
|---|---|
| `LoteId` | `(DT_GUID)("{" + @[User::LoteId] + "}")` |
| `CodigoAgencia_SQL` | `(DT_STR,10,1252)[CodigoAgencia]` |
| `CodigoAnalista_SQL` | `(DT_STR,20,1252)[CodigoAnalista]` |
| `CodigoCartera_SQL` | `(DT_STR,50,1252)[CodigoCartera]` |
| `Agencia_SQL` | `(DT_WSTR,100)[Agencia]` |
| `Region_SQL` | `(DT_WSTR,100)[Region]` |
| `Analista_SQL` | `(DT_WSTR,250)[Analista]` |

Los códigos se adaptaron a `varchar` y los nombres a `nvarchar`. La longitud de agencia del paquete corresponde a la tabla staging existente en el laboratorio; al desplegar los scripts actualizados conviene revisar los metadatos de destino.

En Destino OLE DB seleccionamos carga rápida de tabla o vista y `[stg].[IndicadorRecuperaciones]`. Asignamos las columnas por nombre, usando las seis conversiones `_SQL` en sus destinos equivalentes. Dejamos `StagingId`, `EsValido`, `MotivoRechazo` y `FechaRecepcion` sin asignar para que SQL Server o el procedimiento ETL los completen.

### Tarea 3 — Cargar Data Warehouse

En Execute SQL Task, utilizar la conexión OLE DB y `ResultSet = None`.

```sql
DECLARE @LoteId uniqueidentifier;
SET @LoteId = CONVERT(uniqueidentifier, ?);
EXEC etl.usp_CargarIndicadorRecuperaciones @LoteId = @LoteId;
```

Asignación de parámetros: `User::LoteId`, dirección `Input`, tipo `VARCHAR`, posición `0`, tamaño `36`.

El procedimiento valida las filas del lote, crea o actualiza dimensiones y carga los hechos. Una recarga del mismo corte y combinación de dimensiones actualiza la medición existente. Los duplicados dentro del mismo lote requieren controles adicionales antes de producción.

## 4. Validación de la ejecución

Las tres tareas terminaron en verde al ejecutar con `F5`. Consultamos en SSMS:

```sql
USE POC_DW_Recuperaciones;
SELECT TOP (1) * FROM audit.LoteCarga
WHERE Proceso = 'SSIS' ORDER BY FechaInicio DESC;
SELECT * FROM dw.FactRecuperacionSnapshot;
SELECT * FROM bi.vw_IndicadorRecuperaciones;
```

| Indicador del último lote | Resultado confirmado durante la práctica |
|---|---:|
| Estado | COMPLETADO |
| Filas recibidas | 2 |
| Filas cargadas | 2 |
| Filas rechazadas | 0 |

Staging y auditoría pueden conservar varios intentos. Para examinar una ejecución concreta, filtrar por su `LoteId`.

## 5. Conexión a Power BI

En Power BI Desktop seleccionamos Obtener datos → SQL Server, servidor y base del laboratorio, modo Importar y autenticación Windows. Cargamos `bi.vw_IndicadorRecuperaciones` y confirmamos dos filas, agencias Cusco y Sicuani.

Para elaborar el informe, renombrar la tabla a `Recuperaciones` y crear estas medidas DAX por separado:

```dax
Saldo Total = SUM(Recuperaciones[SaldoCapitalActual])
Mora 60 = SUM(Recuperaciones[Mora60Actual])
% Mora 60 = DIVIDE([Mora 60], [Saldo Total], 0)
```

Agregar tarjetas de saldo y porcentaje, gráfico por agencia y segmentador de `FechaSnapshot`. Para las dos filas del 22/12/2026 esperamos saldo de S/ 1 535 000, mora 60 de S/ 71 000 y porcentaje de 4,63 %.

### ¿Qué ocurre si cerramos Visual Studio o dejamos de ejecutar SSIS?

El informe sigue funcionando con los datos que ya fueron importados. Cada componente tiene una responsabilidad independiente:

| Componente | Comportamiento |
|---|---|
| Visual Studio y SSIS | Ejecutan el ETL cuando iniciamos el paquete y actualizan el Data Warehouse. |
| SQL Server | Conserva los datos cargados de forma persistente, incluso después de cerrar Visual Studio. |
| Power BI Desktop (modo Importar) | Mantiene una copia de los datos de la última actualización y permite consultar el informe y sus filtros. |

```mermaid
flowchart LR
    A[Ejecutar paquete SSIS] --> B[Actualizar Data Warehouse en SQL Server]
    B --> C[Pulsar Actualizar en Power BI]
    C --> D[Informe con los datos del último corte]
```

Podemos cerrar Visual Studio después de que el ETL termine exitosamente. El informe seguirá mostrando los datos de la última importación. Para incorporar datos nuevos, primero ejecutamos SSIS y después actualizamos Power BI, con SQL Server disponible. Guardamos el informe en un archivo `.pbix` para conservar el modelo importado, las medidas y los visuales al cerrar Power BI. En esta POC las cargas y actualizaciones se realizan manualmente.

## 6. Errores y aprendizajes

| Problema | Solución aplicada |
|---|---|
| `:ON ERROR EXIT` en SSMS | Eliminamos la directiva de SQLCMD de los scripts. |
| Truncamiento de `DESCONOCIDO` | Ampliamos `CodigoAgencia` en los scripts actualizados. |
| Base no encontrada en LocalDB | Identificamos la instancia con `SERVERPROPERTY('ServerName')` y conectamos a SQLEXPRESS. |
| SingleRow sin enlace de resultado | Asociamos resultado `0` con `User::LoteId`. |
| Parámetros o variable no encontrados | Configuramos la asignación del parámetro `0` y seleccionamos la variable del desplegable. |
| Unicode y páginas de códigos incompatibles | Agregamos las conversiones en Columna derivada. |
| Conversión inválida a GUID | Rodeamos el identificador del lote con llaves antes de convertir a `DT_GUID`. |
| Filas adicionales y errores de fecha o monto | Normalizamos el CSV a encabezado y dos filas, eliminamos la línea vacía y ajustamos ambos delimitadores a `{CR}{LF}`. |

## 7. Estado y próximos pasos

| Entregable | Estado |
|---|---|
| Base SQL Server, staging y modelo dimensional | Completado |
| ETL visual SSIS | Ejecutado y validado |
| Auditoría y conciliación básica | Verificadas |
| Conexión e importación en Power BI | Verificada |
| Dashboard final | Pendiente de construir y guardar |
| Extracción real desde DBCMAC | Pendiente de acceso y validación funcional |
| Automatización periódica | Pendiente de implementar |

Antes de producción, confirmar las reglas de mora con Negocios, reconciliar con los reportes vigentes, definir retención y ventanas de carga, aplicar permisos de mínimo privilegio e incorporar controles y notificaciones de fallos. SQL Server Express sirvió como motor del laboratorio; para programar con SQL Server Agent y desplegar SSIS en un servidor se requiere una edición y un runtime compatibles.

