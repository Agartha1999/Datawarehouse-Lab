USE POC_DW_Recuperaciones;
GO

CREATE OR ALTER VIEW bi.vw_IndicadorRecuperaciones
AS
SELECT
    F.RecuperacionSnapshotKey,
    FS.Fecha AS FechaSnapshot,
    FC.Fecha AS FechaCierre,
    A.CodigoAgencia, A.Agencia, A.Region,
    N.CodigoAnalista, N.Analista,
    C.CodigoCartera, C.Cartera,
    F.NumeroCreditos, F.NumeroClientesCierre, F.NumeroClientesActual, F.TipoCambio,
    F.SaldoCapitalCierre, F.SaldoCapitalActual,
    F.Mora8Cierre, F.Mora8Actual, F.Mora15Cierre, F.Mora15Actual,
    F.Mora30Cierre, F.Mora30Actual, F.Mora60Cierre, F.Mora60Actual,
    F.Mora90Cierre, F.Mora90Actual, F.Mora120Cierre, F.Mora120Actual,
    F.MoraTotalCierre, F.MoraTotalActual,
    CAST(F.Mora8Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora8,
    CAST(F.Mora15Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora15,
    CAST(F.Mora30Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora30,
    CAST(F.Mora60Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora60,
    CAST(F.Mora90Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora90,
    CAST(F.Mora120Actual / NULLIF(F.SaldoCapitalActual,0) AS decimal(19,6)) AS PorcentajeMora120,
    F.FechaCorteImpacto, F.SaldoCorteImpacto, F.SaldoFechaImpacto, F.LiberadoImpacto,
    CAST(F.LiberadoImpacto / NULLIF(F.SaldoCorteImpacto,0) AS decimal(19,6)) AS AvanceImpacto,
    F.LoteId, F.FechaCarga
FROM dw.FactRecuperacionSnapshot F
JOIN dw.DimFecha FS ON FS.FechaKey=F.FechaKey
JOIN dw.DimFecha FC ON FC.FechaKey=F.FechaCierreKey
JOIN dw.DimAgencia A ON A.AgenciaKey=F.AgenciaKey
JOIN dw.DimAnalista N ON N.AnalistaKey=F.AnalistaKey
JOIN dw.DimCartera C ON C.CarteraKey=F.CarteraKey;
GO

