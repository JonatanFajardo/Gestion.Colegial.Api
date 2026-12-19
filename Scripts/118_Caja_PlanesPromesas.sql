/* ======================================================================
   118 · Caja: planes de pago en cuotas y promesas de pago
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (CREATE OR ALTER / IF NOT EXISTS).
   Cómo se sabe si se cumplió (sin guardar estados que se desactualicen):
     - Plan: los pagos válidos (no anulados) del alumno hechos desde que se creó el plan se reparten
       en las cuotas, de la primera a la última. Cuota pagada / parcial / vencida / pendiente.
     - Promesa: cumplida si el alumno pagó al menos el monto prometido entre el día en que se registró la promesa
       y la fecha prometida (incluida); incumplida si pasó la fecha sin llegar al monto.
   Objetos: tbPlanesPago, tbPlanesPagoCuotas, tbPromesasPago, PR_PlanesPago_Crear/_Cancelar/_Listar,
            PR_Promesas_Crear/_Cancelar/_Listar y dos permisos.
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

IF OBJECT_ID('finanza.tbPlanesPago') IS NULL
CREATE TABLE finanza.tbPlanesPago (
    Plp_Id               int IDENTITY(1,1) PRIMARY KEY,
    Alu_Id               int NOT NULL,
    Plp_MontoTotal       decimal(18,2) NOT NULL,
    Plp_Notas            nvarchar(300) NULL,
    Plp_FechaCreacion    datetime2(0) NOT NULL CONSTRAINT DF_tbPlanesPago_Fecha DEFAULT (SYSDATETIME()),
    Plp_Usuario          int NOT NULL,
    Plp_EsCancelado      bit NOT NULL CONSTRAINT DF_tbPlanesPago_Canc DEFAULT (0),
    Plp_MotivoCancelacion nvarchar(300) NULL,
    Plp_FechaCancelacion datetime2(0) NULL,
    Plp_UsuarioCancela   int NULL
);
GO
IF OBJECT_ID('finanza.tbPlanesPagoCuotas') IS NULL
CREATE TABLE finanza.tbPlanesPagoCuotas (
    Plc_Id        int IDENTITY(1,1) PRIMARY KEY,
    Plp_Id        int NOT NULL CONSTRAINT FK_tbPlanesPagoCuotas_Plan REFERENCES finanza.tbPlanesPago(Plp_Id),
    Plc_Numero    int NOT NULL,
    Plc_FechaVence date NOT NULL,
    Plc_Monto     decimal(18,2) NOT NULL
);
GO
IF OBJECT_ID('finanza.tbPromesasPago') IS NULL
CREATE TABLE finanza.tbPromesasPago (
    Prm_Id               int IDENTITY(1,1) PRIMARY KEY,
    Alu_Id               int NOT NULL,
    Prm_Fecha            date NOT NULL,
    Prm_Monto            decimal(18,2) NOT NULL,
    Prm_Nota             nvarchar(300) NULL,
    Prm_FechaRegistro    datetime2(0) NOT NULL CONSTRAINT DF_tbPromesasPago_Fecha DEFAULT (SYSDATETIME()),
    Prm_Usuario          int NOT NULL,
    Prm_EsCancelada      bit NOT NULL CONSTRAINT DF_tbPromesasPago_Canc DEFAULT (0),
    Prm_MotivoCancelacion nvarchar(300) NULL,
    Prm_FechaCancelacion datetime2(0) NULL,
    Prm_UsuarioCancela   int NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbPlanesPago_Alu' AND object_id = OBJECT_ID('finanza.tbPlanesPago'))
    CREATE INDEX IX_tbPlanesPago_Alu ON finanza.tbPlanesPago (Alu_Id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbPlanesPagoCuotas_Plan' AND object_id = OBJECT_ID('finanza.tbPlanesPagoCuotas'))
    CREATE INDEX IX_tbPlanesPagoCuotas_Plan ON finanza.tbPlanesPagoCuotas (Plp_Id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbPromesasPago_Alu' AND object_id = OBJECT_ID('finanza.tbPromesasPago'))
    CREATE INDEX IX_tbPromesasPago_Alu ON finanza.tbPromesasPago (Alu_Id);
GO

/* ---------- Planes que siguen en curso (ni cancelados ni completados) ---------- */
CREATE OR ALTER VIEW finanza.VW_PlanesPago_Vigentes
AS
    SELECT p.Plp_Id, p.Alu_Id
    FROM finanza.tbPlanesPago p
    WHERE p.Plp_EsCancelado = 0
      AND ISNULL((SELECT SUM(pg.Pag_MontoTotal) FROM finanza.tbPagos pg
                  WHERE pg.Alu_Id = p.Alu_Id AND pg.Pag_EsEliminado = 0 AND pg.Pag_EsAnulado = 0
                    AND pg.Pag_FechaPago >= p.Plp_FechaCreacion), 0) < p.Plp_MontoTotal;
