USE POC_DW_Recuperaciones;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'stg') EXEC(N'CREATE SCHEMA stg');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dw') EXEC(N'CREATE SCHEMA dw');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'etl') EXEC(N'CREATE SCHEMA etl');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'audit') EXEC(N'CREATE SCHEMA audit');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'bi') EXEC(N'CREATE SCHEMA bi');
GO

IF OBJECT_ID(N'audit.LoteCarga', N'U') IS NULL
CREATE TABLE audit.LoteCarga
(
    LoteId              uniqueidentifier NOT NULL CONSTRAINT PK_LoteCarga PRIMARY KEY,
    Proceso             varchar(100) NOT NULL,
    FechaInicio         datetime2(0) NOT NULL CONSTRAINT DF_LoteCarga_Inicio DEFAULT SYSUTCDATETIME(),
    FechaFin            datetime2(0) NULL,
    Estado              varchar(20) NOT NULL CONSTRAINT DF_LoteCarga_Estado DEFAULT 'INICIADO',
    FilasRecibidas      int NOT NULL CONSTRAINT DF_LoteCarga_Recibidas DEFAULT 0,
    FilasCargadas       int NOT NULL CONSTRAINT DF_LoteCarga_Cargadas DEFAULT 0,
    FilasRechazadas     int NOT NULL CONSTRAINT DF_LoteCarga_Rechazadas DEFAULT 0,
    Mensaje             nvarchar(2000) NULL,
    CONSTRAINT CK_LoteCarga_Estado CHECK (Estado IN ('INICIADO','PROCESANDO','COMPLETADO','ERROR'))
);
GO

IF OBJECT_ID(N'stg.IndicadorRecuperaciones', N'U') IS NULL
CREATE TABLE stg.IndicadorRecuperaciones
(
    StagingId               bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_stg_Indicador PRIMARY KEY,
    LoteId                  uniqueidentifier NOT NULL,
    FechaSnapshot           date NULL,
    FechaCierre             date NULL,
    CodigoAgencia           varchar(20) NULL,
    Agencia                 nvarchar(100) NULL,
    Region                  nvarchar(100) NULL,
    CodigoAnalista          varchar(20) NULL,
    Analista                nvarchar(250) NULL,
    CodigoCartera           varchar(50) NULL,
    NumeroCreditos          int NULL,
    NumeroClientesCierre    int NULL,
    NumeroClientesActual    int NULL,
    TipoCambio              decimal(19,6) NULL,
    SaldoCapitalCierre      decimal(19,4) NULL,
    SaldoCapitalActual      decimal(19,4) NULL,
    Mora8Cierre             decimal(19,4) NULL,
    Mora8Actual             decimal(19,4) NULL,
    Mora15Cierre            decimal(19,4) NULL,
    Mora15Actual            decimal(19,4) NULL,
    Mora30Cierre            decimal(19,4) NULL,
    Mora30Actual            decimal(19,4) NULL,
    Mora60Cierre            decimal(19,4) NULL,
    Mora60Actual            decimal(19,4) NULL,
    Mora90Cierre            decimal(19,4) NULL,
    Mora90Actual            decimal(19,4) NULL,
    Mora120Cierre           decimal(19,4) NULL,
    Mora120Actual           decimal(19,4) NULL,
    MoraTotalCierre         decimal(19,4) NULL,
    MoraTotalActual         decimal(19,4) NULL,
    FechaCorteImpacto       date NULL,
    SaldoCorteImpacto       decimal(19,4) NULL,
    SaldoFechaImpacto       decimal(19,4) NULL,
    LiberadoImpacto         decimal(19,4) NULL,
    EsValido                bit NULL,
    MotivoRechazo           nvarchar(1000) NULL,
    FechaRecepcion          datetime2(0) NOT NULL CONSTRAINT DF_stg_Indicador_Recepcion DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_stg_Indicador_Lote FOREIGN KEY (LoteId) REFERENCES audit.LoteCarga(LoteId)
);
GO

IF OBJECT_ID(N'dw.DimFecha', N'U') IS NULL
CREATE TABLE dw.DimFecha
(
    FechaKey        int NOT NULL CONSTRAINT PK_DimFecha PRIMARY KEY,
    Fecha           date NOT NULL CONSTRAINT UQ_DimFecha_Fecha UNIQUE,
    Anio            smallint NOT NULL,
    Trimestre       tinyint NOT NULL,
    Mes             tinyint NOT NULL,
    NombreMes       varchar(15) NOT NULL,
    Dia             tinyint NOT NULL,
    DiaSemana       tinyint NOT NULL,
    NombreDia       varchar(15) NOT NULL,
    EsFinMes        bit NOT NULL
);
GO

IF OBJECT_ID(N'dw.DimAgencia', N'U') IS NULL
CREATE TABLE dw.DimAgencia
(
    AgenciaKey      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimAgencia PRIMARY KEY,
    CodigoAgencia   varchar(20) NOT NULL,
    Agencia         nvarchar(100) NOT NULL,
    Region          nvarchar(100) NOT NULL CONSTRAINT DF_DimAgencia_Region DEFAULT N'NO INFORMADA',
    EsActivo        bit NOT NULL CONSTRAINT DF_DimAgencia_Activo DEFAULT 1,
    FechaActualizacion datetime2(0) NOT NULL CONSTRAINT DF_DimAgencia_Fecha DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_DimAgencia_Codigo UNIQUE (CodigoAgencia)
);
GO

