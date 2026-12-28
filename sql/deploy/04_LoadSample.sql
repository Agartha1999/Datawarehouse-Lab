USE POC_DW_Recuperaciones;
GO

DECLARE @LoteId uniqueidentifier = NEWID();
EXEC etl.usp_IniciarLote @LoteId=@LoteId, @Proceso='CSV_SIMULADO';

-- IMPORTANTE: ajustar esta ruta a la ubicación real del repositorio en el servidor SQL.
CREATE TABLE #Csv
(
    FechaSnapshot date, FechaCierre date, CodigoAgencia varchar(20), Agencia nvarchar(100), Region nvarchar(100),
    CodigoAnalista varchar(20), Analista nvarchar(250), CodigoCartera varchar(50), NumeroCreditos int,
    NumeroClientesCierre int, NumeroClientesActual int, TipoCambio decimal(19,6),
    SaldoCapitalCierre decimal(19,4), SaldoCapitalActual decimal(19,4), Mora8Cierre decimal(19,4), Mora8Actual decimal(19,4),
    Mora15Cierre decimal(19,4), Mora15Actual decimal(19,4), Mora30Cierre decimal(19,4), Mora30Actual decimal(19,4),
    Mora60Cierre decimal(19,4), Mora60Actual decimal(19,4), Mora90Cierre decimal(19,4), Mora90Actual decimal(19,4),
    Mora120Cierre decimal(19,4), Mora120Actual decimal(19,4), MoraTotalCierre decimal(19,4), MoraTotalActual decimal(19,4),
    FechaCorteImpacto date, SaldoCorteImpacto decimal(19,4), SaldoFechaImpacto decimal(19,4), LiberadoImpacto decimal(19,4)
);

BULK INSERT #Csv
FROM 'D:\Caja Cusco\DataWarehouse_Recuperaciones\data\indicador_recuperaciones_sample.csv'
WITH (FIRSTROW=2, FIELDTERMINATOR=',', ROWTERMINATOR='0x0a', CODEPAGE='65001', TABLOCK);

INSERT stg.IndicadorRecuperaciones
(
    LoteId,FechaSnapshot,FechaCierre,CodigoAgencia,Agencia,Region,CodigoAnalista,Analista,CodigoCartera,
    NumeroCreditos,NumeroClientesCierre,NumeroClientesActual,TipoCambio,SaldoCapitalCierre,SaldoCapitalActual,
    Mora8Cierre,Mora8Actual,Mora15Cierre,Mora15Actual,Mora30Cierre,Mora30Actual,Mora60Cierre,Mora60Actual,
    Mora90Cierre,Mora90Actual,Mora120Cierre,Mora120Actual,MoraTotalCierre,MoraTotalActual,FechaCorteImpacto,
    SaldoCorteImpacto,SaldoFechaImpacto,LiberadoImpacto
)
SELECT @LoteId,FechaSnapshot,FechaCierre,CodigoAgencia,Agencia,Region,CodigoAnalista,Analista,CodigoCartera,
       NumeroCreditos,NumeroClientesCierre,NumeroClientesActual,TipoCambio,SaldoCapitalCierre,SaldoCapitalActual,
       Mora8Cierre,Mora8Actual,Mora15Cierre,Mora15Actual,Mora30Cierre,Mora30Actual,Mora60Cierre,Mora60Actual,
       Mora90Cierre,Mora90Actual,Mora120Cierre,Mora120Actual,MoraTotalCierre,MoraTotalActual,FechaCorteImpacto,
       SaldoCorteImpacto,SaldoFechaImpacto,LiberadoImpacto
FROM #Csv;

EXEC etl.usp_CargarIndicadorRecuperaciones @LoteId=@LoteId;
SELECT * FROM audit.LoteCarga WHERE LoteId=@LoteId;
SELECT * FROM bi.vw_IndicadorRecuperaciones WHERE LoteId=@LoteId;
GO

