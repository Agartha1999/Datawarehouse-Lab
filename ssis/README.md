# Proyecto SSIS pendiente

Crear una solución `DW_Recuperaciones.sln` y un proyecto de Integration Services `ETL_Recuperaciones` cuando Visual Studio 2022 y la extensión **SQL Server Integration Services Projects 2022** estén instalados.

## Paquete sugerido: `CargaIndicadorRecuperaciones.dtsx`

1. Execute SQL Task: generar `User::LoteId` y ejecutar `etl.usp_IniciarLote`.
2. Data Flow Task: ejecutar la consulta/procedimiento fuente con parámetros y cargar staging con Fast Load.
3. Execute SQL Task: ejecutar `etl.usp_CargarIndicadorRecuperaciones`.
4. Execute SQL Task: conciliación entre origen, staging, cargadas y rechazadas.
5. Event Handlers: registrar el error y notificar sin ocultar el fallo del job.

Usar parámetros de proyecto para servidor fuente, servidor DW, base, timeout y ambiente. Las contraseñas no deben guardarse en el repositorio; usar catálogo SSISDB, proxy de SQL Server Agent o un almacén de secretos autorizado.