IF OBJECT_ID(N'dw.DimAnalista', N'U') IS NULL
CREATE TABLE dw.DimAnalista
(
    AnalistaKey     int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimAnalista PRIMARY KEY,
    CodigoAnalista  varchar(20) NOT NULL,
    Analista        nvarchar(250) NOT NULL,
    EsActivo        bit NOT NULL CONSTRAINT DF_DimAnalista_Activo DEFAULT 1,
    FechaActualizacion datetime2(0) NOT NULL CONSTRAINT DF_DimAnalista_Fecha DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_DimAnalista_Codigo UNIQUE (CodigoAnalista)
);
GO

IF OBJECT_ID(N'dw.DimCartera', N'U') IS NULL
CREATE TABLE dw.DimCartera
(
    CarteraKey      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimCartera PRIMARY KEY,
    CodigoCartera   varchar(50) NOT NULL,
    Cartera         nvarchar(100) NOT NULL,
    EsActivo        bit NOT NULL CONSTRAINT DF_DimCartera_Activo DEFAULT 1,
    FechaActualizacion datetime2(0) NOT NULL CONSTRAINT DF_DimCartera_Fecha DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_DimCartera_Codigo UNIQUE (CodigoCartera)
);
GO

IF NOT EXISTS (SELECT 1 FROM dw.DimAgencia WHERE CodigoAgencia = 'DESCONOCIDO')
    INSERT dw.DimAgencia(CodigoAgencia, Agencia, Region) VALUES ('DESCONOCIDO', N'DESCONOCIDA', N'NO INFORMADA');
IF NOT EXISTS (SELECT 1 FROM dw.DimAnalista WHERE CodigoAnalista = 'DESCONOCIDO')
    INSERT dw.DimAnalista(CodigoAnalista, Analista) VALUES ('DESCONOCIDO', N'DESCONOCIDO');
IF NOT EXISTS (SELECT 1 FROM dw.DimCartera WHERE CodigoCartera = '000')
    INSERT dw.DimCartera(CodigoCartera, Cartera) VALUES ('000', N'TODAS / NO INFORMADA');
GO

IF OBJECT_ID(N'dw.FactRecuperacionSnapshot', N'U') IS NULL
CREATE TABLE dw.FactRecuperacionSnapshot
(
    RecuperacionSnapshotKey bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_FactRecuperacion PRIMARY KEY,
    FechaKey               int NOT NULL,
    FechaCierreKey         int NOT NULL,
    AgenciaKey             int NOT NULL,
    AnalistaKey            int NOT NULL,
    CarteraKey             int NOT NULL,
    FechaCorteImpacto      date NULL,
    NumeroCreditos         int NOT NULL,
    NumeroClientesCierre   int NOT NULL,
    NumeroClientesActual   int NOT NULL,
    TipoCambio             decimal(19,6) NULL,
    SaldoCapitalCierre     decimal(19,4) NOT NULL,
    SaldoCapitalActual     decimal(19,4) NOT NULL,
    Mora8Cierre            decimal(19,4) NOT NULL,
    Mora8Actual            decimal(19,4) NOT NULL,
    Mora15Cierre           decimal(19,4) NOT NULL,
    Mora15Actual           decimal(19,4) NOT NULL,
    Mora30Cierre           decimal(19,4) NOT NULL,
    Mora30Actual           decimal(19,4) NOT NULL,
    Mora60Cierre           decimal(19,4) NOT NULL,
    Mora60Actual           decimal(19,4) NOT NULL,
    Mora90Cierre           decimal(19,4) NOT NULL,
    Mora90Actual           decimal(19,4) NOT NULL,
    Mora120Cierre          decimal(19,4) NOT NULL,
    Mora120Actual          decimal(19,4) NOT NULL,
    MoraTotalCierre        decimal(19,4) NOT NULL,
    MoraTotalActual        decimal(19,4) NOT NULL,
    SaldoCorteImpacto      decimal(19,4) NOT NULL,
    SaldoFechaImpacto      decimal(19,4) NOT NULL,
    LiberadoImpacto        decimal(19,4) NOT NULL,
    LoteId                 uniqueidentifier NOT NULL,
    FechaCarga             datetime2(0) NOT NULL CONSTRAINT DF_FactRecuperacion_Carga DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Fact_Fecha FOREIGN KEY (FechaKey) REFERENCES dw.DimFecha(FechaKey),
    CONSTRAINT FK_Fact_FechaCierre FOREIGN KEY (FechaCierreKey) REFERENCES dw.DimFecha(FechaKey),
    CONSTRAINT FK_Fact_Agencia FOREIGN KEY (AgenciaKey) REFERENCES dw.DimAgencia(AgenciaKey),
    CONSTRAINT FK_Fact_Analista FOREIGN KEY (AnalistaKey) REFERENCES dw.DimAnalista(AnalistaKey),
    CONSTRAINT FK_Fact_Cartera FOREIGN KEY (CarteraKey) REFERENCES dw.DimCartera(CarteraKey),
    CONSTRAINT FK_Fact_Lote FOREIGN KEY (LoteId) REFERENCES audit.LoteCarga(LoteId),
    CONSTRAINT UQ_Fact_Grano UNIQUE (FechaKey, FechaCierreKey, AgenciaKey, AnalistaKey, CarteraKey),
    CONSTRAINT CK_Fact_Conteos CHECK (NumeroCreditos >= 0 AND NumeroClientesCierre >= 0 AND NumeroClientesActual >= 0)
);
GO

CREATE INDEX IX_FactRecuperacion_AgenciaFecha ON dw.FactRecuperacionSnapshot(AgenciaKey, FechaKey)
INCLUDE (AnalistaKey, CarteraKey, SaldoCapitalActual, Mora15Actual, Mora30Actual, Mora60Actual);
GO

