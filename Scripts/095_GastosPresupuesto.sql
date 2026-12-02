/* =============================================================================
   095 · Gastos, depósitos al banco y presupuesto del año
   (espejo de Skuul: Expenses, Cash deposits, Budgets y Financial periods)

   Hasta ahora el sistema solo registraba lo que entra (cargos, pagos, cierre de caja).
   Este script agrega lo que sale y el control del efectivo:

   Tablas (schema finanza)
     tbCategoriasGasto   en qué se gasta (se administran dentro de la pantalla Gastos)
     tbGastos            cada gasto: fecha, categoría, proveedor, monto, forma de pago, factura,
                         referencia del pago y nota. Nunca se borra: se anula con motivo.
     tbCuentasBanco      cuentas del colegio donde se deposita el efectivo
     tbDepositosBanco    cada depósito: fecha, cuenta, monto, boleta y nota. Se anula con motivo.
     tbPresupuestos      monto del año por categoría de gasto (G) o por concepto de pago (I).
                         El mismo año + categoría/concepto revisa el monto que ya existe.
     tbMesesContables    meses cerrados: en un mes cerrado no se registran, cambian ni anulan
                         gastos ni depósitos. Reabrir pide motivo.
     tbEgresosHistorial  qué se hizo, quién y cuándo (gastos, depósitos, presupuesto, meses,
                         categorías y cuentas).

   Efectivo sin depositar = pagos en efectivo no anulados − gastos pagados en efectivo − depósitos.
   Como en Skuul, registrar un gasto en efectivo o un depósito mayor que ese saldo pide confirmar
   (el saldo de arranque puede estar incompleto).

   Cambia (misma firma):
     finanza.PR_Finanza_EstadoResultados (@Anio, @Mes): ahora es un estado de resultados con
       ingresos cobrados por concepto, gastos reales por categoría y el resultado del mes; agrega
       la columna Tipo (Ingreso · Gasto · Total · Resultado · Informativo). Descuentos, cuentas
       pendientes y morosos siguen como filas informativas. Se quitó "Ingresos Netos"
       (restaba los descuentos a lo cobrado, que ya viene con el descuento aplicado).

   Permisos (seguridad.tbPantallas + tbRolesPantallas, por nombre de rol):
     Gastos                 ver gastos, categorías y meses        admin, contador, consulta
     Registrar gastos       registrar, corregir y anular gastos;
                            administrar categorías                admin, contador
     Depósitos al banco     ver depósitos y efectivo vs depositado admin, contador, cajero, consulta
     Registrar depósitos    registrar depósitos                    admin, contador, cajero
     Administrar depósitos  anular depósitos y cuentas del banco   admin, contador
     Presupuesto            ver presupuesto y ejecución            admin, contador, director, consulta
     Editar presupuesto     escribir, revisar y quitar montos      admin, contador
     Cerrar mes contable    cerrar y reabrir meses                 admin (como en Skuul)
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ───────────────────────────── Tablas ───────────────────────────── */

