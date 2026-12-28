USE POC_DW_Recuperaciones;
GO

IF EXISTS
(
    SELECT FechaKey,FechaCierreKey,AgenciaKey,AnalistaKey,CarteraKey
    FROM dw.FactRecuperacionSnapshot
    GROUP BY FechaKey,FechaCierreKey,AgenciaKey,AnalistaKey,CarteraKey
    HAVING COUNT(*) > 1
)
    THROW 52000, 'DQ01: existen duplicados para el grano de la tabla de hechos.', 1;

IF EXISTS
(
    SELECT 1 FROM dw.FactRecuperacionSnapshot
    WHERE NumeroCreditos < 0 OR NumeroClientesCierre < 0 OR NumeroClientesActual < 0 OR SaldoCapitalActual < 0
)
    THROW 52001, 'DQ02: existen conteos o saldos negativos.', 1;

IF EXISTS
(
    SELECT 1 FROM audit.LoteCarga
    WHERE Estado='COMPLETADO' AND FilasRecibidas <> FilasCargadas + FilasRechazadas
)
    THROW 52002, 'DQ03: la conciliación del lote no cuadra.', 1;

SELECT 'OK' AS Resultado, COUNT(*) AS FilasHecho FROM dw.FactRecuperacionSnapshot;
GO

