/*
    Ejecutar únicamente si 01_CreateModel.sql se ejecutó desde SSMS y creó
    accidentalmente los objetos del laboratorio dentro de master.
    El script solo elimina objetos con los nombres exactos de este proyecto.
*/
USE master;
GO

IF OBJECT_ID(N'dw.FactRecuperacionSnapshot', N'U') IS NOT NULL
    DROP TABLE dw.FactRecuperacionSnapshot;
IF OBJECT_ID(N'stg.IndicadorRecuperaciones', N'U') IS NOT NULL
    DROP TABLE stg.IndicadorRecuperaciones;
IF OBJECT_ID(N'dw.DimFecha', N'U') IS NOT NULL
    DROP TABLE dw.DimFecha;
IF OBJECT_ID(N'dw.DimAgencia', N'U') IS NOT NULL
    DROP TABLE dw.DimAgencia;
IF OBJECT_ID(N'dw.DimAnalista', N'U') IS NOT NULL
    DROP TABLE dw.DimAnalista;
IF OBJECT_ID(N'dw.DimCartera', N'U') IS NOT NULL
    DROP TABLE dw.DimCartera;
IF OBJECT_ID(N'audit.LoteCarga', N'U') IS NOT NULL
    DROP TABLE audit.LoteCarga;
GO

IF EXISTS (SELECT 1 FROM sys.schemas WHERE name=N'bi') EXEC(N'DROP SCHEMA bi');
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name=N'etl') EXEC(N'DROP SCHEMA etl');
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name=N'stg') EXEC(N'DROP SCHEMA stg');
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name=N'dw') EXEC(N'DROP SCHEMA dw');
IF EXISTS (SELECT 1 FROM sys.schemas WHERE name=N'audit') EXEC(N'DROP SCHEMA audit');
GO

SELECT DB_NAME() AS BaseRevisada,
       CASE WHEN OBJECT_ID(N'dw.DimAgencia', N'U') IS NULL THEN 'LIMPIEZA OK' ELSE 'REVISAR' END AS Resultado;
GO
