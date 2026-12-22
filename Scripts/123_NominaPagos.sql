/* ======================================================================
   123 · Contabilidad: pagos de nómina (cerrar la planilla del mes y registrar lo pagado por docente)
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (IF NOT EXISTS / CREATE OR ALTER).
   Espejo de RosarioSIS (Accounting/Salaries.php, StaffPayments.php, StaffBalances.php).
   La nómina se calcula en vivo desde los horarios; para poder pagarla hay que CERRAR la planilla de un mes:
   se guarda una foto (por docente: neto, deducciones, períodos y horas sustituidas) que ya no cambia aunque
   luego se editen los horarios. Sobre esa foto se registran los pagos (puede ser parcial, en varias veces).
   Cómo se calcula cada cosa (sin guardar estados que se desactualicen):
     - Pagado = suma de los pagos no anulados · Saldo = Neto - Pagado
     - Estado = pendiente (nada pagado) · parcial · pagado (saldo 0)
   Un pago no se borra: se anula con motivo y el saldo vuelve a subir.
   Objetos: tbNominaPlanillas, tbNominaPlanillaDetalle, tbNominaPagos, PR_NominaPlanilla_Cerrar/_Obtener/_Listar,
            PR_NominaPago_Registrar/_RegistrarLote/_Anular/_Historial, PR_Nomina_Saldos y dos permisos.
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

IF OBJECT_ID('finanza.tbNominaPlanillas') IS NULL
CREATE TABLE finanza.tbNominaPlanillas (
    Npl_Id            int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbNominaPlanillas PRIMARY KEY,
    Npl_Anio          int          NOT NULL,
    Npl_Semestre      int          NOT NULL,
    Npl_Mes           int          NOT NULL CONSTRAINT CK_tbNominaPlanillas_Mes CHECK (Npl_Mes BETWEEN 1 AND 12),
    Npl_Nota          nvarchar(300) NULL,
    Npl_FechaCierre   datetime2(0) NOT NULL CONSTRAINT DF_tbNominaPlanillas_Fecha DEFAULT (SYSDATETIME()),
    Npl_UsuarioCierra int          NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbNominaPlanillas_Periodo')
    CREATE UNIQUE INDEX UX_tbNominaPlanillas_Periodo ON finanza.tbNominaPlanillas (Npl_Anio, Npl_Semestre, Npl_Mes);
GO

IF OBJECT_ID('finanza.tbNominaPlanillaDetalle') IS NULL
CREATE TABLE finanza.tbNominaPlanillaDetalle (
    Npd_Id            int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbNominaPlanillaDetalle PRIMARY KEY,
    Npl_Id            int           NOT NULL CONSTRAINT FK_tbNominaPlanillaDetalle_Planilla REFERENCES finanza.tbNominaPlanillas (Npl_Id),
    Emp_Id            int           NOT NULL,
    Npd_Nombre        nvarchar(200) NOT NULL,
    Npd_Periodos      int           NOT NULL CONSTRAINT DF_tbNominaPlanillaDetalle_Per DEFAULT (0),
    Npd_Bruto         decimal(18,2) NOT NULL,
    Npd_Deducciones   decimal(18,2) NOT NULL,
    Npd_Neto          decimal(18,2) NOT NULL CONSTRAINT CK_tbNominaPlanillaDetalle_Neto CHECK (Npd_Neto >= 0),
    Npd_HorasSustituidas decimal(9,2) NULL,
    Npd_Nota          nvarchar(300) NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbNominaPlanillaDetalle_Emp')
    CREATE UNIQUE INDEX UX_tbNominaPlanillaDetalle_Emp ON finanza.tbNominaPlanillaDetalle (Npl_Id, Emp_Id);
GO

IF OBJECT_ID('finanza.tbNominaPagos') IS NULL
CREATE TABLE finanza.tbNominaPagos (
    Npg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbNominaPagos PRIMARY KEY,
    Npd_Id              int           NOT NULL CONSTRAINT FK_tbNominaPagos_Detalle REFERENCES finanza.tbNominaPlanillaDetalle (Npd_Id),
    Npg_Fecha           date          NOT NULL,
    Npg_Monto           decimal(18,2) NOT NULL CONSTRAINT CK_tbNominaPagos_Monto CHECK (Npg_Monto > 0),
    Fpa_Id              int           NOT NULL CONSTRAINT FK_tbNominaPagos_FormaPago REFERENCES finanza.tbFormasPago (Fpa_Id),
    Npg_Referencia      nvarchar(100) NULL,
    Npg_Nota            nvarchar(300) NULL,
    Npg_EsAnulado       bit           NOT NULL CONSTRAINT DF_tbNominaPagos_EsAnulado DEFAULT (0),
    Npg_MotivoAnulacion nvarchar(300) NULL,
    Npg_FechaAnulacion  datetime2(0)  NULL,
    Npg_UsuarioAnula    int           NULL,
    Npg_UsuarioRegistra int           NULL,
    Npg_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbNominaPagos_Fecha DEFAULT (SYSDATETIME())
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbNominaPagos_Detalle')
    CREATE INDEX IX_tbNominaPagos_Detalle ON finanza.tbNominaPagos (Npd_Id) INCLUDE (Npg_Monto, Npg_EsAnulado, Npg_Fecha);
GO

/* ───────────────────────────── Cerrar planilla ───────────────────────────── */

