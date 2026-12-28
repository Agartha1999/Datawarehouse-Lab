USE POC_DW_Recuperaciones;
GO

CREATE OR ALTER PROCEDURE etl.usp_IniciarLote
    @LoteId uniqueidentifier,
    @Proceso varchar(100) = 'INDICADOR_RECUPERACIONES'
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM audit.LoteCarga WHERE LoteId = @LoteId)
        INSERT audit.LoteCarga(LoteId, Proceso) VALUES (@LoteId, @Proceso);
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_CargarIndicadorRecuperaciones
    @LoteId uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Recibidas int = 0, @Cargadas int = 0, @Rechazadas int = 0;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM audit.LoteCarga WITH (UPDLOCK, HOLDLOCK) WHERE LoteId = @LoteId)
            THROW 51000, 'El lote no fue iniciado en audit.LoteCarga.', 1;

        UPDATE audit.LoteCarga SET Estado = 'PROCESANDO', Mensaje = NULL WHERE LoteId = @LoteId;

        SELECT @Recibidas = COUNT(*) FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId;

        UPDATE S
        SET EsValido = CASE WHEN V.Motivo IS NULL THEN 1 ELSE 0 END,
            MotivoRechazo = V.Motivo
        FROM stg.IndicadorRecuperaciones S
        CROSS APPLY
        (
            SELECT NULLIF(CONCAT(
                CASE WHEN S.FechaSnapshot IS NULL THEN 'FechaSnapshot requerida; ' END,
                CASE WHEN S.FechaCierre IS NULL THEN 'FechaCierre requerida; ' END,
                CASE WHEN NULLIF(LTRIM(RTRIM(S.CodigoAgencia)), '') IS NULL THEN 'CodigoAgencia requerido; ' END,
                CASE WHEN NULLIF(LTRIM(RTRIM(S.CodigoAnalista)), '') IS NULL THEN 'CodigoAnalista requerido; ' END,
                CASE WHEN ISNULL(S.NumeroCreditos, 0) < 0 OR ISNULL(S.NumeroClientesActual, 0) < 0 THEN 'Conteos negativos; ' END,
                CASE WHEN ISNULL(S.SaldoCapitalActual, 0) < 0 THEN 'Saldo actual negativo; ' END
            ), '') AS Motivo
        ) V
        WHERE S.LoteId = @LoteId;

        SELECT @Rechazadas = COUNT(*) FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 0;

        ;WITH Fechas AS
        (
            SELECT FechaSnapshot AS Fecha FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 1
            UNION
            SELECT FechaCierre FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 1
        )
        INSERT dw.DimFecha(FechaKey, Fecha, Anio, Trimestre, Mes, NombreMes, Dia, DiaSemana, NombreDia, EsFinMes)
        SELECT CONVERT(int, CONVERT(char(8), F.Fecha, 112)), F.Fecha, YEAR(F.Fecha), DATEPART(QUARTER, F.Fecha),
               MONTH(F.Fecha), DATENAME(MONTH, F.Fecha), DAY(F.Fecha), DATEPART(WEEKDAY, F.Fecha),
               DATENAME(WEEKDAY, F.Fecha), IIF(F.Fecha = EOMONTH(F.Fecha), 1, 0)
        FROM Fechas F
        WHERE NOT EXISTS (SELECT 1 FROM dw.DimFecha D WHERE D.Fecha = F.Fecha);

        MERGE dw.DimAgencia AS T
        USING
        (
            SELECT CodigoAgencia, MAX(COALESCE(NULLIF(Agencia, N''), N'NO INFORMADA')) Agencia,
                   MAX(COALESCE(NULLIF(Region, N''), N'NO INFORMADA')) Region
            FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 1 GROUP BY CodigoAgencia
        ) S ON T.CodigoAgencia = S.CodigoAgencia
        WHEN MATCHED AND (T.Agencia <> S.Agencia OR T.Region <> S.Region)
            THEN UPDATE SET Agencia = S.Agencia, Region = S.Region, FechaActualizacion = SYSUTCDATETIME()
        WHEN NOT MATCHED THEN INSERT(CodigoAgencia, Agencia, Region) VALUES(S.CodigoAgencia, S.Agencia, S.Region);

        MERGE dw.DimAnalista AS T
        USING
        (
            SELECT CodigoAnalista, MAX(COALESCE(NULLIF(Analista, N''), N'NO INFORMADO')) Analista
            FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 1 GROUP BY CodigoAnalista
        ) S ON T.CodigoAnalista = S.CodigoAnalista
        WHEN MATCHED AND T.Analista <> S.Analista
            THEN UPDATE SET Analista = S.Analista, FechaActualizacion = SYSUTCDATETIME()
        WHEN NOT MATCHED THEN INSERT(CodigoAnalista, Analista) VALUES(S.CodigoAnalista, S.Analista);

        MERGE dw.DimCartera AS T
        USING
        (
            SELECT COALESCE(NULLIF(CodigoCartera, ''), '000') CodigoCartera
            FROM stg.IndicadorRecuperaciones WHERE LoteId = @LoteId AND EsValido = 1
            GROUP BY COALESCE(NULLIF(CodigoCartera, ''), '000')
        ) S ON T.CodigoCartera = S.CodigoCartera
        WHEN NOT MATCHED THEN INSERT(CodigoCartera, Cartera) VALUES(S.CodigoCartera, S.CodigoCartera);

        ;WITH Fuente AS
        (
            SELECT
                CONVERT(int, CONVERT(char(8), S.FechaSnapshot, 112)) FechaKey,
                CONVERT(int, CONVERT(char(8), S.FechaCierre, 112)) FechaCierreKey,
                A.AgenciaKey, N.AnalistaKey, C.CarteraKey, S.FechaCorteImpacto,
                ISNULL(S.NumeroCreditos,0) NumeroCreditos,
                ISNULL(S.NumeroClientesCierre,0) NumeroClientesCierre,
                ISNULL(S.NumeroClientesActual,0) NumeroClientesActual,
                S.TipoCambio,
                ISNULL(S.SaldoCapitalCierre,0) SaldoCapitalCierre, ISNULL(S.SaldoCapitalActual,0) SaldoCapitalActual,
                ISNULL(S.Mora8Cierre,0) Mora8Cierre, ISNULL(S.Mora8Actual,0) Mora8Actual,
                ISNULL(S.Mora15Cierre,0) Mora15Cierre, ISNULL(S.Mora15Actual,0) Mora15Actual,
                ISNULL(S.Mora30Cierre,0) Mora30Cierre, ISNULL(S.Mora30Actual,0) Mora30Actual,
                ISNULL(S.Mora60Cierre,0) Mora60Cierre, ISNULL(S.Mora60Actual,0) Mora60Actual,
                ISNULL(S.Mora90Cierre,0) Mora90Cierre, ISNULL(S.Mora90Actual,0) Mora90Actual,
                ISNULL(S.Mora120Cierre,0) Mora120Cierre, ISNULL(S.Mora120Actual,0) Mora120Actual,
                ISNULL(S.MoraTotalCierre,0) MoraTotalCierre, ISNULL(S.MoraTotalActual,0) MoraTotalActual,
                ISNULL(S.SaldoCorteImpacto,0) SaldoCorteImpacto, ISNULL(S.SaldoFechaImpacto,0) SaldoFechaImpacto,
                ISNULL(S.LiberadoImpacto,0) LiberadoImpacto
            FROM stg.IndicadorRecuperaciones S
            JOIN dw.DimAgencia A ON A.CodigoAgencia = S.CodigoAgencia
            JOIN dw.DimAnalista N ON N.CodigoAnalista = S.CodigoAnalista
            JOIN dw.DimCartera C ON C.CodigoCartera = COALESCE(NULLIF(S.CodigoCartera,''),'000')
            WHERE S.LoteId = @LoteId AND S.EsValido = 1
        )
        MERGE dw.FactRecuperacionSnapshot AS T
        USING Fuente S
        ON T.FechaKey=S.FechaKey AND T.FechaCierreKey=S.FechaCierreKey AND T.AgenciaKey=S.AgenciaKey
           AND T.AnalistaKey=S.AnalistaKey AND T.CarteraKey=S.CarteraKey
        WHEN MATCHED THEN UPDATE SET
            FechaCorteImpacto=S.FechaCorteImpacto, NumeroCreditos=S.NumeroCreditos,
            NumeroClientesCierre=S.NumeroClientesCierre, NumeroClientesActual=S.NumeroClientesActual,
            TipoCambio=S.TipoCambio, SaldoCapitalCierre=S.SaldoCapitalCierre, SaldoCapitalActual=S.SaldoCapitalActual,
            Mora8Cierre=S.Mora8Cierre, Mora8Actual=S.Mora8Actual, Mora15Cierre=S.Mora15Cierre, Mora15Actual=S.Mora15Actual,
            Mora30Cierre=S.Mora30Cierre, Mora30Actual=S.Mora30Actual, Mora60Cierre=S.Mora60Cierre, Mora60Actual=S.Mora60Actual,
            Mora90Cierre=S.Mora90Cierre, Mora90Actual=S.Mora90Actual, Mora120Cierre=S.Mora120Cierre, Mora120Actual=S.Mora120Actual,
            MoraTotalCierre=S.MoraTotalCierre, MoraTotalActual=S.MoraTotalActual,
            SaldoCorteImpacto=S.SaldoCorteImpacto, SaldoFechaImpacto=S.SaldoFechaImpacto,
            LiberadoImpacto=S.LiberadoImpacto, LoteId=@LoteId, FechaCarga=SYSUTCDATETIME()
        WHEN NOT MATCHED THEN INSERT
        (FechaKey,FechaCierreKey,AgenciaKey,AnalistaKey,CarteraKey,FechaCorteImpacto,NumeroCreditos,
         NumeroClientesCierre,NumeroClientesActual,TipoCambio,SaldoCapitalCierre,SaldoCapitalActual,
         Mora8Cierre,Mora8Actual,Mora15Cierre,Mora15Actual,Mora30Cierre,Mora30Actual,Mora60Cierre,Mora60Actual,
         Mora90Cierre,Mora90Actual,Mora120Cierre,Mora120Actual,MoraTotalCierre,MoraTotalActual,
         SaldoCorteImpacto,SaldoFechaImpacto,LiberadoImpacto,LoteId)
        VALUES
        (S.FechaKey,S.FechaCierreKey,S.AgenciaKey,S.AnalistaKey,S.CarteraKey,S.FechaCorteImpacto,S.NumeroCreditos,
         S.NumeroClientesCierre,S.NumeroClientesActual,S.TipoCambio,S.SaldoCapitalCierre,S.SaldoCapitalActual,
         S.Mora8Cierre,S.Mora8Actual,S.Mora15Cierre,S.Mora15Actual,S.Mora30Cierre,S.Mora30Actual,S.Mora60Cierre,S.Mora60Actual,
         S.Mora90Cierre,S.Mora90Actual,S.Mora120Cierre,S.Mora120Actual,S.MoraTotalCierre,S.MoraTotalActual,
         S.SaldoCorteImpacto,S.SaldoFechaImpacto,S.LiberadoImpacto,@LoteId);

        SET @Cargadas = @@ROWCOUNT;
        UPDATE audit.LoteCarga
        SET FechaFin=SYSUTCDATETIME(), Estado='COMPLETADO', FilasRecibidas=@Recibidas,
            FilasCargadas=@Cargadas, FilasRechazadas=@Rechazadas,
            Mensaje=IIF(@Rechazadas > 0, N'Lote completado con filas rechazadas.', N'Lote completado.')
        WHERE LoteId=@LoteId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        UPDATE audit.LoteCarga SET FechaFin=SYSUTCDATETIME(), Estado='ERROR', Mensaje=ERROR_MESSAGE() WHERE LoteId=@LoteId;
        THROW;
    END CATCH;
END;
GO