IF OBJECT_ID('finanza.tbCategoriasGasto') IS NULL
CREATE TABLE finanza.tbCategoriasGasto (
    Cga_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCategoriasGasto PRIMARY KEY,
    Cga_Codigo          nvarchar(10)  NULL,
    Cga_Nombre          nvarchar(80)  NOT NULL,
    Cga_Descripcion     nvarchar(200) NULL,
    Cga_EsActiva        bit           NOT NULL CONSTRAINT DF_tbCategoriasGasto_EsActiva DEFAULT (1),
    Cga_UsuarioRegistra int           NULL,
    Cga_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbCategoriasGasto_Fecha DEFAULT (SYSDATETIME()),
    Cga_UsuarioModifica int           NULL,
    Cga_FechaModifica   datetime2(0)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbCategoriasGasto_Nombre')
    CREATE UNIQUE INDEX UX_tbCategoriasGasto_Nombre ON finanza.tbCategoriasGasto (Cga_Nombre);
GO

IF OBJECT_ID('finanza.tbCuentasBanco') IS NULL
CREATE TABLE finanza.tbCuentasBanco (
    Cba_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCuentasBanco PRIMARY KEY,
    Cba_Banco           nvarchar(80)  NOT NULL,
    Cba_Numero          nvarchar(40)  NOT NULL,
    Cba_Nombre          nvarchar(80)  NULL,
    Cba_EsActiva        bit           NOT NULL CONSTRAINT DF_tbCuentasBanco_EsActiva DEFAULT (1),
    Cba_UsuarioRegistra int           NULL,
    Cba_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbCuentasBanco_Fecha DEFAULT (SYSDATETIME()),
    Cba_UsuarioModifica int           NULL,
    Cba_FechaModifica   datetime2(0)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbCuentasBanco_BancoNumero')
    CREATE UNIQUE INDEX UX_tbCuentasBanco_BancoNumero ON finanza.tbCuentasBanco (Cba_Banco, Cba_Numero);
GO

IF OBJECT_ID('finanza.tbGastos') IS NULL
CREATE TABLE finanza.tbGastos (
    Gas_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbGastos PRIMARY KEY,
    Cga_Id              int            NOT NULL CONSTRAINT FK_tbGastos_Categoria REFERENCES finanza.tbCategoriasGasto (Cga_Id),
    Fpa_Id              int            NOT NULL CONSTRAINT FK_tbGastos_FormaPago REFERENCES finanza.tbFormasPago (Fpa_Id),
    Gas_Fecha           date           NOT NULL,
    Gas_Monto           decimal(18,2)  NOT NULL CONSTRAINT CK_tbGastos_Monto CHECK (Gas_Monto > 0),
    Gas_Descripcion     nvarchar(255)  NOT NULL,
    Gas_Proveedor       nvarchar(150)  NULL,
    Gas_Factura         nvarchar(50)   NULL,
    Gas_Referencia      nvarchar(100)  NULL,
    Gas_Nota            nvarchar(2000) NULL,
    Gas_EsAnulado       bit            NOT NULL CONSTRAINT DF_tbGastos_EsAnulado DEFAULT (0),
    Gas_MotivoAnulacion nvarchar(300)  NULL,
    Gas_FechaAnulacion  datetime2(0)   NULL,
    Gas_UsuarioAnula    int            NULL,
    Gas_UsuarioRegistra int            NULL,
    Gas_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbGastos_Fecha DEFAULT (SYSDATETIME()),
    Gas_UsuarioModifica int            NULL,
    Gas_FechaModifica   datetime2(0)   NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbGastos_Fecha')
    CREATE INDEX IX_tbGastos_Fecha ON finanza.tbGastos (Gas_Fecha) INCLUDE (Gas_Monto, Cga_Id, Fpa_Id, Gas_EsAnulado);
GO

IF OBJECT_ID('finanza.tbDepositosBanco') IS NULL
CREATE TABLE finanza.tbDepositosBanco (
    Dep_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbDepositosBanco PRIMARY KEY,
    Cba_Id              int            NOT NULL CONSTRAINT FK_tbDepositosBanco_Cuenta REFERENCES finanza.tbCuentasBanco (Cba_Id),
    Dep_Fecha           date           NOT NULL,
    Dep_Monto           decimal(18,2)  NOT NULL CONSTRAINT CK_tbDepositosBanco_Monto CHECK (Dep_Monto > 0),
    Dep_Referencia      nvarchar(100)  NOT NULL,
    Dep_Nota            nvarchar(2000) NULL,
    Dep_EsAnulado       bit            NOT NULL CONSTRAINT DF_tbDepositosBanco_EsAnulado DEFAULT (0),
    Dep_MotivoAnulacion nvarchar(300)  NULL,
    Dep_FechaAnulacion  datetime2(0)   NULL,
    Dep_UsuarioAnula    int            NULL,
    Dep_UsuarioRegistra int            NULL,
    Dep_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbDepositosBanco_Fecha DEFAULT (SYSDATETIME())
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbDepositosBanco_Fecha')
    CREATE INDEX IX_tbDepositosBanco_Fecha ON finanza.tbDepositosBanco (Dep_Fecha) INCLUDE (Dep_Monto, Cba_Id, Dep_EsAnulado);
GO

IF OBJECT_ID('finanza.tbPresupuestos') IS NULL
CREATE TABLE finanza.tbPresupuestos (
    Pre_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPresupuestos PRIMARY KEY,
    Pre_Anio            int            NOT NULL CONSTRAINT CK_tbPresupuestos_Anio CHECK (Pre_Anio BETWEEN 2000 AND 2100),
    Pre_Tipo            char(1)        NOT NULL CONSTRAINT CK_tbPresupuestos_Tipo CHECK (Pre_Tipo IN ('G', 'I')),
    Cga_Id              int            NULL CONSTRAINT FK_tbPresupuestos_Categoria REFERENCES finanza.tbCategoriasGasto (Cga_Id),
    Cpa_Id              int            NULL CONSTRAINT FK_tbPresupuestos_Concepto REFERENCES finanza.tbConceptosPago (Cpa_Id),
    Pre_Monto           decimal(18,2)  NOT NULL CONSTRAINT CK_tbPresupuestos_Monto CHECK (Pre_Monto >= 0),
    Pre_Nota            nvarchar(1000) NULL,
    Pre_UsuarioRegistra int            NULL,
    Pre_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbPresupuestos_Fecha DEFAULT (SYSDATETIME()),
    Pre_UsuarioModifica int            NULL,
    Pre_FechaModifica   datetime2(0)   NULL,
    CONSTRAINT CK_tbPresupuestos_Destino CHECK ((Pre_Tipo = 'G' AND Cga_Id IS NOT NULL AND Cpa_Id IS NULL)
                                             OR (Pre_Tipo = 'I' AND Cpa_Id IS NOT NULL AND Cga_Id IS NULL))
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Gasto')
    CREATE UNIQUE INDEX UX_tbPresupuestos_Gasto ON finanza.tbPresupuestos (Pre_Anio, Cga_Id) WHERE Pre_Tipo = 'G';
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Ingreso')
    CREATE UNIQUE INDEX UX_tbPresupuestos_Ingreso ON finanza.tbPresupuestos (Pre_Anio, Cpa_Id) WHERE Pre_Tipo = 'I';
GO

IF OBJECT_ID('finanza.tbMesesContables') IS NULL
CREATE TABLE finanza.tbMesesContables (
    Mco_Anio              int           NOT NULL,
    Mco_Mes               int           NOT NULL CONSTRAINT CK_tbMesesContables_Mes CHECK (Mco_Mes BETWEEN 1 AND 12),
    Mco_EstaCerrado       bit           NOT NULL,
    Mco_FechaCierre       datetime2(0)  NULL,
    Mco_UsuarioCierra     int           NULL,
    Mco_FechaReapertura   datetime2(0)  NULL,
    Mco_UsuarioReabre     int           NULL,
    Mco_MotivoReapertura  nvarchar(300) NULL,
    CONSTRAINT PK_tbMesesContables PRIMARY KEY (Mco_Anio, Mco_Mes)
);
GO

IF OBJECT_ID('finanza.tbEgresosHistorial') IS NULL
CREATE TABLE finanza.tbEgresosHistorial (
    Ehi_Id        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEgresosHistorial PRIMARY KEY,
    Ehi_Entidad   varchar(20)    NOT NULL,   -- gasto · deposito · presupuesto · mes · categoria · cuenta
    Ehi_EntidadId int            NOT NULL,
    Ehi_Accion    varchar(20)    NOT NULL,   -- registrado · corregido · anulado · creado · revisado · quitado · cerrado · reabierto
    Ehi_Detalle   nvarchar(1000) NULL,
    Usu_Id        int            NULL,
    Ehi_Fecha     datetime2(0)   NOT NULL CONSTRAINT DF_tbEgresosHistorial_Fecha DEFAULT (SYSDATETIME())
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbEgresosHistorial_Entidad')
    CREATE INDEX IX_tbEgresosHistorial_Entidad ON finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId);
GO

/* Categorías de arranque (como las cuentas por defecto de Skuul); se pueden cambiar en la pantalla. */
INSERT INTO finanza.tbCategoriasGasto (Cga_Codigo, Cga_Nombre, Cga_Descripcion)
SELECT x.Codigo, x.Nombre, x.Descripcion
FROM (VALUES
    (N'6100', N'Sueldos y salarios',             N'Planilla del personal docente y administrativo, aguinaldos y décimo cuarto mes.'),
    (N'6150', N'Aportes patronales',             N'IHSS, RAP, INFOP y otros aportes del colegio como empleador.'),
    (N'6200', N'Servicios básicos',              N'Energía eléctrica, agua, teléfono e internet.'),
    (N'6300', N'Mantenimiento y reparaciones',   N'Reparaciones del edificio, mobiliario y equipo.'),
    (N'6400', N'Materiales didácticos',          N'Material para clases, laboratorios y biblioteca.'),
    (N'6450', N'Papelería y oficina',            N'Papel, tinta, útiles y suministros de oficina.'),
    (N'6500', N'Limpieza',                       N'Productos y servicios de limpieza.'),
    (N'6600', N'Alquileres',                     N'Alquiler de locales, equipo o transporte.'),
    (N'6700', N'Impuestos y tasas',              N'Impuestos municipales, tasas y permisos.'),
    (N'6750', N'Comisiones bancarias',           N'Cargos y comisiones del banco.'),
    (N'6800', N'Actividades y eventos',          N'Graduaciones, actos cívicos, deportes y celebraciones.'),
    (N'6900', N'Otros gastos',                   N'Lo que no cabe en otra categoría.')
) x (Codigo, Nombre, Descripcion)
WHERE NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasGasto c WHERE c.Cga_Nombre = x.Nombre);
GO

/* ───────────────────────────── Funciones ───────────────────────────── */

-- Forma de pago "Efectivo" (por su nombre; 1 si no la encuentra).
CREATE OR ALTER FUNCTION finanza.FN_FormaPagoEfectivo ()
RETURNS int
AS
BEGIN
    RETURN ISNULL((SELECT TOP (1) Fpa_Id FROM finanza.tbFormasPago
                   WHERE Fpa_Descripcion LIKE N'Efectivo%' AND ISNULL(Fpa_EsEliminado, 0) = 0
                   ORDER BY Fpa_Id), 1);
END
GO

-- "L 1,234.56"
CREATE OR ALTER FUNCTION finanza.FN_Lempiras (@Monto decimal(18,2))
RETURNS nvarchar(40)
AS
BEGIN
    RETURN N'L ' + FORMAT(ISNULL(@Monto, 0), 'N2', 'en-US');
END
GO

-- 1 si el mes de esa fecha está cerrado.
CREATE OR ALTER FUNCTION finanza.FN_MesContableCerrado (@Fecha date)
RETURNS bit
AS
BEGIN
    RETURN ISNULL((SELECT Mco_EstaCerrado FROM finanza.tbMesesContables
                   WHERE Mco_Anio = YEAR(@Fecha) AND Mco_Mes = MONTH(@Fecha)), 0);
END
GO

-- Efectivo cobrado − gastos en efectivo − depositado, hasta una fecha (incluida).
-- Se pueden excluir un gasto o un depósito (para corregirlos sin contarlos dos veces).
CREATE OR ALTER FUNCTION finanza.FN_EfectivoSinDepositar (@Hasta date, @ExcluirGasId int, @ExcluirDepId int)
RETURNS decimal(18,2)
AS
BEGIN
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();
    DECLARE @Limite datetime2(0) = DATEADD(DAY, 1, CAST(@Hasta AS datetime2(0)));
    RETURN
        ISNULL((SELECT SUM(p.Pag_MontoTotal) FROM finanza.tbPagos p
                WHERE p.Fpa_Id = @Efectivo AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
                  AND p.Pag_FechaPago < @Limite), 0)
      - ISNULL((SELECT SUM(g.Gas_Monto) FROM finanza.tbGastos g
                WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha <= @Hasta
                  AND (@ExcluirGasId IS NULL OR g.Gas_Id <> @ExcluirGasId)), 0)
      - ISNULL((SELECT SUM(d.Dep_Monto) FROM finanza.tbDepositosBanco d
                WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha <= @Hasta
                  AND (@ExcluirDepId IS NULL OR d.Dep_Id <> @ExcluirDepId)), 0);
END
GO

/* ───────────────────────────── Categorías ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_CategoriasGasto_Listar
    @Anio int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 SET @Anio = YEAR(app.FN_AhoraHonduras());

    SELECT c.Cga_Id, c.Cga_Codigo, c.Cga_Nombre, c.Cga_Descripcion, c.Cga_EsActiva,
           ISNULL(a.Cantidad, 0) AS GastosAnio,
           CAST(ISNULL(a.Monto, 0) AS decimal(18,2)) AS MontoAnio,
           ISNULL(t.Cantidad, 0) AS GastosTotal
    FROM finanza.tbCategoriasGasto c
    OUTER APPLY (SELECT COUNT(*) AS Cantidad, SUM(g.Gas_Monto) AS Monto FROM finanza.tbGastos g
                 WHERE g.Cga_Id = c.Cga_Id AND g.Gas_EsAnulado = 0
                   AND g.Gas_Fecha >= DATEFROMPARTS(@Anio, 1, 1) AND g.Gas_Fecha < DATEFROMPARTS(@Anio + 1, 1, 1)) a
    OUTER APPLY (SELECT COUNT(*) AS Cantidad FROM finanza.tbGastos g WHERE g.Cga_Id = c.Cga_Id) t
    ORDER BY c.Cga_EsActiva DESC, ISNULL(c.Cga_Codigo, N'zzz'), c.Cga_Nombre;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_CategoriasGasto_Guardar
    @Cga_Id      int = 0,
    @Codigo      nvarchar(10) = NULL,
    @Nombre      nvarchar(80) = NULL,
    @Descripcion nvarchar(200) = NULL,
    @EsActiva    bit = 1,
    @Usuario     int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Codigo = NULLIF(LTRIM(RTRIM(@Codigo)), N'');
    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Cga_Id = ISNULL(@Cga_Id, 0);

    IF @Nombre IS NULL THROW 50090, N'Escriba el nombre de la categoría.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbCategoriasGasto WHERE Cga_Nombre = @Nombre AND Cga_Id <> @Cga_Id)
        THROW 50090, N'Ya existe una categoría con ese nombre.', 1;
    IF @Cga_Id > 0 AND NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasGasto WHERE Cga_Id = @Cga_Id)
        THROW 50090, N'La categoría no existe.', 1;

    BEGIN TRAN;
    IF @Cga_Id = 0
    BEGIN
        INSERT INTO finanza.tbCategoriasGasto (Cga_Codigo, Cga_Nombre, Cga_Descripcion, Cga_EsActiva, Cga_UsuarioRegistra)
        VALUES (@Codigo, @Nombre, @Descripcion, ISNULL(@EsActiva, 1), @Usuario);
        SET @Cga_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('categoria', @Cga_Id, 'creado', N'Categoría «' + @Nombre + N'»', @Usuario);
    END
    ELSE
    BEGIN
        DECLARE @Antes nvarchar(80), @ActivaAntes bit;
        SELECT @Antes = Cga_Nombre, @ActivaAntes = Cga_EsActiva FROM finanza.tbCategoriasGasto WITH (UPDLOCK) WHERE Cga_Id = @Cga_Id;
        UPDATE finanza.tbCategoriasGasto
        SET Cga_Codigo = @Codigo, Cga_Nombre = @Nombre, Cga_Descripcion = @Descripcion, Cga_EsActiva = ISNULL(@EsActiva, 1),
            Cga_UsuarioModifica = @Usuario, Cga_FechaModifica = SYSDATETIME()
        WHERE Cga_Id = @Cga_Id;
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('categoria', @Cga_Id, 'revisado',
                N'Categoría «' + @Nombre + N'»'
                + CASE WHEN @Antes <> @Nombre THEN N' (antes «' + @Antes + N'»)' ELSE N'' END
                + CASE WHEN @ActivaAntes <> ISNULL(@EsActiva, 1) THEN CASE WHEN ISNULL(@EsActiva, 1) = 1 THEN N'; se activó' ELSE N'; se desactivó' END ELSE N'' END,
                @Usuario);
    END
    COMMIT;

    SELECT @Cga_Id AS Id, CAST('guardado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

/* ───────────────────────────── Gastos ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_Gastos_Listar
    @Desde  date,
    @Hasta  date,
    @Cga_Id int = NULL,
    @Fpa_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde THROW 50090, N'Elija un rango de fechas válido.', 1;

    SELECT g.Gas_Id, g.Gas_Fecha, g.Gas_Monto, g.Gas_Descripcion, g.Gas_Proveedor, g.Gas_Factura, g.Gas_Referencia, g.Gas_Nota,
           g.Cga_Id, c.Cga_Nombre AS Categoria, c.Cga_Codigo AS CategoriaCodigo,
           g.Fpa_Id, f.Fpa_Descripcion AS FormaPago,
           CAST(CASE WHEN g.Fpa_Id = finanza.FN_FormaPagoEfectivo() THEN 1 ELSE 0 END AS bit) AS EsEfectivo,
           g.Gas_EsAnulado, g.Gas_MotivoAnulacion, g.Gas_FechaAnulacion, ua.Usu_Name AS UsuarioAnula,
           ur.Usu_Name AS UsuarioRegistra, g.Gas_FechaRegistra,
           um.Usu_Name AS UsuarioModifica, g.Gas_FechaModifica,
           finanza.FN_MesContableCerrado(g.Gas_Fecha) AS MesCerrado
    FROM finanza.tbGastos g
    JOIN finanza.tbCategoriasGasto c ON c.Cga_Id = g.Cga_Id
    JOIN finanza.tbFormasPago f ON f.Fpa_Id = g.Fpa_Id
    LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = g.Gas_UsuarioRegistra
    LEFT JOIN seguridad.tbUsuarios um ON um.Usu_Id = g.Gas_UsuarioModifica
    LEFT JOIN seguridad.tbUsuarios ua ON ua.Usu_Id = g.Gas_UsuarioAnula
    WHERE g.Gas_Fecha BETWEEN @Desde AND @Hasta
      AND (@Cga_Id IS NULL OR g.Cga_Id = @Cga_Id)
      AND (@Fpa_Id IS NULL OR g.Fpa_Id = @Fpa_Id)
    ORDER BY g.Gas_Fecha DESC, g.Gas_Id DESC;
END
GO

-- Indicadores de la pantalla: gastado en el mes, el mes anterior y el año, y la categoría principal del año.
CREATE OR ALTER PROCEDURE finanza.PR_Gastos_Resumen
    @Hoy date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Hoy IS NULL SET @Hoy = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @IniMes date = DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1);
    DECLARE @IniAnt date = DATEADD(MONTH, -1, @IniMes);
    DECLARE @IniAnio date = DATEFROMPARTS(YEAR(@Hoy), 1, 1);

    DECLARE @Mes decimal(18,2), @Ant decimal(18,2), @Anio decimal(18,2), @NMes int;
    SELECT @Mes  = SUM(CASE WHEN Gas_Fecha >= @IniMes THEN Gas_Monto END),
           @NMes = COUNT(CASE WHEN Gas_Fecha >= @IniMes THEN 1 END),
           @Ant  = SUM(CASE WHEN Gas_Fecha >= @IniAnt AND Gas_Fecha < @IniMes THEN Gas_Monto END),
           @Anio = SUM(CASE WHEN Gas_Fecha >= @IniAnio THEN Gas_Monto END)
    FROM finanza.tbGastos
    WHERE Gas_EsAnulado = 0 AND Gas_Fecha >= (CASE WHEN @IniAnt < @IniAnio THEN @IniAnt ELSE @IniAnio END) AND Gas_Fecha <= @Hoy;

    SELECT CAST(ISNULL(@Mes, 0) AS decimal(18,2))  AS GastadoMes,
           ISNULL(@NMes, 0)                         AS CantidadMes,
           CAST(ISNULL(@Ant, 0) AS decimal(18,2))  AS GastadoMesAnterior,
           CAST(ISNULL(@Anio, 0) AS decimal(18,2)) AS GastadoAnio,
           top1.Cga_Nombre                          AS CategoriaPrincipal,
           CAST(ISNULL(top1.Monto, 0) AS decimal(18,2)) AS CategoriaPrincipalMonto,
           CAST(CASE WHEN ISNULL(@Anio, 0) = 0 THEN 0 ELSE ISNULL(top1.Monto, 0) * 100.0 / @Anio END AS decimal(9,1)) AS CategoriaPrincipalPct,
           finanza.FN_EfectivoSinDepositar(@Hoy, NULL, NULL) AS EfectivoSinDepositar
    FROM (SELECT 1 AS x) uno
    OUTER APPLY (SELECT TOP (1) c.Cga_Nombre, SUM(g.Gas_Monto) AS Monto
                 FROM finanza.tbGastos g JOIN finanza.tbCategoriasGasto c ON c.Cga_Id = g.Cga_Id
                 WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @IniAnio AND g.Gas_Fecha <= @Hoy
                 GROUP BY c.Cga_Nombre ORDER BY SUM(g.Gas_Monto) DESC) top1;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Gastos_Guardar
    @Gas_Id      int = 0,
    @Cga_Id      int,
    @Fpa_Id      int,
    @Fecha       date,
    @Monto       decimal(18,2),
    @Descripcion nvarchar(255),
    @Proveedor   nvarchar(150) = NULL,
    @Factura     nvarchar(50) = NULL,
    @Referencia  nvarchar(100) = NULL,
    @Nota        nvarchar(2000) = NULL,
    @Confirmado  bit = 0,
    @Usuario     int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Gas_Id = ISNULL(@Gas_Id, 0);
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Proveedor = NULLIF(LTRIM(RTRIM(@Proveedor)), N'');
    SET @Factura = NULLIF(LTRIM(RTRIM(@Factura)), N'');
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();

    IF @Descripcion IS NULL THROW 50090, N'Escriba qué se compró o pagó.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50090, N'El monto debe ser mayor que cero.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;
    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del gasto.', 1;
    IF @Fecha > @Hoy THROW 50090, N'Un gasto no puede tener fecha futura.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND ISNULL(Fpa_EsEliminado, 0) = 0)
        THROW 50090, N'Elija con qué se pagó.', 1;
    IF @Fpa_Id <> @Efectivo AND @Referencia IS NULL
        THROW 50090, N'Agregue la referencia del pago (número de cheque, transferencia o voucher de tarjeta).', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1
        THROW 50090, N'Ese mes está cerrado: no se pueden registrar ni cambiar gastos con esa fecha.', 1;

    DECLARE @Antes TABLE (Cga_Id int, Fpa_Id int, Gas_Fecha date, Gas_Monto decimal(18,2), Gas_Descripcion nvarchar(255),
                          Gas_Proveedor nvarchar(150), Gas_Factura nvarchar(50), Gas_Referencia nvarchar(100), Gas_Nota nvarchar(2000), Gas_EsAnulado bit);
    IF @Gas_Id > 0
    BEGIN
        INSERT INTO @Antes SELECT Cga_Id, Fpa_Id, Gas_Fecha, Gas_Monto, Gas_Descripcion, Gas_Proveedor, Gas_Factura, Gas_Referencia, Gas_Nota, Gas_EsAnulado
        FROM finanza.tbGastos WHERE Gas_Id = @Gas_Id;
        IF NOT EXISTS (SELECT 1 FROM @Antes) THROW 50090, N'El gasto no existe.', 1;
        IF EXISTS (SELECT 1 FROM @Antes WHERE Gas_EsAnulado = 1) THROW 50090, N'El gasto está anulado: no se puede corregir.', 1;
        IF EXISTS (SELECT 1 FROM @Antes WHERE finanza.FN_MesContableCerrado(Gas_Fecha) = 1)
            THROW 50090, N'El mes de ese gasto está cerrado: no se puede corregir.', 1;
    END

    -- Categoría activa (al corregir se puede dejar la misma aunque se haya desactivado).
    IF NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasGasto WHERE Cga_Id = @Cga_Id
                   AND (Cga_EsActiva = 1 OR EXISTS (SELECT 1 FROM @Antes a WHERE a.Cga_Id = @Cga_Id)))
        THROW 50090, N'Elija en qué se gastó (una categoría activa).', 1;

    -- Pagado en efectivo y mayor que el efectivo sin depositar: pedir confirmación (como en Skuul).
    IF @Fpa_Id = @Efectivo AND ISNULL(@Confirmado, 0) = 0
    BEGIN
        DECLARE @Caja decimal(18,2) = finanza.FN_EfectivoSinDepositar(@Hoy, NULLIF(@Gas_Id, 0), NULL);
        IF @Monto > @Caja
        BEGIN
            SELECT @Gas_Id AS Id, CAST('confirmar' AS varchar(20)) AS Estado,
                   CAST(N'Según el sistema hay ' + finanza.FN_Lempiras(@Caja) + N' de efectivo sin depositar. Revise el monto o confirme que es correcto.' AS nvarchar(400)) AS Mensaje;
            RETURN;
        END
    END

    BEGIN TRAN;
    IF @Gas_Id = 0
    BEGIN
        INSERT INTO finanza.tbGastos (Cga_Id, Fpa_Id, Gas_Fecha, Gas_Monto, Gas_Descripcion, Gas_Proveedor, Gas_Factura, Gas_Referencia, Gas_Nota, Gas_UsuarioRegistra)
        VALUES (@Cga_Id, @Fpa_Id, @Fecha, ROUND(@Monto, 2), @Descripcion, @Proveedor, @Factura, @Referencia, @Nota, @Usuario);
        SET @Gas_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        SELECT 'gasto', @Gas_Id, 'registrado',
               finanza.FN_Lempiras(@Monto) + N' · ' + c.Cga_Nombre + N' · ' + f.Fpa_Descripcion + N' · ' + FORMAT(@Fecha, 'dd/MM/yyyy'), @Usuario
        FROM finanza.tbCategoriasGasto c CROSS JOIN finanza.tbFormasPago f
        WHERE c.Cga_Id = @Cga_Id AND f.Fpa_Id = @Fpa_Id;
        COMMIT;
        SELECT @Gas_Id AS Id, CAST('registrado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
        RETURN;
    END

    -- Corrección: se guarda qué cambió.
    DECLARE @Cambios nvarchar(1000);
    SELECT @Cambios = CONCAT_WS(N'; ',
        CASE WHEN a.Gas_Fecha <> @Fecha THEN N'Fecha: ' + FORMAT(a.Gas_Fecha, 'dd/MM/yyyy') + N' → ' + FORMAT(@Fecha, 'dd/MM/yyyy') END,
        CASE WHEN a.Gas_Monto <> ROUND(@Monto, 2) THEN N'Monto: ' + finanza.FN_Lempiras(a.Gas_Monto) + N' → ' + finanza.FN_Lempiras(@Monto) END,
        CASE WHEN a.Cga_Id <> @Cga_Id THEN N'Categoría: ' + ca.Cga_Nombre + N' → ' + cn.Cga_Nombre END,
        CASE WHEN a.Fpa_Id <> @Fpa_Id THEN N'Forma de pago: ' + fa.Fpa_Descripcion + N' → ' + fn.Fpa_Descripcion END,
        CASE WHEN a.Gas_Descripcion <> @Descripcion THEN N'Descripción: «' + a.Gas_Descripcion + N'» → «' + @Descripcion + N'»' END,
        CASE WHEN ISNULL(a.Gas_Proveedor, N'') <> ISNULL(@Proveedor, N'') THEN N'Proveedor: «' + ISNULL(a.Gas_Proveedor, N'') + N'» → «' + ISNULL(@Proveedor, N'') + N'»' END,
        CASE WHEN ISNULL(a.Gas_Factura, N'') <> ISNULL(@Factura, N'') THEN N'Factura: «' + ISNULL(a.Gas_Factura, N'') + N'» → «' + ISNULL(@Factura, N'') + N'»' END,
        CASE WHEN ISNULL(a.Gas_Referencia, N'') <> ISNULL(@Referencia, N'') THEN N'Referencia: «' + ISNULL(a.Gas_Referencia, N'') + N'» → «' + ISNULL(@Referencia, N'') + N'»' END,
        CASE WHEN ISNULL(a.Gas_Nota, N'') <> ISNULL(@Nota, N'') THEN N'Se cambió la nota' END)
    FROM @Antes a
    JOIN finanza.tbCategoriasGasto ca ON ca.Cga_Id = a.Cga_Id
    JOIN finanza.tbCategoriasGasto cn ON cn.Cga_Id = @Cga_Id
    JOIN finanza.tbFormasPago fa ON fa.Fpa_Id = a.Fpa_Id
    JOIN finanza.tbFormasPago fn ON fn.Fpa_Id = @Fpa_Id;

    IF NULLIF(@Cambios, N'') IS NULL
    BEGIN
        COMMIT;
        SELECT @Gas_Id AS Id, CAST('sin-cambios' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
        RETURN;
    END

    UPDATE finanza.tbGastos
    SET Cga_Id = @Cga_Id, Fpa_Id = @Fpa_Id, Gas_Fecha = @Fecha, Gas_Monto = ROUND(@Monto, 2), Gas_Descripcion = @Descripcion,
        Gas_Proveedor = @Proveedor, Gas_Factura = @Factura, Gas_Referencia = @Referencia, Gas_Nota = @Nota,
        Gas_UsuarioModifica = @Usuario, Gas_FechaModifica = SYSDATETIME()
    WHERE Gas_Id = @Gas_Id AND Gas_EsAnulado = 0;
    IF @@ROWCOUNT = 0 THROW 50090, N'El gasto ya no se puede corregir.', 1;

    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('gasto', @Gas_Id, 'corregido', LEFT(@Cambios, 1000), @Usuario);
    COMMIT;

    SELECT @Gas_Id AS Id, CAST('corregido' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Gastos_Anular
    @Gas_Id  int,
    @Motivo  nvarchar(300),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50090, N'Escriba por qué se anula el gasto.', 1;

    DECLARE @Fecha date, @Anulado bit, @Monto decimal(18,2);
    BEGIN TRAN;
    SELECT @Fecha = Gas_Fecha, @Anulado = Gas_EsAnulado, @Monto = Gas_Monto FROM finanza.tbGastos WITH (UPDLOCK) WHERE Gas_Id = @Gas_Id;
    IF @Fecha IS NULL THROW 50090, N'El gasto no existe.', 1;
    IF @Anulado = 1 THROW 50090, N'Ese gasto ya estaba anulado.', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1 THROW 50090, N'El mes de ese gasto está cerrado: reábralo para anularlo.', 1;

    UPDATE finanza.tbGastos
    SET Gas_EsAnulado = 1, Gas_MotivoAnulacion = @Motivo, Gas_FechaAnulacion = SYSDATETIME(), Gas_UsuarioAnula = @Usuario
    WHERE Gas_Id = @Gas_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('gasto', @Gas_Id, 'anulado', finanza.FN_Lempiras(@Monto) + N' · Motivo: ' + @Motivo, @Usuario);
    COMMIT;

    SELECT @Gas_Id AS Id, CAST('anulado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

-- Historial de un gasto, de un depósito o de un presupuesto (lo más nuevo primero).
CREATE OR ALTER PROCEDURE finanza.PR_EgresosHistorial_Listar
    @Entidad   varchar(20),
    @EntidadId int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.Ehi_Id, h.Ehi_Accion, h.Ehi_Detalle, h.Ehi_Fecha, u.Usu_Name AS Usuario
    FROM finanza.tbEgresosHistorial h
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = h.Usu_Id
    WHERE h.Ehi_Entidad = @Entidad AND h.Ehi_EntidadId = @EntidadId
    ORDER BY h.Ehi_Fecha DESC, h.Ehi_Id DESC;
END
GO

-- Reporte: gastos de un rango por categoría.
CREATE OR ALTER PROCEDURE finanza.PR_Gastos_PorCategoria
    @Desde date,
    @Hasta date
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde THROW 50090, N'Elija un rango de fechas válido.', 1;

    WITH t AS (
        SELECT g.Cga_Id, COUNT(*) AS Cantidad, SUM(g.Gas_Monto) AS Total, MAX(g.Gas_Monto) AS MayorGasto
        FROM finanza.tbGastos g
        WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha BETWEEN @Desde AND @Hasta
        GROUP BY g.Cga_Id
    )
    SELECT c.Cga_Id, c.Cga_Codigo AS Codigo, c.Cga_Nombre AS Categoria, t.Cantidad,
           CAST(t.Total AS decimal(18,2)) AS Total,
           CAST(t.MayorGasto AS decimal(18,2)) AS MayorGasto,
           CAST(t.Total * 100.0 / NULLIF(SUM(t.Total) OVER (), 0) AS decimal(9,1)) AS Porcentaje
    FROM t JOIN finanza.tbCategoriasGasto c ON c.Cga_Id = t.Cga_Id
    ORDER BY t.Total DESC;
END
GO

/* ───────────────────────────── Cuentas del banco ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_CuentasBanco_Listar
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.Cba_Id, b.Cba_Banco, b.Cba_Numero, b.Cba_Nombre, b.Cba_EsActiva,
           b.Cba_Banco + N' · ' + b.Cba_Numero + ISNULL(N' (' + b.Cba_Nombre + N')', N'') AS Cuenta,
           ISNULL(d.Cantidad, 0) AS Depositos,
           CAST(ISNULL(d.Monto, 0) AS decimal(18,2)) AS MontoDepositado,
           d.Ultimo AS UltimoDeposito
    FROM finanza.tbCuentasBanco b
    OUTER APPLY (SELECT COUNT(*) AS Cantidad, SUM(x.Dep_Monto) AS Monto, MAX(x.Dep_Fecha) AS Ultimo
                 FROM finanza.tbDepositosBanco x WHERE x.Cba_Id = b.Cba_Id AND x.Dep_EsAnulado = 0) d
    ORDER BY b.Cba_EsActiva DESC, b.Cba_Banco, b.Cba_Numero;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_CuentasBanco_Guardar
    @Cba_Id   int = 0,
    @Banco    nvarchar(80),
    @Numero   nvarchar(40),
    @Nombre   nvarchar(80) = NULL,
    @EsActiva bit = 1,
    @Usuario  int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Cba_Id = ISNULL(@Cba_Id, 0);
    SET @Banco = NULLIF(LTRIM(RTRIM(@Banco)), N'');
    SET @Numero = NULLIF(LTRIM(RTRIM(@Numero)), N'');
    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    IF @Banco IS NULL THROW 50090, N'Escriba el nombre del banco.', 1;
    IF @Numero IS NULL THROW 50090, N'Escriba el número de cuenta.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbCuentasBanco WHERE Cba_Banco = @Banco AND Cba_Numero = @Numero AND Cba_Id <> @Cba_Id)
        THROW 50090, N'Esa cuenta ya está registrada.', 1;
    IF @Cba_Id > 0 AND NOT EXISTS (SELECT 1 FROM finanza.tbCuentasBanco WHERE Cba_Id = @Cba_Id)
        THROW 50090, N'La cuenta no existe.', 1;

    BEGIN TRAN;
    IF @Cba_Id = 0
    BEGIN
        INSERT INTO finanza.tbCuentasBanco (Cba_Banco, Cba_Numero, Cba_Nombre, Cba_EsActiva, Cba_UsuarioRegistra)
        VALUES (@Banco, @Numero, @Nombre, ISNULL(@EsActiva, 1), @Usuario);
        SET @Cba_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('cuenta', @Cba_Id, 'creado', @Banco + N' · ' + @Numero, @Usuario);
    END
    ELSE
    BEGIN
        UPDATE finanza.tbCuentasBanco
        SET Cba_Banco = @Banco, Cba_Numero = @Numero, Cba_Nombre = @Nombre, Cba_EsActiva = ISNULL(@EsActiva, 1),
            Cba_UsuarioModifica = @Usuario, Cba_FechaModifica = SYSDATETIME()
        WHERE Cba_Id = @Cba_Id;
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('cuenta', @Cba_Id, 'revisado', @Banco + N' · ' + @Numero + CASE WHEN ISNULL(@EsActiva, 1) = 0 THEN N' (inactiva)' ELSE N'' END, @Usuario);
    END
    COMMIT;

    SELECT @Cba_Id AS Id, CAST('guardado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

/* ───────────────────────────── Depósitos ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_Depositos_Listar
    @Desde  date,
    @Hasta  date,
    @Cba_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde THROW 50090, N'Elija un rango de fechas válido.', 1;

    SELECT d.Dep_Id, d.Dep_Fecha, d.Dep_Monto, d.Dep_Referencia, d.Dep_Nota,
           d.Cba_Id, b.Cba_Banco AS Banco, b.Cba_Numero AS NumeroCuenta,
           b.Cba_Banco + N' · ' + b.Cba_Numero + ISNULL(N' (' + b.Cba_Nombre + N')', N'') AS Cuenta,
           d.Dep_EsAnulado, d.Dep_MotivoAnulacion, d.Dep_FechaAnulacion, ua.Usu_Name AS UsuarioAnula,
           ur.Usu_Name AS UsuarioRegistra, d.Dep_FechaRegistra,
           finanza.FN_MesContableCerrado(d.Dep_Fecha) AS MesCerrado
    FROM finanza.tbDepositosBanco d
    JOIN finanza.tbCuentasBanco b ON b.Cba_Id = d.Cba_Id
    LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = d.Dep_UsuarioRegistra
    LEFT JOIN seguridad.tbUsuarios ua ON ua.Usu_Id = d.Dep_UsuarioAnula
    WHERE d.Dep_Fecha BETWEEN @Desde AND @Hasta
      AND (@Cba_Id IS NULL OR d.Cba_Id = @Cba_Id)
    ORDER BY d.Dep_Fecha DESC, d.Dep_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Depositos_Guardar
    @Cba_Id     int,
    @Fecha      date,
    @Monto      decimal(18,2),
    @Referencia nvarchar(100),
    @Nota       nvarchar(2000) = NULL,
    @Confirmado bit = 0,
    @Usuario    int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);

    IF NOT EXISTS (SELECT 1 FROM finanza.tbCuentasBanco WHERE Cba_Id = @Cba_Id AND Cba_EsActiva = 1)
        THROW 50090, N'Elija la cuenta del banco donde se depositó.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50090, N'El monto debe ser mayor que cero.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;
    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del depósito.', 1;
    IF @Fecha > @Hoy THROW 50090, N'Un depósito no puede tener fecha futura.', 1;
    IF @Referencia IS NULL THROW 50090, N'Escriba el número de la boleta de depósito.', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1
        THROW 50090, N'Ese mes está cerrado: no se pueden registrar depósitos con esa fecha.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbDepositosBanco WHERE Cba_Id = @Cba_Id AND Dep_Referencia = @Referencia AND Dep_EsAnulado = 0)
        THROW 50090, N'Ya hay un depósito con esa boleta en esa cuenta.', 1;

    IF ISNULL(@Confirmado, 0) = 0
    BEGIN
        DECLARE @Caja decimal(18,2) = finanza.FN_EfectivoSinDepositar(@Hoy, NULL, NULL);
        IF @Monto > @Caja
        BEGIN
            SELECT 0 AS Id, CAST('confirmar' AS varchar(20)) AS Estado,
                   CAST(N'Según el sistema hay ' + finanza.FN_Lempiras(@Caja) + N' de efectivo sin depositar. Revise el monto o confirme que el efectivo se contó y el monto es correcto.' AS nvarchar(400)) AS Mensaje;
            RETURN;
        END
    END

    DECLARE @Dep_Id int;
    BEGIN TRAN;
    INSERT INTO finanza.tbDepositosBanco (Cba_Id, Dep_Fecha, Dep_Monto, Dep_Referencia, Dep_Nota, Dep_UsuarioRegistra)
    VALUES (@Cba_Id, @Fecha, ROUND(@Monto, 2), @Referencia, @Nota, @Usuario);
    SET @Dep_Id = SCOPE_IDENTITY();
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    SELECT 'deposito', @Dep_Id, 'registrado',
           finanza.FN_Lempiras(@Monto) + N' · ' + b.Cba_Banco + N' · ' + b.Cba_Numero + N' · Boleta ' + @Referencia + N' · ' + FORMAT(@Fecha, 'dd/MM/yyyy'), @Usuario
    FROM finanza.tbCuentasBanco b WHERE b.Cba_Id = @Cba_Id;
    COMMIT;

    SELECT @Dep_Id AS Id, CAST('registrado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Depositos_Anular
    @Dep_Id  int,
    @Motivo  nvarchar(300),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50090, N'Escriba por qué se anula el depósito.', 1;

    DECLARE @Fecha date, @Anulado bit, @Monto decimal(18,2);
    BEGIN TRAN;
    SELECT @Fecha = Dep_Fecha, @Anulado = Dep_EsAnulado, @Monto = Dep_Monto FROM finanza.tbDepositosBanco WITH (UPDLOCK) WHERE Dep_Id = @Dep_Id;
    IF @Fecha IS NULL THROW 50090, N'El depósito no existe.', 1;
    IF @Anulado = 1 THROW 50090, N'Ese depósito ya estaba anulado.', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1 THROW 50090, N'El mes de ese depósito está cerrado: reábralo para anularlo.', 1;

    UPDATE finanza.tbDepositosBanco
    SET Dep_EsAnulado = 1, Dep_MotivoAnulacion = @Motivo, Dep_FechaAnulacion = SYSDATETIME(), Dep_UsuarioAnula = @Usuario
    WHERE Dep_Id = @Dep_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('deposito', @Dep_Id, 'anulado', finanza.FN_Lempiras(@Monto) + N' · Motivo: ' + @Motivo, @Usuario);
    COMMIT;

    SELECT @Dep_Id AS Id, CAST('anulado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

-- Indicadores de Depósitos: efectivo sin depositar hoy, lo cobrado/gastado/depositado del mes y el último depósito.
CREATE OR ALTER PROCEDURE finanza.PR_Depositos_Efectivo
    @Hoy date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Hoy IS NULL SET @Hoy = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @IniMes date = DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1);
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();

    SELECT finanza.FN_EfectivoSinDepositar(@Hoy, NULL, NULL) AS EfectivoSinDepositar,
           CAST(ISNULL((SELECT SUM(p.Pag_MontoTotal) FROM finanza.tbPagos p
                        WHERE p.Fpa_Id = @Efectivo AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
                          AND p.Pag_FechaPago >= @IniMes AND p.Pag_FechaPago < DATEADD(DAY, 1, CAST(@Hoy AS datetime2(0)))), 0) AS decimal(18,2)) AS CobradoEfectivoMes,
           CAST(ISNULL((SELECT SUM(g.Gas_Monto) FROM finanza.tbGastos g
                        WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha BETWEEN @IniMes AND @Hoy), 0) AS decimal(18,2)) AS GastosEfectivoMes,
           CAST(ISNULL((SELECT SUM(d.Dep_Monto) FROM finanza.tbDepositosBanco d
                        WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha BETWEEN @IniMes AND @Hoy), 0) AS decimal(18,2)) AS DepositadoMes,
           (SELECT COUNT(*) FROM finanza.tbDepositosBanco d WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha BETWEEN @IniMes AND @Hoy) AS DepositosMes,
           u.Dep_Fecha AS UltimoDepositoFecha,
           u.Dep_Monto AS UltimoDepositoMonto,
           u.Cuenta AS UltimoDepositoCuenta,
           CASE WHEN u.Dep_Fecha IS NULL THEN NULL ELSE DATEDIFF(DAY, u.Dep_Fecha, @Hoy) END AS DiasDesdeUltimo,
           (SELECT COUNT(*) FROM finanza.tbCuentasBanco WHERE Cba_EsActiva = 1) AS CuentasActivas
    FROM (SELECT 1 AS x) uno
    OUTER APPLY (SELECT TOP (1) d.Dep_Fecha, d.Dep_Monto, b.Cba_Banco + N' · ' + b.Cba_Numero AS Cuenta
                 FROM finanza.tbDepositosBanco d JOIN finanza.tbCuentasBanco b ON b.Cba_Id = d.Cba_Id
                 WHERE d.Dep_EsAnulado = 0 ORDER BY d.Dep_Fecha DESC, d.Dep_Id DESC) u;
END
GO

-- Efectivo cobrado vs depositado por día o por mes, con lo que queda por depositar (acumulado).
CREATE OR ALTER PROCEDURE finanza.PR_Depositos_Conciliacion
    @Desde   date,
    @Hasta   date,
    @Agrupar varchar(5) = 'dia'
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde THROW 50090, N'Elija un rango de fechas válido.', 1;
    IF ISNULL(@Agrupar, '') NOT IN ('dia', 'mes') SET @Agrupar = 'dia';
    IF @Agrupar = 'dia' AND DATEDIFF(DAY, @Desde, @Hasta) > 400
        THROW 50090, N'Por día se pueden ver hasta 400 días. Para un rango más largo elija «por mes».', 1;
    IF DATEDIFF(MONTH, @Desde, @Hasta) > 120 THROW 50090, N'Elija un rango de hasta 10 años.', 1;

    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();
    DECLARE @SaldoInicial decimal(18,2) = finanza.FN_EfectivoSinDepositar(DATEADD(DAY, -1, @Desde), NULL, NULL);
    DECLARE @Limite datetime2(0) = DATEADD(DAY, 1, CAST(@Hasta AS datetime2(0)));

    WITH mov AS (
        SELECT CAST(p.Pag_FechaPago AS date) AS Dia, p.Pag_MontoTotal AS Cobrado,
               CAST(0 AS decimal(18,2)) AS Gasto, CAST(0 AS decimal(18,2)) AS Depositado, 0 AS NDep
        FROM finanza.tbPagos p
        WHERE p.Fpa_Id = @Efectivo AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
          AND p.Pag_FechaPago >= @Desde AND p.Pag_FechaPago < @Limite
        UNION ALL
        SELECT g.Gas_Fecha, 0, g.Gas_Monto, 0, 0
        FROM finanza.tbGastos g
        WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha BETWEEN @Desde AND @Hasta
        UNION ALL
        SELECT d.Dep_Fecha, 0, 0, d.Dep_Monto, 1
        FROM finanza.tbDepositosBanco d
        WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha BETWEEN @Desde AND @Hasta
    ),
    per AS (
        SELECT CASE WHEN @Agrupar = 'mes' THEN DATEFROMPARTS(YEAR(Dia), MONTH(Dia), 1) ELSE Dia END AS Periodo,
               SUM(Cobrado) AS Cobrado, SUM(Gasto) AS Gasto, SUM(Depositado) AS Depositado, SUM(NDep) AS NDep
        FROM mov
        GROUP BY CASE WHEN @Agrupar = 'mes' THEN DATEFROMPARTS(YEAR(Dia), MONTH(Dia), 1) ELSE Dia END
    )
    SELECT Periodo,
           CAST(CASE WHEN @Agrupar = 'mes' THEN app.FN_NombreMes(MONTH(Periodo)) + N' ' + CAST(YEAR(Periodo) AS nvarchar(4))
                     ELSE CONVERT(nvarchar(10), Periodo, 103) END AS nvarchar(30)) AS Etiqueta,
           CAST(Cobrado AS decimal(18,2)) AS EfectivoCobrado,
           CAST(Gasto AS decimal(18,2)) AS GastosEfectivo,
           CAST(Depositado AS decimal(18,2)) AS Depositado,
           CAST(Cobrado - Gasto - Depositado AS decimal(18,2)) AS Diferencia,
           CAST(@SaldoInicial + SUM(Cobrado - Gasto - Depositado) OVER (ORDER BY Periodo ROWS UNBOUNDED PRECEDING) AS decimal(18,2)) AS PorDepositar,
           NDep AS Depositos,
           @SaldoInicial AS SaldoInicial
    FROM per
    ORDER BY Periodo;
END
GO

/* ───────────────────────────── Meses contables (cerrar mes) ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_MesesContables_Listar
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);

    WITH meses AS (SELECT v.Mes FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) v (Mes))
    SELECT m.Mes, app.FN_NombreMes(m.Mes) AS NombreMes,
           CAST(ISNULL(mc.Mco_EstaCerrado, 0) AS bit) AS EstaCerrado,
           mc.Mco_FechaCierre AS FechaCierre, uc.Usu_Name AS UsuarioCierra,
           mc.Mco_FechaReapertura AS FechaReapertura, ur.Usu_Name AS UsuarioReabre, mc.Mco_MotivoReapertura AS MotivoReapertura,
           CAST(CASE WHEN DATEFROMPARTS(@Anio, m.Mes, 1) > @Hoy THEN 1 ELSE 0 END AS bit) AS EsFuturo,
           CAST(CASE WHEN EOMONTH(DATEFROMPARTS(@Anio, m.Mes, 1)) < @Hoy THEN 1 ELSE 0 END AS bit) AS YaTermino,
           CAST(ISNULL(g.Monto, 0) AS decimal(18,2)) AS Gastos, ISNULL(g.Cantidad, 0) AS CantidadGastos,
           CAST(ISNULL(d.Monto, 0) AS decimal(18,2)) AS Depositado, ISNULL(d.Cantidad, 0) AS CantidadDepositos
    FROM meses m
    LEFT JOIN finanza.tbMesesContables mc ON mc.Mco_Anio = @Anio AND mc.Mco_Mes = m.Mes
    LEFT JOIN seguridad.tbUsuarios uc ON uc.Usu_Id = mc.Mco_UsuarioCierra
    LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = mc.Mco_UsuarioReabre
    OUTER APPLY (SELECT SUM(x.Gas_Monto) AS Monto, COUNT(*) AS Cantidad FROM finanza.tbGastos x
                 WHERE x.Gas_EsAnulado = 0 AND YEAR(x.Gas_Fecha) = @Anio AND MONTH(x.Gas_Fecha) = m.Mes) g
    OUTER APPLY (SELECT SUM(x.Dep_Monto) AS Monto, COUNT(*) AS Cantidad FROM finanza.tbDepositosBanco x
                 WHERE x.Dep_EsAnulado = 0 AND YEAR(x.Dep_Fecha) = @Anio AND MONTH(x.Dep_Fecha) = m.Mes) d
    ORDER BY m.Mes;
END
GO

-- Cerrar (solo meses que ya terminaron) o reabrir (con motivo) un mes.
CREATE OR ALTER PROCEDURE finanza.PR_MesesContables_Cambiar
    @Anio    int,
    @Mes     int,
    @Cerrar  bit,
    @Motivo  nvarchar(300) = NULL,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 OR @Mes IS NULL OR @Mes NOT BETWEEN 1 AND 12
        THROW 50090, N'Elija un mes válido.', 1;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @Nombre nvarchar(40) = app.FN_NombreMes(@Mes) + N' ' + CAST(@Anio AS nvarchar(4));

    BEGIN TRAN;
    DECLARE @Cerrado bit = ISNULL((SELECT Mco_EstaCerrado FROM finanza.tbMesesContables WITH (UPDLOCK, HOLDLOCK)
                                   WHERE Mco_Anio = @Anio AND Mco_Mes = @Mes), 0);
    IF @Cerrar = 1
    BEGIN
        IF @Cerrado = 1 THROW 50090, N'Ese mes ya está cerrado.', 1;
        IF EOMONTH(DATEFROMPARTS(@Anio, @Mes, 1)) >= @Hoy THROW 50090, N'Solo se puede cerrar un mes que ya terminó.', 1;
        MERGE finanza.tbMesesContables AS t
        USING (SELECT @Anio AS Anio, @Mes AS Mes) s ON t.Mco_Anio = s.Anio AND t.Mco_Mes = s.Mes
        WHEN MATCHED THEN UPDATE SET Mco_EstaCerrado = 1, Mco_FechaCierre = SYSDATETIME(), Mco_UsuarioCierra = @Usuario
        WHEN NOT MATCHED THEN INSERT (Mco_Anio, Mco_Mes, Mco_EstaCerrado, Mco_FechaCierre, Mco_UsuarioCierra)
                              VALUES (@Anio, @Mes, 1, SYSDATETIME(), @Usuario);
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('mes', @Anio * 100 + @Mes, 'cerrado', @Nombre, @Usuario);
    END
    ELSE
    BEGIN
        IF @Cerrado = 0 THROW 50090, N'Ese mes no está cerrado.', 1;
        IF @Motivo IS NULL THROW 50090, N'Escriba por qué se reabre el mes.', 1;
        UPDATE finanza.tbMesesContables
        SET Mco_EstaCerrado = 0, Mco_FechaReapertura = SYSDATETIME(), Mco_UsuarioReabre = @Usuario, Mco_MotivoReapertura = @Motivo
        WHERE Mco_Anio = @Anio AND Mco_Mes = @Mes;
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('mes', @Anio * 100 + @Mes, 'reabierto', @Nombre + N' · Motivo: ' + @Motivo, @Usuario);
    END
    COMMIT;

    SELECT @Anio * 100 + @Mes AS Id, CAST(CASE WHEN @Cerrar = 1 THEN 'cerrado' ELSE 'reabierto' END AS varchar(20)) AS Estado,
           CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

/* ───────────────────────────── Presupuesto ───────────────────────────── */

-- Presupuesto vs real del año (calendario): gastos por categoría e ingresos cobrados por concepto.
-- Estado de un gasto: excedido (> 100 %), alerta (>= 90 %), ok, sin-presupuesto (hubo gasto sin monto).
-- Estado de un ingreso: cumplido (>= 100 %), en-curso, sin-presupuesto.
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Ejecucion
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    DECLARE @Ini date = DATEFROMPARTS(@Anio, 1, 1), @Fin date = DATEFROMPARTS(@Anio + 1, 1, 1);

    WITH gastos AS (
        SELECT g.Cga_Id, SUM(g.Gas_Monto) AS Monto
        FROM finanza.tbGastos g
        WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @Ini AND g.Gas_Fecha < @Fin
        GROUP BY g.Cga_Id
    ),
    cobros AS (
        SELECT c.Cpa_Id, SUM(d.Pde_MontoAplicado) AS Monto
        FROM finanza.tbPagos p
        JOIN finanza.tbPagosDetalle d ON d.Pag_Id = p.Pag_Id AND d.Pde_EsEliminado = 0
        JOIN finanza.tbCuentasCobrar c ON c.Cco_Id = d.Cco_Id
        WHERE p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0 AND p.Pag_FechaPago >= @Ini AND p.Pag_FechaPago < @Fin
        GROUP BY c.Cpa_Id
    ),
    filas AS (
        SELECT pr.Pre_Id, CAST('G' AS char(1)) AS Pre_Tipo, c.Cga_Id AS RefId, c.Cga_Codigo AS Codigo, c.Cga_Nombre AS Nombre,
               CAST(CASE WHEN pr.Pre_Id IS NULL THEN 0 ELSE 1 END AS bit) AS TienePresupuesto,
               ISNULL(pr.Pre_Monto, 0) AS Presupuestado, ISNULL(g.Monto, 0) AS RealMonto, pr.Pre_Nota,
               pr.Pre_UsuarioModifica, pr.Pre_UsuarioRegistra, ISNULL(pr.Pre_FechaModifica, pr.Pre_FechaRegistra) AS FechaCambio
        FROM finanza.tbCategoriasGasto c
        LEFT JOIN finanza.tbPresupuestos pr ON pr.Pre_Tipo = 'G' AND pr.Pre_Anio = @Anio AND pr.Cga_Id = c.Cga_Id
        LEFT JOIN gastos g ON g.Cga_Id = c.Cga_Id
        WHERE pr.Pre_Id IS NOT NULL OR g.Monto IS NOT NULL
        UNION ALL
        SELECT pr.Pre_Id, 'I', cp.Cpa_Id, NULL, cp.Cpa_Descripcion,
               CAST(CASE WHEN pr.Pre_Id IS NULL THEN 0 ELSE 1 END AS bit),
               ISNULL(pr.Pre_Monto, 0), ISNULL(cb.Monto, 0), pr.Pre_Nota,
               pr.Pre_UsuarioModifica, pr.Pre_UsuarioRegistra, ISNULL(pr.Pre_FechaModifica, pr.Pre_FechaRegistra)
        FROM finanza.tbConceptosPago cp
        LEFT JOIN finanza.tbPresupuestos pr ON pr.Pre_Tipo = 'I' AND pr.Pre_Anio = @Anio AND pr.Cpa_Id = cp.Cpa_Id
        LEFT JOIN cobros cb ON cb.Cpa_Id = cp.Cpa_Id
        WHERE pr.Pre_Id IS NOT NULL OR cb.Monto IS NOT NULL
    )
    SELECT f.Pre_Id, f.Pre_Tipo, f.RefId, f.Codigo, f.Nombre, f.TienePresupuesto,
           CAST(f.Presupuestado AS decimal(18,2)) AS Presupuestado,
           CAST(f.RealMonto AS decimal(18,2)) AS RealMonto,
           CAST(f.RealMonto - f.Presupuestado AS decimal(18,2)) AS Diferencia,
           CAST(CASE WHEN f.Presupuestado > 0 THEN f.RealMonto * 100.0 / f.Presupuestado END AS decimal(9,1)) AS PorcentajeUsado,
           CAST(CASE
                    WHEN f.TienePresupuesto = 0 THEN 'sin-presupuesto'
                    WHEN f.Pre_Tipo = 'G' AND f.RealMonto > f.Presupuestado THEN 'excedido'
                    WHEN f.Pre_Tipo = 'G' AND f.Presupuestado > 0 AND f.RealMonto * 100.0 / f.Presupuestado >= 90 THEN 'alerta'
                    WHEN f.Pre_Tipo = 'G' THEN 'ok'
                    WHEN f.RealMonto >= f.Presupuestado THEN 'cumplido'
                    ELSE 'en-curso' END AS varchar(20)) AS Estado,
           f.Pre_Nota,
           ISNULL(um.Usu_Name, ur.Usu_Name) AS UsuarioCambio,
           f.FechaCambio
    FROM filas f
    LEFT JOIN seguridad.tbUsuarios um ON um.Usu_Id = f.Pre_UsuarioModifica
    LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = f.Pre_UsuarioRegistra
    ORDER BY f.Pre_Tipo,   -- G (gastos) primero, I (ingresos) después
             CASE WHEN f.Pre_Tipo = 'G' AND f.TienePresupuesto = 1 AND f.RealMonto > f.Presupuestado THEN 0
                  WHEN f.Pre_Tipo = 'G' AND f.TienePresupuesto = 0 THEN 1 ELSE 2 END,
             CASE WHEN f.Pre_Tipo = 'G' THEN f.RealMonto - f.Presupuestado ELSE f.RealMonto END DESC,
             f.Nombre;
END
GO

-- Escribir o revisar el monto de una categoría (G) o de un concepto (I) para un año.
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Guardar
    @Anio    int,
    @Tipo    char(1),
    @RefId   int,
    @Monto   decimal(18,2),
    @Nota    nvarchar(1000) = NULL,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    IF ISNULL(@Tipo, '') NOT IN ('G', 'I') THROW 50090, N'Diga si el monto es de un gasto o de un ingreso.', 1;
    IF @Monto IS NULL OR @Monto < 0 THROW 50090, N'El monto no puede ser negativo.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;

    DECLARE @Nombre nvarchar(150);
    IF @Tipo = 'G' SELECT @Nombre = Cga_Nombre FROM finanza.tbCategoriasGasto WHERE Cga_Id = @RefId;
    ELSE SELECT @Nombre = Cpa_Descripcion FROM finanza.tbConceptosPago WHERE Cpa_Id = @RefId AND ISNULL(Cpa_EsEliminado, 0) = 0;
    IF @Nombre IS NULL THROW 50090, N'Elija la categoría de gasto o el concepto de pago.', 1;

    DECLARE @Pre_Id int, @Antes decimal(18,2), @NotaAntes nvarchar(1000);
    BEGIN TRAN;
    SELECT @Pre_Id = Pre_Id, @Antes = Pre_Monto, @NotaAntes = Pre_Nota
    FROM finanza.tbPresupuestos WITH (UPDLOCK, HOLDLOCK)
    WHERE Pre_Anio = @Anio AND Pre_Tipo = @Tipo
      AND ((@Tipo = 'G' AND Cga_Id = @RefId) OR (@Tipo = 'I' AND Cpa_Id = @RefId));

    IF @Pre_Id IS NULL
    BEGIN
        INSERT INTO finanza.tbPresupuestos (Pre_Anio, Pre_Tipo, Cga_Id, Cpa_Id, Pre_Monto, Pre_Nota, Pre_UsuarioRegistra)
        VALUES (@Anio, @Tipo, CASE WHEN @Tipo = 'G' THEN @RefId END, CASE WHEN @Tipo = 'I' THEN @RefId END, ROUND(@Monto, 2), @Nota, @Usuario);
        SET @Pre_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('presupuesto', @Pre_Id, 'creado',
                CAST(@Anio AS nvarchar(4)) + N' · ' + CASE WHEN @Tipo = 'G' THEN N'Gasto' ELSE N'Ingreso' END + N' · ' + @Nombre + N' · ' + finanza.FN_Lempiras(@Monto),
                @Usuario);
        COMMIT;
        SELECT @Pre_Id AS Id, CAST('creado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
        RETURN;
    END

    IF @Antes = ROUND(@Monto, 2) AND ISNULL(@NotaAntes, N'') = ISNULL(@Nota, N'')
    BEGIN
        COMMIT;
        SELECT @Pre_Id AS Id, CAST('sin-cambios' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
        RETURN;
    END

    UPDATE finanza.tbPresupuestos
    SET Pre_Monto = ROUND(@Monto, 2), Pre_Nota = @Nota, Pre_UsuarioModifica = @Usuario, Pre_FechaModifica = SYSDATETIME()
    WHERE Pre_Id = @Pre_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('presupuesto', @Pre_Id, 'revisado',
            CAST(@Anio AS nvarchar(4)) + N' · ' + @Nombre + N' · ' + finanza.FN_Lempiras(@Antes) + N' → ' + finanza.FN_Lempiras(@Monto)
            + CASE WHEN ISNULL(@NotaAntes, N'') <> ISNULL(@Nota, N'') THEN N' · se cambió la nota' ELSE N'' END,
            @Usuario);
    COMMIT;

    SELECT @Pre_Id AS Id, CAST('revisado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

-- Quitar un monto del presupuesto (lo gastado o cobrado se queda registrado).
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Quitar
    @Pre_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Detalle nvarchar(400);
    BEGIN TRAN;
    SELECT @Detalle = CAST(p.Pre_Anio AS nvarchar(4)) + N' · ' + ISNULL(c.Cga_Nombre, cp.Cpa_Descripcion) + N' · era ' + finanza.FN_Lempiras(p.Pre_Monto)
    FROM finanza.tbPresupuestos p WITH (UPDLOCK)
    LEFT JOIN finanza.tbCategoriasGasto c ON c.Cga_Id = p.Cga_Id
    LEFT JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = p.Cpa_Id
    WHERE p.Pre_Id = @Pre_Id;
    IF @Detalle IS NULL THROW 50090, N'Ese monto del presupuesto ya no existe.', 1;

    DELETE FROM finanza.tbPresupuestos WHERE Pre_Id = @Pre_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('presupuesto', @Pre_Id, 'quitado', @Detalle, @Usuario);
    COMMIT;

    SELECT @Pre_Id AS Id, CAST('quitado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

/* ───────────────────────────── Reportes financieros con egresos reales ───────────────────────────── */

-- Ingresos vs egresos del año, mes a mes.
CREATE OR ALTER PROCEDURE finanza.PR_Finanza_IngresosEgresos
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    DECLARE @Ini date = DATEFROMPARTS(@Anio, 1, 1), @Fin date = DATEFROMPARTS(@Anio + 1, 1, 1);

    WITH meses AS (SELECT v.Mes FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) v (Mes)),
    ing AS (
        SELECT MONTH(p.Pag_FechaPago) AS Mes, SUM(p.Pag_MontoTotal) AS Monto
        FROM finanza.tbPagos p
        WHERE p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0 AND p.Pag_FechaPago >= @Ini AND p.Pag_FechaPago < @Fin
        GROUP BY MONTH(p.Pag_FechaPago)
    ),
    egr AS (
        SELECT MONTH(g.Gas_Fecha) AS Mes, SUM(g.Gas_Monto) AS Monto
        FROM finanza.tbGastos g
        WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @Ini AND g.Gas_Fecha < @Fin
        GROUP BY MONTH(g.Gas_Fecha)
    )
    SELECT m.Mes, app.FN_NombreMes(m.Mes) AS NombreMes,
           CAST(ISNULL(i.Monto, 0) AS decimal(18,2)) AS Ingresos,
           CAST(ISNULL(e.Monto, 0) AS decimal(18,2)) AS Egresos,
           CAST(ISNULL(i.Monto, 0) - ISNULL(e.Monto, 0) AS decimal(18,2)) AS Resultado,
           CAST(SUM(ISNULL(i.Monto, 0) - ISNULL(e.Monto, 0)) OVER (ORDER BY m.Mes ROWS UNBOUNDED PRECEDING) AS decimal(18,2)) AS ResultadoAcumulado,
           CAST(CASE WHEN ISNULL(i.Monto, 0) = 0 THEN NULL
                     ELSE (ISNULL(i.Monto, 0) - ISNULL(e.Monto, 0)) * 100.0 / i.Monto END AS decimal(9,1)) AS Margen
    FROM meses m
    LEFT JOIN ing i ON i.Mes = m.Mes
    LEFT JOIN egr e ON e.Mes = m.Mes
    ORDER BY m.Mes;
END
GO

-- Estado de resultados del mes (misma firma). Ver la cabecera del script.
CREATE OR ALTER PROCEDURE [finanza].[PR_Finanza_EstadoResultados]
    @Anio INT,
    @Mes  INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 OR @Mes IS NULL OR @Mes NOT BETWEEN 1 AND 12
        THROW 50090, N'Elija un año y un mes válidos.', 1;

    DECLARE @Inicio date = DATEFROMPARTS(@Anio, @Mes, 1);
    DECLARE @Fin    date = DATEADD(MONTH, 1, @Inicio);
    DECLARE @Filas TABLE (Orden int, Concepto nvarchar(160), Monto decimal(18,2), Tipo nvarchar(20));
    DECLARE @TotalCobrado decimal(18,2), @Aplicado decimal(18,2), @TotalGastos decimal(18,2),
            @TotalDescuentos decimal(18,2), @CuentasPendientes decimal(18,2), @TotalMorosos decimal(18,2);

    -- Ingresos: lo cobrado en el mes (pagos no anulados), por concepto de pago.
    SELECT @TotalCobrado = ISNULL(SUM(p.Pag_MontoTotal), 0)
    FROM [finanza].[tbPagos] p
    WHERE p.Pag_FechaPago >= @Inicio AND p.Pag_FechaPago < @Fin
      AND p.Pag_EsEliminado = 0 AND Pag_EsAnulado = 0;

    INSERT INTO @Filas (Orden, Concepto, Monto, Tipo)
    SELECT 100 + ROW_NUMBER() OVER (ORDER BY SUM(d.Pde_MontoAplicado) DESC), N'Cobrado: ' + cp.Cpa_Descripcion, SUM(d.Pde_MontoAplicado), N'Ingreso'
    FROM [finanza].[tbPagos] p
    JOIN [finanza].[tbPagosDetalle] d ON d.Pag_Id = p.Pag_Id AND d.Pde_EsEliminado = 0
    JOIN [finanza].[tbCuentasCobrar] c ON c.Cco_Id = d.Cco_Id
    JOIN [finanza].[tbConceptosPago] cp ON cp.Cpa_Id = c.Cpa_Id
    WHERE p.Pag_FechaPago >= @Inicio AND p.Pag_FechaPago < @Fin
      AND p.Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
    GROUP BY cp.Cpa_Descripcion;

    SELECT @Aplicado = ISNULL(SUM(Monto), 0) FROM @Filas WHERE Tipo = N'Ingreso';
    IF @TotalCobrado - @Aplicado <> 0
        INSERT INTO @Filas VALUES (190, N'Cobrado: saldo a favor y anticipos', @TotalCobrado - @Aplicado, N'Ingreso');
    INSERT INTO @Filas VALUES (199, N'Total de ingresos cobrados', @TotalCobrado, N'Total');

    -- Egresos: gastos registrados (no anulados) del mes, por categoría, en negativo.
    INSERT INTO @Filas (Orden, Concepto, Monto, Tipo)
    SELECT 200 + ROW_NUMBER() OVER (ORDER BY SUM(g.Gas_Monto) DESC), N'Gasto: ' + cg.Cga_Nombre, -SUM(g.Gas_Monto), N'Gasto'
    FROM [finanza].[tbGastos] g
    JOIN [finanza].[tbCategoriasGasto] cg ON cg.Cga_Id = g.Cga_Id
    WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @Inicio AND g.Gas_Fecha < @Fin
    GROUP BY cg.Cga_Nombre;

    SELECT @TotalGastos = ISNULL(-SUM(Monto), 0) FROM @Filas WHERE Tipo = N'Gasto';
    INSERT INTO @Filas VALUES (299, N'Total de gastos', -@TotalGastos, N'Total');
    INSERT INTO @Filas VALUES (300, N'Resultado del mes (ingresos menos gastos)', @TotalCobrado - @TotalGastos, N'Resultado');

    -- Informativo (no suma al resultado): descuentos, saldo pendiente y vencido de los cargos del mes.
    SELECT @TotalDescuentos = ISNULL(SUM(da.Dap_MontoAplicado), 0)
    FROM [finanza].[tbDescuentosAplicados] da
    INNER JOIN [finanza].[tbCuentasCobrar] c ON da.Cco_Id = c.Cco_Id
    WHERE c.Cco_Anio = @Anio AND c.Cco_Mes = @Mes AND c.Cco_EsEliminado = 0 AND da.Dap_EsEliminado = 0;

    SELECT @CuentasPendientes = ISNULL(SUM(c.Cco_MontoPendiente), 0)
    FROM [finanza].[tbCuentasCobrar] c
    WHERE c.Cco_Anio = @Anio AND c.Cco_Mes = @Mes AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0;

    SELECT @TotalMorosos = ISNULL(SUM(c.Cco_MontoPendiente), 0)
    FROM [finanza].[tbCuentasCobrar] c
    WHERE c.Cco_Anio = @Anio AND c.Cco_Mes = @Mes AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0
      AND c.Cco_FechaVencimiento < GETDATE();

    INSERT INTO @Filas VALUES (400, N'Descuentos aplicados a los cargos del mes', @TotalDescuentos, N'Informativo');
    INSERT INTO @Filas VALUES (401, N'Saldo pendiente de los cargos del mes', @CuentasPendientes, N'Informativo');
    INSERT INTO @Filas VALUES (402, N'De ese saldo, ya vencido (morosos)', @TotalMorosos, N'Informativo');

    SELECT Concepto, Monto, Tipo FROM @Filas ORDER BY Orden;
END
GO

/* ───────────────────────────── Permisos ───────────────────────────── */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Gastos',                N'|admin|contador|consulta|'),
    (N'Registrar gastos',      N'|admin|contador|'),
    (N'Depósitos al banco',    N'|admin|contador|cajero|consulta|'),
    (N'Registrar depósitos',   N'|admin|contador|cajero|'),
    (N'Administrar depósitos', N'|admin|contador|'),
    (N'Presupuesto',           N'|admin|contador|director|consulta|'),
    (N'Editar presupuesto',    N'|admin|contador|'),
    (N'Cerrar mes contable',   N'|admin|');

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Financiero'
FROM @Pantallas x
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = x.Nombre);

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
JOIN @Pantallas x ON x.Nombre = p.Pan_Descripcion
JOIN seguridad.tbRoles r ON r.Rol_EsEliminado = 0
                        AND x.Roles LIKE N'%|' + LOWER(LTRIM(RTRIM(r.Rol_Descripcion))) + N'|%'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas y WHERE y.Rol_Id = r.Rol_Id AND y.Pan_Id = p.Pan_Id);
GO