GO

/* ---------- Crear plan ---------- */
-- @Cuotas: JSON [{"Fecha":"2027-01-15","Monto":500.00}, ...]. El total del plan es la suma de las cuotas.
CREATE OR ALTER PROCEDURE finanza.PR_PlanesPago_Crear
    @Alu_Id int,
    @Cuotas nvarchar(max),
    @Notas  nvarchar(300) = NULL,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Notas = NULLIF(LTRIM(RTRIM(@Notas)), N'');

    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id) THROW 50020, N'El alumno no existe.', 1;
    IF ISJSON(@Cuotas) <> 1 THROW 50021, N'Las cuotas del plan no son válidas.', 1;

    DECLARE @C TABLE (Numero int IDENTITY(1,1), Fecha date, Monto decimal(18,2));
    INSERT INTO @C (Fecha, Monto)
    SELECT TRY_CAST(Fecha AS date), TRY_CAST(Monto AS decimal(18,2))
    FROM OPENJSON(@Cuotas) WITH (Fecha nvarchar(20) '$.Fecha', Monto nvarchar(30) '$.Monto')
    ORDER BY TRY_CAST(Fecha AS date);

    DECLARE @n int = (SELECT COUNT(*) FROM @C), @Total decimal(18,2) = (SELECT SUM(Monto) FROM @C);
    DECLARE @Hoy date = CAST(GETDATE() AS date);
    DECLARE @Deuda decimal(18,2) = ISNULL((SELECT SUM(Cco_MontoPendiente) FROM finanza.tbCuentasCobrar
                                           WHERE Alu_Id = @Alu_Id AND Cco_EsEliminado = 0 AND Cco_MontoPendiente > 0 AND Epa_Id <> 4), 0);

    IF @n < 1 OR @n > 36 THROW 50022, N'El plan debe tener entre 1 y 36 cuotas.', 1;
    IF EXISTS (SELECT 1 FROM @C WHERE Fecha IS NULL OR Monto IS NULL OR Monto <= 0) THROW 50023, N'Cada cuota necesita una fecha y un monto mayor que cero.', 1;
    IF EXISTS (SELECT 1 FROM @C WHERE Fecha < @Hoy) THROW 50024, N'Las fechas de las cuotas no pueden ser anteriores a hoy.', 1;
    IF @Deuda <= 0 THROW 50025, N'El alumno no tiene deuda pendiente: no hay nada que acordar.', 1;
    IF @Total > @Deuda THROW 50026, N'El plan no puede ser mayor que lo que el alumno debe hoy.', 1;
    IF EXISTS (SELECT 1 FROM finanza.VW_PlanesPago_Vigentes v WHERE v.Alu_Id = @Alu_Id)
        THROW 50027, N'El alumno ya tiene un plan de pago en curso. Cancélelo antes de crear otro.', 1;

    DECLARE @Plp int;
    BEGIN TRAN;
    INSERT INTO finanza.tbPlanesPago (Alu_Id, Plp_MontoTotal, Plp_Notas, Plp_Usuario) VALUES (@Alu_Id, @Total, @Notas, @Usu_Id);
    SET @Plp = SCOPE_IDENTITY();
    INSERT INTO finanza.tbPlanesPagoCuotas (Plp_Id, Plc_Numero, Plc_FechaVence, Plc_Monto) SELECT @Plp, Numero, Fecha, Monto FROM @C;
    INSERT INTO finanza.tbCorrecciones (Alu_Id, Cor_Tipo, Cor_Detalle, Cor_Motivo, Cor_Monto, Cor_UsuarioRegistra)
    VALUES (@Alu_Id, N'Plan de pago', CONCAT(N'Plan #', @Plp, N' en ', @n, N' cuota(s) por ', FORMAT(@Total, 'N2')),
            ISNULL(@Notas, N'Acuerdo de pago en cuotas'), @Total, @Usu_Id);
    COMMIT;

    SELECT Json = (SELECT PlanId = @Plp, Cuotas = @n, Total = @Total FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Cancelar plan ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_PlanesPago_Cancelar
    @Plp_Id int, @Motivo nvarchar(300), @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    DECLARE @Alu int, @Canc bit;
    SELECT @Alu = Alu_Id, @Canc = Plp_EsCancelado FROM finanza.tbPlanesPago WHERE Plp_Id = @Plp_Id;
    IF @Alu IS NULL THROW 50028, N'El plan no existe.', 1;
    IF @Canc = 1 THROW 50029, N'El plan ya está cancelado.', 1;
    IF @Motivo IS NULL THROW 50030, N'Escriba el motivo de la cancelación.', 1;

    UPDATE finanza.tbPlanesPago SET Plp_EsCancelado = 1, Plp_MotivoCancelacion = @Motivo,
           Plp_FechaCancelacion = SYSDATETIME(), Plp_UsuarioCancela = @Usu_Id WHERE Plp_Id = @Plp_Id;
    INSERT INTO finanza.tbCorrecciones (Alu_Id, Cor_Tipo, Cor_Detalle, Cor_Motivo, Cor_Monto, Cor_UsuarioRegistra)
    VALUES (@Alu, N'Plan de pago cancelado', CONCAT(N'Plan #', @Plp_Id, N' cancelado'), @Motivo, 0, @Usu_Id);
    SELECT Json = (SELECT PlanId = @Plp_Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Listar planes con sus cuotas y el estado calculado con los pagos ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_PlanesPago_Listar
    @Alu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(GETDATE() AS date);

    DECLARE @P TABLE (Plp_Id int PRIMARY KEY, Pagado decimal(18,2));
    INSERT INTO @P
    SELECT p.Plp_Id, ISNULL((SELECT SUM(pg.Pag_MontoTotal) FROM finanza.tbPagos pg
                             WHERE pg.Alu_Id = p.Alu_Id AND pg.Pag_EsEliminado = 0 AND pg.Pag_EsAnulado = 0
                               AND pg.Pag_FechaPago >= p.Plp_FechaCreacion), 0)
    FROM finanza.tbPlanesPago p WHERE (@Alu_Id IS NULL OR p.Alu_Id = @Alu_Id);

    DECLARE @C TABLE (Plp_Id int, Numero int, Fecha date, Monto decimal(18,2), Abonado decimal(18,2), Estado nvarchar(12));
    ;WITH cu AS (
        SELECT c.Plp_Id, c.Plc_Numero, c.Plc_FechaVence, c.Plc_Monto,
               Antes = ISNULL(SUM(c.Plc_Monto) OVER (PARTITION BY c.Plp_Id ORDER BY c.Plc_Numero ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0)
        FROM finanza.tbPlanesPagoCuotas c JOIN @P x ON x.Plp_Id = c.Plp_Id
    )
    INSERT INTO @C (Plp_Id, Numero, Fecha, Monto, Abonado, Estado)
    SELECT cu.Plp_Id, cu.Plc_Numero, cu.Plc_FechaVence, cu.Plc_Monto,
           CASE WHEN x.Pagado - cu.Antes <= 0 THEN 0 WHEN x.Pagado - cu.Antes >= cu.Plc_Monto THEN cu.Plc_Monto ELSE x.Pagado - cu.Antes END,
           N''
    FROM cu JOIN @P x ON x.Plp_Id = cu.Plp_Id;
    UPDATE @C SET Estado = CASE WHEN Abonado >= Monto THEN N'Pagada' WHEN Fecha < @Hoy THEN N'Vencida'
                                WHEN Abonado > 0 THEN N'Parcial' ELSE N'Pendiente' END;

    SELECT Json = ISNULL((
        SELECT PlanId = p.Plp_Id, AlumnoId = p.Alu_Id,
               Alumno = LTRIM(RTRIM(CONCAT(pe.Per_PrimerNombre, N' ', ISNULL(pe.Per_SegundoNombre, N''), N' ', pe.Per_ApellidoPaterno, N' ', ISNULL(pe.Per_ApellidoMaterno, N'')))),
               Identidad = pe.Per_Identidad, Nivel = n.Niv_Descripcion, Grado = g.Cun_Descripcion, Seccion = s.Sec_Descripcion,
               MontoTotal = p.Plp_MontoTotal, Pagado = CASE WHEN x.Pagado > p.Plp_MontoTotal THEN p.Plp_MontoTotal ELSE x.Pagado END,
               Falta = CASE WHEN x.Pagado >= p.Plp_MontoTotal THEN 0 ELSE p.Plp_MontoTotal - x.Pagado END,
               NumCuotas = (SELECT COUNT(*) FROM @C c WHERE c.Plp_Id = p.Plp_Id),
               CuotasPagadas = (SELECT COUNT(*) FROM @C c WHERE c.Plp_Id = p.Plp_Id AND c.Estado = N'Pagada'),
               MontoVencido = ISNULL((SELECT SUM(c.Monto - c.Abonado) FROM @C c WHERE c.Plp_Id = p.Plp_Id AND c.Estado = N'Vencida'), 0),
               ProximaFecha = (SELECT MIN(c.Fecha) FROM @C c WHERE c.Plp_Id = p.Plp_Id AND c.Estado IN (N'Pendiente', N'Parcial')),
               Estado = CASE WHEN p.Plp_EsCancelado = 1 THEN N'Cancelado'
                             WHEN NOT EXISTS (SELECT 1 FROM @C c WHERE c.Plp_Id = p.Plp_Id AND c.Estado <> N'Pagada') THEN N'Completado'
                             WHEN EXISTS (SELECT 1 FROM @C c WHERE c.Plp_Id = p.Plp_Id AND c.Estado = N'Vencida') THEN N'Atrasado'
                             ELSE N'Al día' END,
               Notas = p.Plp_Notas, Creado = p.Plp_FechaCreacion, Usuario = u.Usu_Name,
               MotivoCancelacion = p.Plp_MotivoCancelacion,
               Cuotas = (SELECT c.Numero, c.Fecha, c.Monto, c.Abonado, c.Estado FROM @C c WHERE c.Plp_Id = p.Plp_Id ORDER BY c.Numero FOR JSON PATH)
        FROM finanza.tbPlanesPago p
        JOIN @P x ON x.Plp_Id = p.Plp_Id
        JOIN app.tbAlumnos a ON a.Alu_Id = p.Alu_Id
        JOIN app.tbPersonas pe ON pe.Per_Id = a.Per_Id
        LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = a.Niv_Id
        LEFT JOIN app.tbCursosNiveles g ON g.Cun_Id = a.Cun_Id
        LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
        LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = p.Plp_Usuario
        ORDER BY p.Plp_Id DESC FOR JSON PATH), N'[]');
END
GO

/* ---------- Promesas de pago ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_Promesas_Crear
    @Alu_Id int,
    @Fecha  date,
    @Monto  decimal(18,2),
    @Nota   nvarchar(300) = NULL,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id) THROW 50020, N'El alumno no existe.', 1;
    IF @Fecha IS NULL OR @Fecha < CAST(GETDATE() AS date) THROW 50031, N'La fecha prometida no puede ser anterior a hoy.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50032, N'El monto prometido debe ser mayor que cero.', 1;
    IF ISNULL((SELECT SUM(Cco_MontoPendiente) FROM finanza.tbCuentasCobrar
               WHERE Alu_Id = @Alu_Id AND Cco_EsEliminado = 0 AND Cco_MontoPendiente > 0 AND Epa_Id <> 4), 0) <= 0
        THROW 50025, N'El alumno no tiene deuda pendiente: no hay nada que acordar.', 1;

    INSERT INTO finanza.tbPromesasPago (Alu_Id, Prm_Fecha, Prm_Monto, Prm_Nota, Prm_Usuario) VALUES (@Alu_Id, @Fecha, @Monto, @Nota, @Usu_Id);
    DECLARE @Id int = SCOPE_IDENTITY();
    INSERT INTO finanza.tbCorrecciones (Alu_Id, Cor_Tipo, Cor_Detalle, Cor_Motivo, Cor_Monto, Cor_UsuarioRegistra)
    VALUES (@Alu_Id, N'Promesa de pago', CONCAT(N'Prometió pagar ', FORMAT(@Monto, 'N2'), N' el ', FORMAT(@Fecha, 'dd/MM/yyyy')),
            ISNULL(@Nota, N'Promesa de pago'), @Monto, @Usu_Id);
    SELECT Json = (SELECT PromesaId = @Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Promesas_Cancelar
    @Prm_Id int, @Motivo nvarchar(300), @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    DECLARE @Alu int, @Canc bit;
    SELECT @Alu = Alu_Id, @Canc = Prm_EsCancelada FROM finanza.tbPromesasPago WHERE Prm_Id = @Prm_Id;
    IF @Alu IS NULL THROW 50033, N'La promesa no existe.', 1;
    IF @Canc = 1 THROW 50034, N'La promesa ya está cancelada.', 1;
    IF @Motivo IS NULL THROW 50030, N'Escriba el motivo de la cancelación.', 1;
    UPDATE finanza.tbPromesasPago SET Prm_EsCancelada = 1, Prm_MotivoCancelacion = @Motivo,
           Prm_FechaCancelacion = SYSDATETIME(), Prm_UsuarioCancela = @Usu_Id WHERE Prm_Id = @Prm_Id;
    SELECT Json = (SELECT PromesaId = @Prm_Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_Promesas_Listar
    @Alu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(GETDATE() AS date);
    SELECT Json = ISNULL((
        SELECT PromesaId = q.Prm_Id, AlumnoId = q.Alu_Id, q.Alumno, q.Identidad, q.Nivel, q.Grado, q.Seccion,
               FechaPrometida = q.Prm_Fecha, Monto = q.Prm_Monto, Pagado = CASE WHEN q.Pagado > q.Prm_Monto THEN q.Prm_Monto ELSE q.Pagado END,
               Estado = CASE WHEN q.Prm_EsCancelada = 1 THEN N'Cancelada'
                             WHEN q.Pagado >= q.Prm_Monto THEN N'Cumplida'
                             WHEN q.Prm_Fecha < @Hoy THEN N'Incumplida'
                             ELSE N'Pendiente' END,
               DiasParaVencer = DATEDIFF(DAY, @Hoy, q.Prm_Fecha),
               Nota = q.Prm_Nota, Registrada = q.Prm_FechaRegistro, Usuario = q.Usuario, MotivoCancelacion = q.Prm_MotivoCancelacion
        FROM (
            SELECT pr.*,
                   Alumno = LTRIM(RTRIM(CONCAT(pe.Per_PrimerNombre, N' ', ISNULL(pe.Per_SegundoNombre, N''), N' ', pe.Per_ApellidoPaterno, N' ', ISNULL(pe.Per_ApellidoMaterno, N'')))),
                   Identidad = pe.Per_Identidad, Nivel = n.Niv_Descripcion, Grado = g.Cun_Descripcion, Seccion = s.Sec_Descripcion,
                   Usuario = u.Usu_Name,
                   Pagado = ISNULL((SELECT SUM(pg.Pag_MontoTotal) FROM finanza.tbPagos pg
                                    WHERE pg.Alu_Id = pr.Alu_Id AND pg.Pag_EsEliminado = 0 AND pg.Pag_EsAnulado = 0
                                      AND pg.Pag_FechaPago >= pr.Prm_FechaRegistro
                                      AND pg.Pag_FechaPago < DATEADD(DAY, 1, CAST(pr.Prm_Fecha AS datetime2))), 0)
            FROM finanza.tbPromesasPago pr
            JOIN app.tbAlumnos a ON a.Alu_Id = pr.Alu_Id
            JOIN app.tbPersonas pe ON pe.Per_Id = a.Per_Id
            LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = a.Niv_Id
            LEFT JOIN app.tbCursosNiveles g ON g.Cun_Id = a.Cun_Id
            LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
            LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = pr.Prm_Usuario
            WHERE (@Alu_Id IS NULL OR pr.Alu_Id = @Alu_Id)
        ) q
        ORDER BY q.Prm_Id DESC FOR JSON PATH), N'[]');
END
GO

/* ---------- Permisos ---------- */
INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT v.Nombre, 1, 0, 'Financiero'
FROM (VALUES (N'Planes y promesas de pago'), (N'Editar planes y promesas')) v(Nombre)
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = v.Nombre);

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM (VALUES (N'Planes y promesas de pago', 1), (N'Planes y promesas de pago', 1002), (N'Planes y promesas de pago', 1005), (N'Planes y promesas de pago', 1006),
             (N'Editar planes y promesas', 1), (N'Editar planes y promesas', 1005), (N'Editar planes y promesas', 1006)) r(Nombre, Rol_Id)
JOIN seguridad.tbPantallas p ON p.Pan_Descripcion = r.Nombre
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 118 completado.';
GO