-- @Lineas = JSON [{ "EmpId":1, "Nombre":"…", "Periodos":40, "Bruto":9000, "Deducciones":900, "Neto":8100, "Horas":2.5 }]
CREATE OR ALTER PROCEDURE finanza.PR_NominaPlanilla_Cerrar
    @Anio int,
    @Semestre int,
    @Mes int,
    @Lineas nvarchar(max),
    @Nota nvarchar(300) = NULL,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    IF @Semestre NOT IN (1, 2) THROW 50090, N'Elija el semestre.', 1;
    IF @Mes IS NULL OR @Mes NOT BETWEEN 1 AND 12 THROW 50090, N'Elija el mes de la planilla.', 1;
    IF ISJSON(@Lineas) <> 1 THROW 50090, N'No llegó el detalle de la planilla.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbNominaPlanillas WHERE Npl_Anio = @Anio AND Npl_Semestre = @Semestre AND Npl_Mes = @Mes)
        THROW 50090, N'La planilla de ese mes ya está cerrada. Una planilla cerrada no se vuelve a calcular.', 1;

    DECLARE @L TABLE (Emp_Id int PRIMARY KEY, Nombre nvarchar(200), Periodos int, Bruto decimal(18,2), Deducciones decimal(18,2), Neto decimal(18,2), Horas decimal(9,2));
    INSERT INTO @L
    SELECT j.EmpId, LEFT(ISNULL(NULLIF(LTRIM(RTRIM(j.Nombre)), N''), N'Empleado ' + CAST(j.EmpId AS nvarchar(10))), 200),
           ISNULL(j.Periodos, 0), ROUND(ISNULL(j.Bruto, 0), 2), ROUND(ISNULL(j.Deducciones, 0), 2), ROUND(ISNULL(j.Neto, 0), 2), j.Horas
    FROM OPENJSON(@Lineas) WITH (EmpId int '$.EmpId', Nombre nvarchar(200) '$.Nombre', Periodos int '$.Periodos',
                                 Bruto decimal(18,2) '$.Bruto', Deducciones decimal(18,2) '$.Deducciones',
                                 Neto decimal(18,2) '$.Neto', Horas decimal(9,2) '$.Horas') j
    WHERE j.EmpId IS NOT NULL AND j.EmpId > 0;
    IF NOT EXISTS (SELECT 1 FROM @L) THROW 50090, N'No hay docentes en la planilla de ese período.', 1;
    IF EXISTS (SELECT 1 FROM @L WHERE Neto < 0) THROW 50090, N'Hay un neto negativo en la planilla.', 1;

    BEGIN TRAN;
    INSERT INTO finanza.tbNominaPlanillas (Npl_Anio, Npl_Semestre, Npl_Mes, Npl_Nota, Npl_UsuarioCierra)
    VALUES (@Anio, @Semestre, @Mes, @Nota, @Usu_Id);
    DECLARE @Npl int = SCOPE_IDENTITY();
    INSERT INTO finanza.tbNominaPlanillaDetalle (Npl_Id, Emp_Id, Npd_Nombre, Npd_Periodos, Npd_Bruto, Npd_Deducciones, Npd_Neto, Npd_HorasSustituidas)
    SELECT @Npl, Emp_Id, Nombre, Periodos, Bruto, Deducciones, Neto, Horas FROM @L;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    SELECT 'planilla', @Npl, 'cerrado',
           CONCAT(app.FN_NombreMes(@Mes), N' ', @Anio, N' · ', COUNT(*), N' docentes · neto ', finanza.FN_Lempiras(SUM(Neto))), @Usu_Id
    FROM @L;
    COMMIT;
    SELECT (SELECT @Npl AS Id, 'cerrada' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

/* ───────────────────────────── Leer ───────────────────────────── */

-- { planilla: {…} | null, detalle: [ { Npd_Id, Emp_Id, Nombre, Neto, Pagado, Saldo, Estado, … } ] }
CREATE OR ALTER PROCEDURE finanza.PR_NominaPlanilla_Obtener
    @Anio int,
    @Semestre int,
    @Mes int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Npl int = (SELECT Npl_Id FROM finanza.tbNominaPlanillas WHERE Npl_Anio = @Anio AND Npl_Semestre = @Semestre AND Npl_Mes = @Mes);
    IF @Npl IS NULL
    BEGIN
        SELECT N'{"planilla":null,"detalle":[]}' AS Json;
        RETURN;
    END
    DECLARE @Cab nvarchar(max) = (
        SELECT p.Npl_Id, p.Npl_Anio, p.Npl_Semestre, p.Npl_Mes, app.FN_NombreMes(p.Npl_Mes) AS NombreMes, p.Npl_Nota, p.Npl_FechaCierre,
               u.Usu_Name AS UsuarioCierra,
               (SELECT COUNT(*) FROM finanza.tbNominaPlanillaDetalle d WHERE d.Npl_Id = p.Npl_Id) AS Docentes,
               CAST((SELECT ISNULL(SUM(d.Npd_Neto), 0) FROM finanza.tbNominaPlanillaDetalle d WHERE d.Npl_Id = p.Npl_Id) AS decimal(18,2)) AS TotalNeto,
               CAST((SELECT ISNULL(SUM(g.Npg_Monto), 0) FROM finanza.tbNominaPagos g JOIN finanza.tbNominaPlanillaDetalle d ON d.Npd_Id = g.Npd_Id
                     WHERE d.Npl_Id = p.Npl_Id AND g.Npg_EsAnulado = 0) AS decimal(18,2)) AS TotalPagado
        FROM finanza.tbNominaPlanillas p LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = p.Npl_UsuarioCierra
        WHERE p.Npl_Id = @Npl
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    DECLARE @Det nvarchar(max) = ISNULL((
        SELECT d.Npd_Id, d.Emp_Id, d.Npd_Nombre AS Nombre, d.Npd_Periodos AS Periodos, d.Npd_Bruto AS Bruto, d.Npd_Deducciones AS Deducciones,
               d.Npd_Neto AS Neto, d.Npd_HorasSustituidas AS HorasSustituidas,
               x.Pagado, CAST(d.Npd_Neto - x.Pagado AS decimal(18,2)) AS Saldo,
               CASE WHEN x.Pagado = 0 AND d.Npd_Neto > 0 THEN 'pendiente' WHEN d.Npd_Neto - x.Pagado <= 0 THEN 'pagado' ELSE 'parcial' END AS Estado,
               x.UltimoPago
        FROM finanza.tbNominaPlanillaDetalle d
        CROSS APPLY (SELECT CAST(ISNULL(SUM(g.Npg_Monto), 0) AS decimal(18,2)) AS Pagado, MAX(g.Npg_Fecha) AS UltimoPago
                     FROM finanza.tbNominaPagos g WHERE g.Npd_Id = d.Npd_Id AND g.Npg_EsAnulado = 0) x
        WHERE d.Npl_Id = @Npl
        ORDER BY d.Npd_Nombre
        FOR JSON PATH), N'[]');
    SELECT N'{"planilla":' + @Cab + N',"detalle":' + @Det + N'}' AS Json;
END
GO

-- Planillas cerradas del año con lo pagado y lo pendiente.
CREATE OR ALTER PROCEDURE finanza.PR_NominaPlanilla_Listar
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ISNULL((
        SELECT p.Npl_Id, p.Npl_Anio, p.Npl_Semestre, p.Npl_Mes, app.FN_NombreMes(p.Npl_Mes) AS NombreMes, p.Npl_FechaCierre,
               COUNT(d.Npd_Id) AS Docentes,
               CAST(ISNULL(SUM(d.Npd_Neto), 0) AS decimal(18,2)) AS TotalNeto,
               CAST(ISNULL(SUM(x.Pagado), 0) AS decimal(18,2)) AS TotalPagado
        FROM finanza.tbNominaPlanillas p
        JOIN finanza.tbNominaPlanillaDetalle d ON d.Npl_Id = p.Npl_Id
        CROSS APPLY (SELECT ISNULL(SUM(g.Npg_Monto), 0) AS Pagado FROM finanza.tbNominaPagos g WHERE g.Npd_Id = d.Npd_Id AND g.Npg_EsAnulado = 0) x
        WHERE p.Npl_Anio = @Anio
        GROUP BY p.Npl_Id, p.Npl_Anio, p.Npl_Semestre, p.Npl_Mes, p.Npl_FechaCierre
        ORDER BY p.Npl_Mes DESC
        FOR JSON PATH), N'[]') AS Json;
END
GO

/* ───────────────────────────── Pagos ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_NominaPago_Registrar
    @Npd_Id int,
    @Fecha date,
    @Monto decimal(18,2),
    @Fpa_Id int,
    @Referencia nvarchar(100) = NULL,
    @Nota nvarchar(300) = NULL,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @Neto decimal(18,2), @Pagado decimal(18,2);
    SELECT @Neto = Npd_Neto FROM finanza.tbNominaPlanillaDetalle WHERE Npd_Id = @Npd_Id;
    IF @Neto IS NULL THROW 50090, N'No existe esa línea de la planilla.', 1;
    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del pago.', 1;
    IF @Fecha > @Hoy THROW 50090, N'Un pago no puede tener fecha futura.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50090, N'El monto debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND ISNULL(Fpa_EsEliminado, 0) = 0)
        THROW 50090, N'Elija cómo se pagó.', 1;
    IF @Fpa_Id <> finanza.FN_FormaPagoEfectivo() AND @Referencia IS NULL
        THROW 50090, N'Agregue la referencia del pago (número de cheque o transferencia).', 1;
    BEGIN TRAN;
    SELECT @Pagado = ISNULL(SUM(Npg_Monto), 0) FROM finanza.tbNominaPagos WITH (UPDLOCK, HOLDLOCK) WHERE Npd_Id = @Npd_Id AND Npg_EsAnulado = 0;
    IF @Monto > @Neto - @Pagado
    BEGIN
        DECLARE @Msg nvarchar(300) = N'El monto pasa del saldo pendiente (' + finanza.FN_Lempiras(@Neto - @Pagado) + N').';
        ROLLBACK;
        THROW 50090, @Msg, 1;
    END
    INSERT INTO finanza.tbNominaPagos (Npd_Id, Npg_Fecha, Npg_Monto, Fpa_Id, Npg_Referencia, Npg_Nota, Npg_UsuarioRegistra)
    VALUES (@Npd_Id, @Fecha, ROUND(@Monto, 2), @Fpa_Id, @Referencia, @Nota, @Usu_Id);
    DECLARE @Id int = SCOPE_IDENTITY();
    COMMIT;
    SELECT (SELECT @Id AS Id, 'registrado' AS Estado, CAST(@Neto - @Pagado - @Monto AS decimal(18,2)) AS Saldo FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

-- Paga de una vez el saldo pendiente de todos los docentes de la planilla (o solo de los marcados en @Detalles = "1,2,3").
CREATE OR ALTER PROCEDURE finanza.PR_NominaPago_RegistrarLote
    @Npl_Id int,
    @Fecha date,
    @Fpa_Id int,
    @Referencia nvarchar(100) = NULL,
    @Detalles nvarchar(max) = NULL,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    IF NOT EXISTS (SELECT 1 FROM finanza.tbNominaPlanillas WHERE Npl_Id = @Npl_Id) THROW 50090, N'No existe esa planilla.', 1;
    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del pago.', 1;
    IF @Fecha > @Hoy THROW 50090, N'Un pago no puede tener fecha futura.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND ISNULL(Fpa_EsEliminado, 0) = 0)
        THROW 50090, N'Elija cómo se pagó.', 1;
    IF @Fpa_Id <> finanza.FN_FormaPagoEfectivo() AND @Referencia IS NULL
        THROW 50090, N'Agregue la referencia del pago (número de cheque o transferencia).', 1;

    DECLARE @P TABLE (Npd_Id int PRIMARY KEY, Saldo decimal(18,2));
    BEGIN TRAN;
    INSERT INTO @P
    SELECT d.Npd_Id, d.Npd_Neto - ISNULL((SELECT SUM(g.Npg_Monto) FROM finanza.tbNominaPagos g WITH (UPDLOCK, HOLDLOCK) WHERE g.Npd_Id = d.Npd_Id AND g.Npg_EsAnulado = 0), 0)
    FROM finanza.tbNominaPlanillaDetalle d
    WHERE d.Npl_Id = @Npl_Id
      AND (NULLIF(@Detalles, N'') IS NULL OR d.Npd_Id IN (SELECT TRY_CAST(value AS int) FROM STRING_SPLIT(@Detalles, N',')));
    DELETE FROM @P WHERE Saldo <= 0;
    IF NOT EXISTS (SELECT 1 FROM @P) BEGIN ROLLBACK; THROW 50090, N'No hay saldo pendiente que pagar.', 1; END
    INSERT INTO finanza.tbNominaPagos (Npd_Id, Npg_Fecha, Npg_Monto, Fpa_Id, Npg_Referencia, Npg_Nota, Npg_UsuarioRegistra)
    SELECT Npd_Id, @Fecha, Saldo, @Fpa_Id, @Referencia, N'Pago de la planilla completa', @Usu_Id FROM @P;
    DECLARE @N int = @@ROWCOUNT, @T decimal(18,2) = (SELECT SUM(Saldo) FROM @P);
    COMMIT;
    SELECT (SELECT @N AS Pagos, @T AS Total, 'registrado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_NominaPago_Anular
    @Npg_Id int,
    @Motivo nvarchar(300),
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50090, N'Escriba por qué se anula el pago.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbNominaPagos WHERE Npg_Id = @Npg_Id) THROW 50090, N'El pago no existe.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbNominaPagos WHERE Npg_Id = @Npg_Id AND Npg_EsAnulado = 1) THROW 50090, N'El pago ya está anulado.', 1;
    UPDATE finanza.tbNominaPagos
    SET Npg_EsAnulado = 1, Npg_MotivoAnulacion = @Motivo, Npg_FechaAnulacion = SYSDATETIME(), Npg_UsuarioAnula = @Usu_Id
    WHERE Npg_Id = @Npg_Id AND Npg_EsAnulado = 0;
    SELECT (SELECT @Npg_Id AS Id, 'anulado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

-- Pagos de una línea de planilla (@Npd_Id) o de un docente en el año (@Emp_Id + @Anio).
CREATE OR ALTER PROCEDURE finanza.PR_NominaPago_Historial
    @Npd_Id int = NULL,
    @Emp_Id int = NULL,
    @Anio int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ISNULL((
        SELECT g.Npg_Id, g.Npd_Id, g.Npg_Fecha, g.Npg_Monto, f.Fpa_Descripcion AS FormaPago, g.Npg_Referencia, g.Npg_Nota,
               g.Npg_EsAnulado, g.Npg_MotivoAnulacion, g.Npg_FechaAnulacion, ua.Usu_Name AS UsuarioAnula,
               ur.Usu_Name AS UsuarioRegistra, g.Npg_FechaRegistra,
               p.Npl_Anio, p.Npl_Mes, app.FN_NombreMes(p.Npl_Mes) AS NombreMes, d.Npd_Nombre AS Docente
        FROM finanza.tbNominaPagos g
        JOIN finanza.tbNominaPlanillaDetalle d ON d.Npd_Id = g.Npd_Id
        JOIN finanza.tbNominaPlanillas p ON p.Npl_Id = d.Npl_Id
        JOIN finanza.tbFormasPago f ON f.Fpa_Id = g.Fpa_Id
        LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = g.Npg_UsuarioRegistra
        LEFT JOIN seguridad.tbUsuarios ua ON ua.Usu_Id = g.Npg_UsuarioAnula
        WHERE (@Npd_Id IS NULL OR g.Npd_Id = @Npd_Id)
          AND (@Emp_Id IS NULL OR d.Emp_Id = @Emp_Id)
          AND (@Anio IS NULL OR p.Npl_Anio = @Anio)
        ORDER BY g.Npg_Fecha DESC, g.Npg_Id DESC
        FOR JSON PATH), N'[]') AS Json;
END
GO

-- Saldo pendiente por docente de las planillas cerradas del año (RosarioSIS: StaffBalances).
CREATE OR ALTER PROCEDURE finanza.PR_Nomina_Saldos
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ISNULL((
        SELECT d.Emp_Id, MAX(d.Npd_Nombre) AS Nombre, COUNT(*) AS Planillas,
               CAST(SUM(d.Npd_Neto) AS decimal(18,2)) AS Neto,
               CAST(SUM(x.Pagado) AS decimal(18,2)) AS Pagado,
               CAST(SUM(d.Npd_Neto - x.Pagado) AS decimal(18,2)) AS Saldo,
               MAX(x.UltimoPago) AS UltimoPago
        FROM finanza.tbNominaPlanillaDetalle d
        JOIN finanza.tbNominaPlanillas p ON p.Npl_Id = d.Npl_Id AND p.Npl_Anio = @Anio
        CROSS APPLY (SELECT ISNULL(SUM(g.Npg_Monto), 0) AS Pagado, MAX(g.Npg_Fecha) AS UltimoPago
                     FROM finanza.tbNominaPagos g WHERE g.Npd_Id = d.Npd_Id AND g.Npg_EsAnulado = 0) x
        GROUP BY d.Emp_Id
        ORDER BY SUM(d.Npd_Neto - x.Pagado) DESC, MAX(d.Npd_Nombre)
        FOR JSON PATH), N'[]') AS Json;
END
GO

/* ───────────────────────────── Permisos ───────────────────────────── */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Pagar nómina docentes', N'|admin|contador|');

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Financiero'
FROM @Pantallas x
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = x.Nombre);

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM @Pantallas x
JOIN seguridad.tbPantallas p ON p.Pan_Descripcion = x.Nombre
JOIN seguridad.tbRoles r ON x.Roles LIKE N'%|' + r.Rol_Descripcion + N'|%'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas z WHERE z.Rol_Id = r.Rol_Id AND z.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 123 completado.';
GO
