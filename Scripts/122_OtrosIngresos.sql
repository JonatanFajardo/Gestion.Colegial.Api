/* ======================================================================
   122 · Contabilidad: otros ingresos (lo que entra al colegio y no es cobranza)
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (IF NOT EXISTS / CREATE OR ALTER).
   Espejo de RosarioSIS (Accounting/Incomes.php y Categories.php): alquiler de instalaciones, donaciones,
   venta de uniformes, etc., con categoría, fecha, monto, forma de pago, referencia y nota.
   Un ingreso no se borra: se anula con motivo y queda su historial (igual que los gastos).
   Mismo cierre de mes que los gastos: en un mes cerrado no se registra, corrige ni anula.
   Cómo entran a los reportes SIN contarse dos veces con la cobranza (los pagos de alumnos siguen
   siendo solo cobranza; esto son filas aparte, en otra tabla):
     - Ingresos vs egresos (PR_Finanza_IngresosEgresos): Ingresos = cobranza + otros; columnas nuevas al final
       IngresosCobranza e IngresosOtros.
     - Estado de resultados del mes: filas «Otros ingresos: categoría» y «Total de ingresos».
     - Flujo de caja: TotalIngresos = cobranza + otros; columna nueva al final OtrosIngresos.
     - Dashboard financiero (KPIs): columna nueva al final OtrosIngresosMes (no cambia el % de cobranza).
     - Efectivo sin depositar y cuadre de efectivo: los otros ingresos en efectivo suman a la caja.
   Objetos: tbCategoriasIngreso, tbOtrosIngresos, PR_CategoriasIngreso_Listar/_Guardar,
            PR_OtrosIngresos_Listar/_Guardar/_Anular/_Historial, permisos, y los procedimientos
            de reportes y de efectivo ajustados.
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

/* ───────────────────────────── Tablas ───────────────────────────── */

IF OBJECT_ID('finanza.tbCategoriasIngreso') IS NULL
CREATE TABLE finanza.tbCategoriasIngreso (
    Cin_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCategoriasIngreso PRIMARY KEY,
    Cin_Nombre          nvarchar(80)  NOT NULL,
    Cin_Descripcion     nvarchar(200) NULL,
    Cin_EsActiva        bit           NOT NULL CONSTRAINT DF_tbCategoriasIngreso_EsActiva DEFAULT (1),
    Cin_UsuarioRegistra int           NULL,
    Cin_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbCategoriasIngreso_Fecha DEFAULT (SYSDATETIME()),
    Cin_UsuarioModifica int           NULL,
    Cin_FechaModifica   datetime2(0)  NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbCategoriasIngreso_Nombre')
    CREATE UNIQUE INDEX UX_tbCategoriasIngreso_Nombre ON finanza.tbCategoriasIngreso (Cin_Nombre);
GO

IF OBJECT_ID('finanza.tbOtrosIngresos') IS NULL
CREATE TABLE finanza.tbOtrosIngresos (
    Oin_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbOtrosIngresos PRIMARY KEY,
    Cin_Id              int            NOT NULL CONSTRAINT FK_tbOtrosIngresos_Categoria REFERENCES finanza.tbCategoriasIngreso (Cin_Id),
    Fpa_Id              int            NOT NULL CONSTRAINT FK_tbOtrosIngresos_FormaPago REFERENCES finanza.tbFormasPago (Fpa_Id),
    Oin_Fecha           date           NOT NULL,
    Oin_Monto           decimal(18,2)  NOT NULL CONSTRAINT CK_tbOtrosIngresos_Monto CHECK (Oin_Monto > 0),
    Oin_Descripcion     nvarchar(255)  NOT NULL,
    Oin_Pagador         nvarchar(150)  NULL,
    Oin_Referencia      nvarchar(100)  NULL,
    Oin_Nota            nvarchar(2000) NULL,
    Oin_EsAnulado       bit            NOT NULL CONSTRAINT DF_tbOtrosIngresos_EsAnulado DEFAULT (0),
    Oin_MotivoAnulacion nvarchar(300)  NULL,
    Oin_FechaAnulacion  datetime2(0)   NULL,
    Oin_UsuarioAnula    int            NULL,
    Oin_UsuarioRegistra int            NULL,
    Oin_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbOtrosIngresos_Fecha DEFAULT (SYSDATETIME()),
    Oin_UsuarioModifica int            NULL,
    Oin_FechaModifica   datetime2(0)   NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbOtrosIngresos_Fecha')
    CREATE INDEX IX_tbOtrosIngresos_Fecha ON finanza.tbOtrosIngresos (Oin_Fecha) INCLUDE (Oin_Monto, Cin_Id, Fpa_Id, Oin_EsAnulado);
GO

/* Categorías de arranque; se pueden cambiar en la pantalla. */
INSERT INTO finanza.tbCategoriasIngreso (Cin_Nombre, Cin_Descripcion)
SELECT x.Nombre, x.Descripcion
FROM (VALUES
    (N'Alquiler de instalaciones', N'Salones, cancha o auditorio prestados a terceros.'),
    (N'Donaciones',                N'Dinero donado al colegio por personas o empresas.'),
    (N'Venta de uniformes',        N'Uniformes y prendas que vende el colegio.'),
    (N'Venta de útiles y libros',  N'Libros, cuadernos y materiales vendidos.'),
    (N'Cantina y kiosco',          N'Lo que deja la cantina o el kiosco escolar.'),
    (N'Actividades y eventos',     N'Bingos, ferias, rifas y eventos para recaudar fondos.'),
    (N'Intereses y rendimientos',  N'Intereses ganados en cuentas del banco.'),
    (N'Otros ingresos',            N'Lo que no cabe en otra categoría.')
) x (Nombre, Descripcion)
WHERE NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasIngreso c WHERE c.Cin_Nombre = x.Nombre);
GO

/* ───────────────────────────── Categorías ───────────────────────────── */

CREATE OR ALTER PROCEDURE finanza.PR_CategoriasIngreso_Listar
    @Anio int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 SET @Anio = YEAR(app.FN_AhoraHonduras());
    DECLARE @Ini date = DATEFROMPARTS(@Anio, 1, 1), @Fin date = DATEFROMPARTS(@Anio + 1, 1, 1);
    SELECT ISNULL((
        SELECT c.Cin_Id, c.Cin_Nombre, c.Cin_Descripcion, c.Cin_EsActiva,
               (SELECT COUNT(*) FROM finanza.tbOtrosIngresos o WHERE o.Cin_Id = c.Cin_Id AND o.Oin_EsAnulado = 0 AND o.Oin_Fecha >= @Ini AND o.Oin_Fecha < @Fin) AS IngresosAnio,
               CAST(ISNULL((SELECT SUM(o.Oin_Monto) FROM finanza.tbOtrosIngresos o WHERE o.Cin_Id = c.Cin_Id AND o.Oin_EsAnulado = 0 AND o.Oin_Fecha >= @Ini AND o.Oin_Fecha < @Fin), 0) AS decimal(18,2)) AS MontoAnio
        FROM finanza.tbCategoriasIngreso c
        ORDER BY c.Cin_EsActiva DESC, c.Cin_Nombre
        FOR JSON PATH), N'[]') AS Json;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_CategoriasIngreso_Guardar
    @Cin_Id int = 0,
    @Nombre nvarchar(80),
    @Descripcion nvarchar(200) = NULL,
    @EsActiva bit = 1,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Cin_Id = ISNULL(@Cin_Id, 0);
    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    IF @Nombre IS NULL THROW 50090, N'Escriba el nombre de la categoría.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbCategoriasIngreso WHERE Cin_Nombre = @Nombre AND Cin_Id <> @Cin_Id)
        THROW 50090, N'Ya existe una categoría de ingreso con ese nombre.', 1;

    IF @Cin_Id = 0
    BEGIN
        INSERT INTO finanza.tbCategoriasIngreso (Cin_Nombre, Cin_Descripcion, Cin_EsActiva, Cin_UsuarioRegistra)
        VALUES (@Nombre, @Descripcion, ISNULL(@EsActiva, 1), @Usu_Id);
        SET @Cin_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('catingreso', @Cin_Id, 'creado', LEFT(@Nombre, 1000), @Usu_Id);
        SELECT (SELECT @Cin_Id AS Id, 'creado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasIngreso WHERE Cin_Id = @Cin_Id) THROW 50090, N'La categoría no existe.', 1;
    IF EXISTS (SELECT 1 FROM finanza.tbCategoriasIngreso WHERE Cin_Id = @Cin_Id AND Cin_Nombre = @Nombre
               AND ISNULL(Cin_Descripcion, N'') = ISNULL(@Descripcion, N'') AND Cin_EsActiva = ISNULL(@EsActiva, 1))
    BEGIN
        SELECT (SELECT @Cin_Id AS Id, 'sin-cambios' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
        RETURN;
    END
    UPDATE finanza.tbCategoriasIngreso
    SET Cin_Nombre = @Nombre, Cin_Descripcion = @Descripcion, Cin_EsActiva = ISNULL(@EsActiva, 1),
        Cin_UsuarioModifica = @Usu_Id, Cin_FechaModifica = SYSDATETIME()
    WHERE Cin_Id = @Cin_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('catingreso', @Cin_Id, 'corregido', LEFT(@Nombre + CASE WHEN ISNULL(@EsActiva, 1) = 0 THEN N' (desactivada)' ELSE N'' END, 1000), @Usu_Id);
    SELECT (SELECT @Cin_Id AS Id, 'guardado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

/* ───────────────────────────── Otros ingresos ───────────────────────────── */

-- Lista del rango + resumen (por categoría y por forma de pago) + indicadores (mes, año, categoría principal).
CREATE OR ALTER PROCEDURE finanza.PR_OtrosIngresos_Listar
    @Desde date,
    @Hasta date,
    @Cin_Id int = NULL,
    @Fpa_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde THROW 50090, N'Elija un rango de fechas válido.', 1;
    IF DATEDIFF(DAY, @Desde, @Hasta) > 3700 THROW 50090, N'Elija un rango de hasta 10 años.', 1;
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @IniMes date = DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1), @IniAnt date = DATEADD(MONTH, -1, DATEFROMPARTS(YEAR(@Hoy), MONTH(@Hoy), 1)),
            @IniAnio date = DATEFROMPARTS(YEAR(@Hoy), 1, 1);

    DECLARE @Filas nvarchar(max) = ISNULL((
        SELECT o.Oin_Id, o.Oin_Fecha, o.Oin_Monto, o.Oin_Descripcion, o.Oin_Pagador, o.Oin_Referencia, o.Oin_Nota,
               o.Cin_Id, c.Cin_Nombre AS Categoria, o.Fpa_Id, f.Fpa_Descripcion AS FormaPago,
               CAST(CASE WHEN o.Fpa_Id = @Efectivo THEN 1 ELSE 0 END AS bit) AS EsEfectivo,
               o.Oin_EsAnulado, o.Oin_MotivoAnulacion, o.Oin_FechaAnulacion, ua.Usu_Name AS UsuarioAnula,
               ur.Usu_Name AS UsuarioRegistra, o.Oin_FechaRegistra, um.Usu_Name AS UsuarioModifica, o.Oin_FechaModifica,
               finanza.FN_MesContableCerrado(o.Oin_Fecha) AS MesCerrado
        FROM finanza.tbOtrosIngresos o
        JOIN finanza.tbCategoriasIngreso c ON c.Cin_Id = o.Cin_Id
        JOIN finanza.tbFormasPago f ON f.Fpa_Id = o.Fpa_Id
        LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = o.Oin_UsuarioRegistra
        LEFT JOIN seguridad.tbUsuarios um ON um.Usu_Id = o.Oin_UsuarioModifica
        LEFT JOIN seguridad.tbUsuarios ua ON ua.Usu_Id = o.Oin_UsuarioAnula
        WHERE o.Oin_Fecha BETWEEN @Desde AND @Hasta
          AND (@Cin_Id IS NULL OR o.Cin_Id = @Cin_Id) AND (@Fpa_Id IS NULL OR o.Fpa_Id = @Fpa_Id)
        ORDER BY o.Oin_Fecha DESC, o.Oin_Id DESC
        FOR JSON PATH), N'[]');

    DECLARE @PorCat nvarchar(max) = ISNULL((
        SELECT c.Cin_Nombre AS Categoria, CAST(SUM(o.Oin_Monto) AS decimal(18,2)) AS Total, COUNT(*) AS Cantidad
        FROM finanza.tbOtrosIngresos o JOIN finanza.tbCategoriasIngreso c ON c.Cin_Id = o.Cin_Id
        WHERE o.Oin_EsAnulado = 0 AND o.Oin_Fecha BETWEEN @Desde AND @Hasta
          AND (@Cin_Id IS NULL OR o.Cin_Id = @Cin_Id) AND (@Fpa_Id IS NULL OR o.Fpa_Id = @Fpa_Id)
        GROUP BY c.Cin_Nombre ORDER BY SUM(o.Oin_Monto) DESC
        FOR JSON PATH), N'[]');

    DECLARE @PorForma nvarchar(max) = ISNULL((
        SELECT f.Fpa_Descripcion AS FormaPago, CAST(SUM(o.Oin_Monto) AS decimal(18,2)) AS Total, COUNT(*) AS Cantidad
        FROM finanza.tbOtrosIngresos o JOIN finanza.tbFormasPago f ON f.Fpa_Id = o.Fpa_Id
        WHERE o.Oin_EsAnulado = 0 AND o.Oin_Fecha BETWEEN @Desde AND @Hasta
          AND (@Cin_Id IS NULL OR o.Cin_Id = @Cin_Id) AND (@Fpa_Id IS NULL OR o.Fpa_Id = @Fpa_Id)
        GROUP BY f.Fpa_Descripcion ORDER BY SUM(o.Oin_Monto) DESC
        FOR JSON PATH), N'[]');

    DECLARE @Resumen nvarchar(max) = (
        SELECT CAST(ISNULL(SUM(CASE WHEN o.Oin_EsAnulado = 0 THEN o.Oin_Monto END), 0) AS decimal(18,2)) AS Total,
               COUNT(CASE WHEN o.Oin_EsAnulado = 0 THEN 1 END) AS Cantidad,
               COUNT(CASE WHEN o.Oin_EsAnulado = 1 THEN 1 END) AS Anulados
        FROM finanza.tbOtrosIngresos o
        WHERE o.Oin_Fecha BETWEEN @Desde AND @Hasta
          AND (@Cin_Id IS NULL OR o.Cin_Id = @Cin_Id) AND (@Fpa_Id IS NULL OR o.Fpa_Id = @Fpa_Id)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    DECLARE @Kpi nvarchar(max) = (
        SELECT CAST(ISNULL(SUM(CASE WHEN Oin_Fecha >= @IniMes THEN Oin_Monto END), 0) AS decimal(18,2)) AS IngresadoMes,
               COUNT(CASE WHEN Oin_Fecha >= @IniMes THEN 1 END) AS CantidadMes,
               CAST(ISNULL(SUM(CASE WHEN Oin_Fecha >= @IniAnt AND Oin_Fecha < @IniMes THEN Oin_Monto END), 0) AS decimal(18,2)) AS IngresadoMesAnterior,
               CAST(ISNULL(SUM(CASE WHEN Oin_Fecha >= @IniAnio THEN Oin_Monto END), 0) AS decimal(18,2)) AS IngresadoAnio,
               (SELECT TOP (1) c.Cin_Nombre FROM finanza.tbOtrosIngresos x JOIN finanza.tbCategoriasIngreso c ON c.Cin_Id = x.Cin_Id
                 WHERE x.Oin_EsAnulado = 0 AND x.Oin_Fecha >= @IniAnio AND x.Oin_Fecha <= @Hoy GROUP BY c.Cin_Nombre ORDER BY SUM(x.Oin_Monto) DESC) AS CategoriaPrincipal
        FROM finanza.tbOtrosIngresos
        WHERE Oin_EsAnulado = 0 AND Oin_Fecha >= (CASE WHEN @IniAnt < @IniAnio THEN @IniAnt ELSE @IniAnio END) AND Oin_Fecha <= @Hoy
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

    SELECT N'{"filas":' + @Filas + N',"resumen":' + ISNULL(@Resumen, N'{}') + N',"porCategoria":' + @PorCat
         + N',"porForma":' + @PorForma + N',"kpi":' + ISNULL(@Kpi, N'{}') + N'}' AS Json;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_OtrosIngresos_Guardar
    @Oin_Id      int = 0,
    @Cin_Id      int,
    @Fpa_Id      int,
    @Fecha       date,
    @Monto       decimal(18,2),
    @Descripcion nvarchar(255),
    @Pagador     nvarchar(150) = NULL,
    @Referencia  nvarchar(100) = NULL,
    @Nota        nvarchar(2000) = NULL,
    @Usu_Id      int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Oin_Id = ISNULL(@Oin_Id, 0);
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Pagador = NULLIF(LTRIM(RTRIM(@Pagador)), N'');
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();

    IF @Descripcion IS NULL THROW 50090, N'Escriba de qué es el ingreso.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50090, N'El monto debe ser mayor que cero.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;
    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del ingreso.', 1;
    IF @Fecha > @Hoy THROW 50090, N'Un ingreso no puede tener fecha futura.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND ISNULL(Fpa_EsEliminado, 0) = 0)
        THROW 50090, N'Elija cómo se recibió el dinero.', 1;
    IF @Fpa_Id <> @Efectivo AND @Referencia IS NULL
        THROW 50090, N'Agregue la referencia (número de cheque, transferencia o voucher).', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1
        THROW 50090, N'Ese mes está cerrado: no se pueden registrar ni cambiar ingresos con esa fecha.', 1;

    DECLARE @Antes TABLE (Cin_Id int, Fpa_Id int, Oin_Fecha date, Oin_Monto decimal(18,2), Oin_Descripcion nvarchar(255),
                          Oin_Pagador nvarchar(150), Oin_Referencia nvarchar(100), Oin_Nota nvarchar(2000), Oin_EsAnulado bit);
    IF @Oin_Id > 0
    BEGIN
        INSERT INTO @Antes SELECT Cin_Id, Fpa_Id, Oin_Fecha, Oin_Monto, Oin_Descripcion, Oin_Pagador, Oin_Referencia, Oin_Nota, Oin_EsAnulado
        FROM finanza.tbOtrosIngresos WHERE Oin_Id = @Oin_Id;
        IF NOT EXISTS (SELECT 1 FROM @Antes) THROW 50090, N'El ingreso no existe.', 1;
        IF EXISTS (SELECT 1 FROM @Antes WHERE Oin_EsAnulado = 1) THROW 50090, N'El ingreso está anulado: no se puede corregir.', 1;
        IF EXISTS (SELECT 1 FROM @Antes WHERE finanza.FN_MesContableCerrado(Oin_Fecha) = 1)
            THROW 50090, N'El mes de ese ingreso está cerrado: no se puede corregir.', 1;
    END

    IF NOT EXISTS (SELECT 1 FROM finanza.tbCategoriasIngreso WHERE Cin_Id = @Cin_Id
                   AND (Cin_EsActiva = 1 OR EXISTS (SELECT 1 FROM @Antes a WHERE a.Cin_Id = @Cin_Id)))
        THROW 50090, N'Elija el tipo de ingreso (una categoría activa).', 1;

    BEGIN TRAN;
    IF @Oin_Id = 0
    BEGIN
        INSERT INTO finanza.tbOtrosIngresos (Cin_Id, Fpa_Id, Oin_Fecha, Oin_Monto, Oin_Descripcion, Oin_Pagador, Oin_Referencia, Oin_Nota, Oin_UsuarioRegistra)
        VALUES (@Cin_Id, @Fpa_Id, @Fecha, ROUND(@Monto, 2), @Descripcion, @Pagador, @Referencia, @Nota, @Usu_Id);
        SET @Oin_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        SELECT 'ingreso', @Oin_Id, 'registrado',
               finanza.FN_Lempiras(@Monto) + N' · ' + c.Cin_Nombre + N' · ' + f.Fpa_Descripcion + N' · ' + FORMAT(@Fecha, 'dd/MM/yyyy'), @Usu_Id
        FROM finanza.tbCategoriasIngreso c CROSS JOIN finanza.tbFormasPago f
        WHERE c.Cin_Id = @Cin_Id AND f.Fpa_Id = @Fpa_Id;
        COMMIT;
        SELECT (SELECT @Oin_Id AS Id, 'registrado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
        RETURN;
    END

    DECLARE @Cambios nvarchar(1000);
    SELECT @Cambios = CONCAT_WS(N'; ',
        CASE WHEN a.Oin_Fecha <> @Fecha THEN N'Fecha: ' + FORMAT(a.Oin_Fecha, 'dd/MM/yyyy') + N' → ' + FORMAT(@Fecha, 'dd/MM/yyyy') END,
        CASE WHEN a.Oin_Monto <> ROUND(@Monto, 2) THEN N'Monto: ' + finanza.FN_Lempiras(a.Oin_Monto) + N' → ' + finanza.FN_Lempiras(@Monto) END,
        CASE WHEN a.Cin_Id <> @Cin_Id THEN N'Categoría: ' + ca.Cin_Nombre + N' → ' + cn.Cin_Nombre END,
        CASE WHEN a.Fpa_Id <> @Fpa_Id THEN N'Forma de pago: ' + fa.Fpa_Descripcion + N' → ' + fn.Fpa_Descripcion END,
        CASE WHEN a.Oin_Descripcion <> @Descripcion THEN N'Descripción: «' + a.Oin_Descripcion + N'» → «' + @Descripcion + N'»' END,
        CASE WHEN ISNULL(a.Oin_Pagador, N'') <> ISNULL(@Pagador, N'') THEN N'Quién pagó: «' + ISNULL(a.Oin_Pagador, N'') + N'» → «' + ISNULL(@Pagador, N'') + N'»' END,
        CASE WHEN ISNULL(a.Oin_Referencia, N'') <> ISNULL(@Referencia, N'') THEN N'Referencia: «' + ISNULL(a.Oin_Referencia, N'') + N'» → «' + ISNULL(@Referencia, N'') + N'»' END,
        CASE WHEN ISNULL(a.Oin_Nota, N'') <> ISNULL(@Nota, N'') THEN N'Se cambió la nota' END)
    FROM @Antes a
    JOIN finanza.tbCategoriasIngreso ca ON ca.Cin_Id = a.Cin_Id
    JOIN finanza.tbCategoriasIngreso cn ON cn.Cin_Id = @Cin_Id
    JOIN finanza.tbFormasPago fa ON fa.Fpa_Id = a.Fpa_Id
    JOIN finanza.tbFormasPago fn ON fn.Fpa_Id = @Fpa_Id;

    IF NULLIF(@Cambios, N'') IS NULL
    BEGIN
        COMMIT;
        SELECT (SELECT @Oin_Id AS Id, 'sin-cambios' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
        RETURN;
    END

    UPDATE finanza.tbOtrosIngresos
    SET Cin_Id = @Cin_Id, Fpa_Id = @Fpa_Id, Oin_Fecha = @Fecha, Oin_Monto = ROUND(@Monto, 2), Oin_Descripcion = @Descripcion,
        Oin_Pagador = @Pagador, Oin_Referencia = @Referencia, Oin_Nota = @Nota,
        Oin_UsuarioModifica = @Usu_Id, Oin_FechaModifica = SYSDATETIME()
    WHERE Oin_Id = @Oin_Id AND Oin_EsAnulado = 0;
    IF @@ROWCOUNT = 0 THROW 50090, N'El ingreso ya no se puede corregir.', 1;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('ingreso', @Oin_Id, 'corregido', LEFT(@Cambios, 1000), @Usu_Id);
    COMMIT;
    SELECT (SELECT @Oin_Id AS Id, 'corregido' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_OtrosIngresos_Anular
    @Oin_Id int,
    @Motivo nvarchar(300),
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50090, N'Escriba por qué se anula el ingreso.', 1;
    DECLARE @Fecha date, @Anulado bit;
    SELECT @Fecha = Oin_Fecha, @Anulado = Oin_EsAnulado FROM finanza.tbOtrosIngresos WHERE Oin_Id = @Oin_Id;
    IF @Fecha IS NULL THROW 50090, N'El ingreso no existe.', 1;
    IF @Anulado = 1 THROW 50090, N'El ingreso ya está anulado.', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1 THROW 50090, N'El mes de ese ingreso está cerrado: no se puede anular.', 1;
    BEGIN TRAN;
    UPDATE finanza.tbOtrosIngresos
    SET Oin_EsAnulado = 1, Oin_MotivoAnulacion = @Motivo, Oin_FechaAnulacion = SYSDATETIME(), Oin_UsuarioAnula = @Usu_Id
    WHERE Oin_Id = @Oin_Id AND Oin_EsAnulado = 0;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('ingreso', @Oin_Id, 'anulado', LEFT(@Motivo, 1000), @Usu_Id);
    COMMIT;
    SELECT (SELECT @Oin_Id AS Id, 'anulado' AS Estado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS Json;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_OtrosIngresos_Historial
    @Oin_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ISNULL((
        SELECT h.Ehi_Accion, h.Ehi_Detalle, h.Ehi_Fecha, u.Usu_Name AS Usuario
        FROM finanza.tbEgresosHistorial h LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = h.Usu_Id
        WHERE h.Ehi_Entidad = 'ingreso' AND h.Ehi_EntidadId = @Oin_Id
        ORDER BY h.Ehi_Fecha DESC, h.Ehi_Id DESC
        FOR JSON PATH), N'[]') AS Json;
END
GO

/* ───────────────────────────── Permisos ───────────────────────────── */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Otros ingresos',           N'|admin|contador|consulta|'),
    (N'Registrar otros ingresos', N'|admin|contador|');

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

/* ───────────────────────────── Reportes y efectivo: suman los otros ingresos ───────────────────────────── */

-- Efectivo sin depositar: suma los otros ingresos recibidos en efectivo (script 122).
-- Mismo cálculo del script 095 (misma firma) y suma el saldo inicial vigente si su fecha ya llegó.
CREATE OR ALTER FUNCTION finanza.FN_EfectivoSinDepositar (@Hasta date, @ExcluirGasId int, @ExcluirDepId int)
RETURNS decimal(18,2)
AS
BEGIN
    DECLARE @Efectivo int = finanza.FN_FormaPagoEfectivo();
    DECLARE @Limite datetime2(0) = DATEADD(DAY, 1, CAST(@Hasta AS datetime2(0)));
    RETURN
        ISNULL((SELECT SUM(s.Sie_Monto) FROM finanza.tbSaldoInicialEfectivo s
                WHERE s.Sie_EsAnulado = 0 AND s.Sie_Fecha <= @Hasta), 0)
      + ISNULL((SELECT SUM(p.Pag_MontoTotal) FROM finanza.tbPagos p
                WHERE p.Fpa_Id = @Efectivo AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
                  AND p.Pag_FechaPago < @Limite), 0)
      + ISNULL((SELECT SUM(o.Oin_Monto) FROM finanza.tbOtrosIngresos o
                WHERE o.Fpa_Id = @Efectivo AND o.Oin_EsAnulado = 0 AND o.Oin_Fecha <= @Hasta), 0)
      - ISNULL((SELECT SUM(g.Gas_Monto) FROM finanza.tbGastos g
                WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha <= @Hasta
                  AND (@ExcluirGasId IS NULL OR g.Gas_Id <> @ExcluirGasId)), 0)
      - ISNULL((SELECT SUM(d.Dep_Monto) FROM finanza.tbDepositosBanco d
                WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha <= @Hasta
                  AND (@ExcluirDepId IS NULL OR d.Dep_Id <> @ExcluirDepId)), 0);
END
GO

-- Cuadre de efectivo: los otros ingresos en efectivo cuentan como efectivo cobrado (script 122).
-- Cuadre por día o mes: el saldo inicial vigente entra el día de su fecha (columna nueva al final:
-- SaldoApertura). Sin saldo inicial queda 0 y el resultado es el de siempre.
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
               CAST(0 AS decimal(18,2)) AS Gasto, CAST(0 AS decimal(18,2)) AS Depositado, 0 AS NDep,
               CAST(0 AS decimal(18,2)) AS Apertura
        FROM finanza.tbPagos p
        WHERE p.Fpa_Id = @Efectivo AND p.Pag_EsEliminado = 0 AND ISNULL(p.Pag_EsAnulado, 0) = 0
          AND p.Pag_FechaPago >= @Desde AND p.Pag_FechaPago < @Limite
        UNION ALL
        SELECT o.Oin_Fecha, o.Oin_Monto, 0, 0, 0, 0
        FROM finanza.tbOtrosIngresos o
        WHERE o.Fpa_Id = @Efectivo AND o.Oin_EsAnulado = 0 AND o.Oin_Fecha BETWEEN @Desde AND @Hasta
        UNION ALL
        SELECT g.Gas_Fecha, 0, g.Gas_Monto, 0, 0, 0
        FROM finanza.tbGastos g
        WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha BETWEEN @Desde AND @Hasta
        UNION ALL
        SELECT d.Dep_Fecha, 0, 0, d.Dep_Monto, 1, 0
        FROM finanza.tbDepositosBanco d
        WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha BETWEEN @Desde AND @Hasta
        UNION ALL
        SELECT s.Sie_Fecha, 0, 0, 0, 0, s.Sie_Monto
        FROM finanza.tbSaldoInicialEfectivo s
        WHERE s.Sie_EsAnulado = 0 AND s.Sie_Fecha BETWEEN @Desde AND @Hasta
    ),
    per AS (
        SELECT CASE WHEN @Agrupar = 'mes' THEN DATEFROMPARTS(YEAR(Dia), MONTH(Dia), 1) ELSE Dia END AS Periodo,
               SUM(Cobrado) AS Cobrado, SUM(Gasto) AS Gasto, SUM(Depositado) AS Depositado, SUM(NDep) AS NDep,
               SUM(Apertura) AS Apertura
        FROM mov
        GROUP BY CASE WHEN @Agrupar = 'mes' THEN DATEFROMPARTS(YEAR(Dia), MONTH(Dia), 1) ELSE Dia END
    )
    SELECT Periodo,
           CAST(CASE WHEN @Agrupar = 'mes' THEN app.FN_NombreMes(MONTH(Periodo)) + N' ' + CAST(YEAR(Periodo) AS nvarchar(4))
                     ELSE CONVERT(nvarchar(10), Periodo, 103) END AS nvarchar(30)) AS Etiqueta,
           CAST(Cobrado AS decimal(18,2)) AS EfectivoCobrado,
           CAST(Gasto AS decimal(18,2)) AS GastosEfectivo,
           CAST(Depositado AS decimal(18,2)) AS Depositado,
           CAST(Apertura + Cobrado - Gasto - Depositado AS decimal(18,2)) AS Diferencia,
           CAST(@SaldoInicial + SUM(Apertura + Cobrado - Gasto - Depositado) OVER (ORDER BY Periodo ROWS UNBOUNDED PRECEDING) AS decimal(18,2)) AS PorDepositar,
           NDep AS Depositos,
           @SaldoInicial AS SaldoInicial,
           CAST(Apertura AS decimal(18,2)) AS SaldoApertura
    FROM per
    ORDER BY Periodo;
END
GO

-- Ingresos vs egresos del año: Ingresos = cobranza + otros ingresos; columnas nuevas al final (script 122).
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
    otr AS (
        SELECT MONTH(o.Oin_Fecha) AS Mes, SUM(o.Oin_Monto) AS Monto
        FROM finanza.tbOtrosIngresos o
        WHERE o.Oin_EsAnulado = 0 AND o.Oin_Fecha >= @Ini AND o.Oin_Fecha < @Fin
        GROUP BY MONTH(o.Oin_Fecha)
    ),
    egr AS (
        SELECT MONTH(g.Gas_Fecha) AS Mes, SUM(g.Gas_Monto) AS Monto
        FROM finanza.tbGastos g
        WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @Ini AND g.Gas_Fecha < @Fin
        GROUP BY MONTH(g.Gas_Fecha)
    ),
    t AS (
        SELECT m.Mes, ISNULL(i.Monto, 0) AS Cobranza, ISNULL(o.Monto, 0) AS Otros, ISNULL(e.Monto, 0) AS Egresos
        FROM meses m LEFT JOIN ing i ON i.Mes = m.Mes LEFT JOIN otr o ON o.Mes = m.Mes LEFT JOIN egr e ON e.Mes = m.Mes
    )
    SELECT t.Mes, app.FN_NombreMes(t.Mes) AS NombreMes,
           CAST(t.Cobranza + t.Otros AS decimal(18,2)) AS Ingresos,
           CAST(t.Egresos AS decimal(18,2)) AS Egresos,
           CAST(t.Cobranza + t.Otros - t.Egresos AS decimal(18,2)) AS Resultado,
           CAST(SUM(t.Cobranza + t.Otros - t.Egresos) OVER (ORDER BY t.Mes ROWS UNBOUNDED PRECEDING) AS decimal(18,2)) AS ResultadoAcumulado,
           CAST(CASE WHEN t.Cobranza + t.Otros = 0 THEN NULL
                     ELSE (t.Cobranza + t.Otros - t.Egresos) * 100.0 / (t.Cobranza + t.Otros) END AS decimal(9,1)) AS Margen,
           CAST(t.Cobranza AS decimal(18,2)) AS IngresosCobranza,
           CAST(t.Otros AS decimal(18,2)) AS IngresosOtros
    FROM t
    ORDER BY t.Mes;
END
GO

-- Estado de resultados del mes: suma las filas de otros ingresos (script 122).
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
            @TotalDescuentos decimal(18,2), @CuentasPendientes decimal(18,2), @TotalMorosos decimal(18,2),
            @TotalOtros decimal(18,2);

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

    -- Otros ingresos (alquileres, donaciones, ventas…): aparte de la cobranza, por categoría.
    INSERT INTO @Filas (Orden, Concepto, Monto, Tipo)
    SELECT 200 + ROW_NUMBER() OVER (ORDER BY SUM(o.Oin_Monto) DESC), N'Otros ingresos: ' + c.Cin_Nombre, SUM(o.Oin_Monto), N'Ingreso'
    FROM [finanza].[tbOtrosIngresos] o
    JOIN [finanza].[tbCategoriasIngreso] c ON c.Cin_Id = o.Cin_Id
    WHERE o.Oin_EsAnulado = 0 AND o.Oin_Fecha >= @Inicio AND o.Oin_Fecha < @Fin
    GROUP BY c.Cin_Nombre;
    SELECT @TotalOtros = ISNULL(SUM(Monto), 0) FROM @Filas WHERE Orden BETWEEN 201 AND 299;
    IF @TotalOtros > 0
    BEGIN
        INSERT INTO @Filas VALUES (299, N'Total de otros ingresos', @TotalOtros, N'Total');
        INSERT INTO @Filas VALUES (300, N'Total de ingresos (cobranza + otros)', @TotalCobrado + @TotalOtros, N'Total');
    END

    -- Egresos: gastos registrados (no anulados) del mes, por categoría, en negativo.
    INSERT INTO @Filas (Orden, Concepto, Monto, Tipo)
    SELECT 400 + ROW_NUMBER() OVER (ORDER BY SUM(g.Gas_Monto) DESC), N'Gasto: ' + cg.Cga_Nombre, -SUM(g.Gas_Monto), N'Gasto'
    FROM [finanza].[tbGastos] g
    JOIN [finanza].[tbCategoriasGasto] cg ON cg.Cga_Id = g.Cga_Id
    WHERE g.Gas_EsAnulado = 0 AND g.Gas_Fecha >= @Inicio AND g.Gas_Fecha < @Fin
    GROUP BY cg.Cga_Nombre;

    SELECT @TotalGastos = ISNULL(-SUM(Monto), 0) FROM @Filas WHERE Tipo = N'Gasto';
    INSERT INTO @Filas VALUES (499, N'Total de gastos', -@TotalGastos, N'Total');
    INSERT INTO @Filas VALUES (500, N'Resultado del mes (ingresos menos gastos)', @TotalCobrado + ISNULL(@TotalOtros, 0) - @TotalGastos, N'Resultado');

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

    INSERT INTO @Filas VALUES (600, N'Descuentos aplicados a los cargos del mes', @TotalDescuentos, N'Informativo');
    INSERT INTO @Filas VALUES (601, N'Saldo pendiente de los cargos del mes', @CuentasPendientes, N'Informativo');
    INSERT INTO @Filas VALUES (602, N'De ese saldo, ya vencido (morosos)', @TotalMorosos, N'Informativo');

    SELECT Concepto, Monto, Tipo FROM @Filas ORDER BY Orden;
END
GO

-- Flujo de caja: TotalIngresos incluye los otros ingresos; columna nueva OtrosIngresos al final (script 122).
CREATE OR ALTER PROCEDURE [finanza].[PR_Finanza_FlujoCaja]
    @Anio INT
AS
BEGIN
    SET NOCOUNT ON;

    WITH Meses AS (
        SELECT 1 AS Mes, N'Enero'      AS NombreMes UNION ALL
        SELECT 2,        N'Febrero'              UNION ALL
        SELECT 3,        N'Marzo'                UNION ALL
        SELECT 4,        N'Abril'                UNION ALL
        SELECT 5,        N'Mayo'                 UNION ALL
        SELECT 6,        N'Junio'                UNION ALL
        SELECT 7,        N'Julio'                UNION ALL
        SELECT 8,        N'Agosto'               UNION ALL
        SELECT 9,        N'Septiembre'           UNION ALL
        SELECT 10,       N'Octubre'              UNION ALL
        SELECT 11,       N'Noviembre'            UNION ALL
        SELECT 12,       N'Diciembre'
    ),
    Ingresos AS (
        SELECT
            MONTH(p.Pag_FechaPago)          AS Mes,
            ISNULL(SUM(p.Pag_MontoTotal), 0) AS TotalIngresos
        FROM [finanza].[tbPagos] p
        WHERE YEAR(p.Pag_FechaPago) = @Anio
          AND p.Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
        GROUP BY MONTH(p.Pag_FechaPago)
    ),
    Otros AS (
        SELECT MONTH(o.Oin_Fecha) AS Mes, ISNULL(SUM(o.Oin_Monto), 0) AS TotalOtros
        FROM [finanza].[tbOtrosIngresos] o
        WHERE YEAR(o.Oin_Fecha) = @Anio AND o.Oin_EsAnulado = 0
        GROUP BY MONTH(o.Oin_Fecha)
    ),
    Pendientes AS (
        SELECT
            c.Cco_Mes                               AS Mes,
            ISNULL(SUM(c.Cco_MontoPendiente), 0)    AS TotalPendiente
        FROM [finanza].[tbCuentasCobrar] c
        WHERE c.Cco_Anio = @Anio
          AND c.Cco_EsEliminado = 0
          AND c.Cco_MontoPendiente > 0
        GROUP BY c.Cco_Mes
    )
    SELECT
        m.Mes,
        m.NombreMes,
        ISNULL(i.TotalIngresos,  0) + ISNULL(o.TotalOtros, 0) AS TotalIngresos,
        ISNULL(p.TotalPendiente, 0)                           AS TotalPendiente,
        ISNULL(i.TotalIngresos,  0) + ISNULL(o.TotalOtros, 0) - ISNULL(p.TotalPendiente, 0) AS SaldoNeto,
        ISNULL(o.TotalOtros, 0)                               AS OtrosIngresos
    FROM Meses m
    LEFT JOIN Ingresos  i ON m.Mes = i.Mes
    LEFT JOIN Otros o ON m.Mes = o.Mes
    LEFT JOIN Pendientes p ON m.Mes = p.Mes
    ORDER BY m.Mes;
END
GO

-- Dashboard financiero: el % de cobranza no cambia; solo se agrega OtrosIngresosMes al final de los KPIs (script 122).
CREATE OR ALTER PROCEDURE [app].[PR_DashboardFinanciero_Resumen]
    @Anio INT = NULL,
    @Mes  INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL SET @Anio = YEAR(GETDATE());
    IF @Mes  IS NULL SET @Mes  = MONTH(GETDATE());

    DECLARE @Hoy           DATE = CAST(GETDATE() AS DATE);
    DECLARE @PrimerDiaMes  DATE = DATEFROMPARTS(@Anio, @Mes, 1);
    DECLARE @UltimoDiaMes  DATE = EOMONTH(@PrimerDiaMes);
    DECLARE @Hace12MesIni  DATE = DATEADD(MONTH, -11, DATEFROMPARTS(@Anio, @Mes, 1));
    DECLARE @ProximoSemana DATE = DATEADD(DAY, 7, @Hoy);

    -- ── RS1: KPIs Financieros ────────────────────────────────────────────
    DECLARE @TotalFacturadoMes  DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoTotal)
                                                        FROM finanza.tbCuentasCobrar
                                                        WHERE Cco_EsEliminado = 0
                                                          AND Cco_Anio = @Anio AND Cco_Mes = @Mes), 0);
    DECLARE @TotalCobradoMes    DECIMAL(18,2) = ISNULL((SELECT SUM(Pag_MontoTotal)
                                                        FROM finanza.tbPagos
                                                        WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                                                          AND YEAR(Pag_FechaPago) = @Anio
                                                          AND MONTH(Pag_FechaPago) = @Mes), 0);
    DECLARE @TotalPendiente     DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoPendiente)
                                                        FROM finanza.tbCuentasCobrar
                                                        WHERE Cco_EsEliminado = 0
                                                          AND Cco_MontoPendiente > 0), 0);
    DECLARE @TotalMora          DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoMora)
                                                        FROM finanza.tbCuentasCobrar
                                                        WHERE Cco_EsEliminado = 0
                                                          AND Cco_MontoMora > 0), 0);
    DECLARE @CantidadPagosMes   INT = ISNULL((SELECT COUNT(*) FROM finanza.tbPagos
                                              WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                                                AND YEAR(Pag_FechaPago) = @Anio
                                                AND MONTH(Pag_FechaPago) = @Mes), 0);
    DECLARE @AlumnosConPagos    INT = ISNULL((SELECT COUNT(DISTINCT Alu_Id) FROM finanza.tbPagos
                                              WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                                                AND YEAR(Pag_FechaPago) = @Anio
                                                AND MONTH(Pag_FechaPago) = @Mes), 0);
    DECLARE @AlumnosMorosos     INT = ISNULL((SELECT COUNT(DISTINCT Alu_Id) FROM finanza.tbCuentasCobrar
                                              WHERE Cco_EsEliminado = 0
                                                AND Cco_FechaVencimiento < @Hoy
                                                AND Cco_MontoPendiente > 0), 0);
    DECLARE @OtrosIngresosMes   DECIMAL(18,2) = ISNULL((SELECT SUM(Oin_Monto) FROM finanza.tbOtrosIngresos
                                                        WHERE Oin_EsAnulado = 0
                                                          AND YEAR(Oin_Fecha) = @Anio AND MONTH(Oin_Fecha) = @Mes), 0);
    DECLARE @CuentasActivas     INT = ISNULL((SELECT COUNT(*) FROM finanza.tbCuentasCobrar
                                              WHERE Cco_EsEliminado = 0
                                                AND Cco_MontoPendiente > 0), 0);

    SELECT
        @TotalFacturadoMes AS TotalFacturadoMes,
        @TotalCobradoMes   AS TotalCobradoMes,
        @TotalPendiente    AS TotalPendiente,
        @TotalMora         AS TotalMora,
        CASE WHEN @TotalFacturadoMes > 0
             THEN CAST((@TotalCobradoMes * 100.0 / @TotalFacturadoMes) AS DECIMAL(10,2))
             ELSE 0 END AS PorcentajeCobranza,
        @CantidadPagosMes  AS CantidadPagosMes,
        CASE WHEN @CantidadPagosMes > 0
             THEN CAST(@TotalCobradoMes / @CantidadPagosMes AS DECIMAL(18,2))
             ELSE 0 END AS TicketPromedioMes,
        @AlumnosConPagos   AS AlumnosConPagos,
        @AlumnosMorosos    AS AlumnosMorosos,
        @CuentasActivas    AS CuentasActivas,
        @OtrosIngresosMes  AS OtrosIngresosMes;

    -- ── RS2: Ingresos Mensuales (últimos 12 meses) ───────────────────────
    ;WITH Meses AS (
        SELECT TOP 12
            DATEADD(MONTH, -1 * (ROW_NUMBER() OVER (ORDER BY (SELECT 1)) - 1),
                    DATEFROMPARTS(@Anio, @Mes, 1)) AS Fecha
        FROM sys.columns
    )
    SELECT
        MONTH(m.Fecha) AS Mes,
        YEAR(m.Fecha)  AS Anio,
        UPPER(LEFT(DATENAME(MONTH, m.Fecha), 3)) + ' ' + RIGHT(CAST(YEAR(m.Fecha) AS VARCHAR), 2) AS EtiquetaMes,
        ISNULL((SELECT SUM(Cco_MontoTotal) FROM finanza.tbCuentasCobrar
                WHERE Cco_EsEliminado = 0
                  AND Cco_Anio = YEAR(m.Fecha) AND Cco_Mes = MONTH(m.Fecha)), 0) AS Facturado,
        ISNULL((SELECT SUM(Pag_MontoTotal) FROM finanza.tbPagos
                WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                  AND YEAR(Pag_FechaPago) = YEAR(m.Fecha)
                  AND MONTH(Pag_FechaPago) = MONTH(m.Fecha)), 0) AS Cobrado,
        ISNULL((SELECT SUM(Cco_MontoPendiente) FROM finanza.tbCuentasCobrar
                WHERE Cco_EsEliminado = 0
                  AND Cco_Anio = YEAR(m.Fecha) AND Cco_Mes = MONTH(m.Fecha)), 0) AS Pendiente
    FROM Meses m
    ORDER BY YEAR(m.Fecha), MONTH(m.Fecha);

    -- ── RS3: Cobros por Forma de Pago (mes actual) ───────────────────────
    SELECT
        f.Fpa_Descripcion,
        ISNULL(SUM(p.Pag_MontoTotal), 0) AS Total,
        COUNT(p.Pag_Id) AS Cantidad
    FROM finanza.tbFormasPago f
    LEFT JOIN finanza.tbPagos p ON p.Fpa_Id = f.Fpa_Id
        AND p.Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
        AND YEAR(p.Pag_FechaPago) = @Anio
        AND MONTH(p.Pag_FechaPago) = @Mes
    WHERE f.Fpa_EsEliminado = 0 AND f.Fpa_EsActivo = 1
    GROUP BY f.Fpa_Descripcion
    HAVING COUNT(p.Pag_Id) > 0
    ORDER BY Total DESC;

    -- ── RS4: Morosidad por Concepto ──────────────────────────────────────
    SELECT
        cp.Cpa_Descripcion,
        COUNT(c.Cco_Id) AS CuentasMorosas,
        ISNULL(SUM(c.Cco_MontoPendiente), 0) AS MontoMoroso
    FROM finanza.tbConceptosPago cp
    INNER JOIN finanza.tbCuentasCobrar c ON c.Cpa_Id = cp.Cpa_Id
    WHERE c.Cco_EsEliminado = 0
      AND c.Cco_FechaVencimiento < @Hoy
      AND c.Cco_MontoPendiente > 0
    GROUP BY cp.Cpa_Descripcion
    ORDER BY MontoMoroso DESC;

    -- ── RS5: Top 10 Alumnos Morosos ──────────────────────────────────────
    SELECT TOP 10
        a.Alu_Id,
        LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS NombreAlumno,
        ISNULL(cu.Cur_Nombre, '—') AS Curso,
        SUM(c.Cco_MontoPendiente) AS MontoMoroso,
        COUNT(c.Cco_Id) AS CuentasVencidas,
        DATEDIFF(DAY, MIN(c.Cco_FechaVencimiento), @Hoy) AS DiasVencido,
        p.Per_Imagen
    FROM finanza.tbCuentasCobrar c
    INNER JOIN app.tbAlumnos  a  ON a.Alu_Id = c.Alu_Id
    INNER JOIN app.tbPersonas p  ON p.Per_Id = a.Per_Id
    LEFT  JOIN app.tbCursos   cu ON cu.Cur_Id = a.Cur_Id
    WHERE c.Cco_EsEliminado = 0
      AND c.Cco_FechaVencimiento < @Hoy
      AND c.Cco_MontoPendiente > 0
    GROUP BY a.Alu_Id, p.Per_PrimerNombre, p.Per_ApellidoPaterno, cu.Cur_Nombre, p.Per_Imagen
    ORDER BY MontoMoroso DESC;

    -- ── RS6: Cobros por Día (mes seleccionado) ───────────────────────────
    ;WITH Dias AS (
        SELECT @PrimerDiaMes AS Fecha
        UNION ALL
        SELECT DATEADD(DAY, 1, Fecha) FROM Dias WHERE Fecha < @UltimoDiaMes
    )
    SELECT
        DAY(d.Fecha) AS Dia,
        d.Fecha,
        ISNULL((SELECT SUM(Pag_MontoTotal) FROM finanza.tbPagos
                WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                  AND CAST(Pag_FechaPago AS DATE) = d.Fecha), 0) AS Total,
        ISNULL((SELECT COUNT(*) FROM finanza.tbPagos
                WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
                  AND CAST(Pag_FechaPago AS DATE) = d.Fecha), 0) AS Cantidad
    FROM Dias d
    ORDER BY d.Fecha
    OPTION (MAXRECURSION 35);

    -- ── RS7: Estado de Cartera (Cobrado / Pendiente / Mora) ──────────────
    DECLARE @Cobrado DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoTotal - Cco_MontoPendiente)
                                              FROM finanza.tbCuentasCobrar
                                              WHERE Cco_EsEliminado = 0), 0);
    DECLARE @Pendiente DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoPendiente - ISNULL(Cco_MontoMora,0))
                                                FROM finanza.tbCuentasCobrar
                                                WHERE Cco_EsEliminado = 0
                                                  AND Cco_FechaVencimiento >= @Hoy
                                                  AND Cco_MontoPendiente > 0), 0);
    DECLARE @MoraTotal DECIMAL(18,2) = ISNULL((SELECT SUM(Cco_MontoPendiente)
                                                FROM finanza.tbCuentasCobrar
                                                WHERE Cco_EsEliminado = 0
                                                  AND Cco_FechaVencimiento < @Hoy
                                                  AND Cco_MontoPendiente > 0), 0);
    DECLARE @TotalCartera DECIMAL(18,2) = @Cobrado + @Pendiente + @MoraTotal;

    SELECT Estado, Total, Porcentaje, Orden FROM (
        SELECT N'Cobrado'   AS Estado, @Cobrado   AS Total,
               CASE WHEN @TotalCartera > 0 THEN CAST(@Cobrado*100.0/@TotalCartera AS DECIMAL(10,2)) ELSE 0 END AS Porcentaje, 1 AS Orden
        UNION ALL
        SELECT N'Pendiente', @Pendiente,
               CASE WHEN @TotalCartera > 0 THEN CAST(@Pendiente*100.0/@TotalCartera AS DECIMAL(10,2)) ELSE 0 END, 2
        UNION ALL
        SELECT N'Mora', @MoraTotal,
               CASE WHEN @TotalCartera > 0 THEN CAST(@MoraTotal*100.0/@TotalCartera AS DECIMAL(10,2)) ELSE 0 END, 3
    ) x
    ORDER BY Orden;

    -- ── RS8: Cuentas por Vencer (próximos 7 días, top 15) ────────────────
    SELECT TOP 15
        c.Cco_Id,
        LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS NombreAlumno,
        cp.Cpa_Descripcion,
        c.Cco_FechaVencimiento,
        c.Cco_MontoPendiente,
        DATEDIFF(DAY, @Hoy, c.Cco_FechaVencimiento) AS DiasParaVencer
    FROM finanza.tbCuentasCobrar c
    INNER JOIN app.tbAlumnos        a  ON a.Alu_Id  = c.Alu_Id
    INNER JOIN app.tbPersonas       p  ON p.Per_Id  = a.Per_Id
    INNER JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = c.Cpa_Id
    WHERE c.Cco_EsEliminado = 0
      AND c.Cco_MontoPendiente > 0
      AND c.Cco_FechaVencimiento BETWEEN @Hoy AND @ProximoSemana
    ORDER BY c.Cco_FechaVencimiento ASC, c.Cco_MontoPendiente DESC;

    -- ── RS9: Cobros por Concepto (top 10 del mes) ────────────────────────
    SELECT TOP 10
        cp.Cpa_Descripcion,
        ISNULL(SUM(pd.Pde_MontoAplicado), 0) AS Total,
        COUNT(DISTINCT pd.Pag_Id) AS Cantidad
    FROM finanza.tbConceptosPago cp
    INNER JOIN finanza.tbCuentasCobrar cc ON cc.Cpa_Id = cp.Cpa_Id
    INNER JOIN finanza.tbPagosDetalle  pd ON pd.Cco_Id = cc.Cco_Id AND pd.Pde_EsEliminado = 0
    INNER JOIN finanza.tbPagos          p  ON p.Pag_Id  = pd.Pag_Id AND p.Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
    WHERE YEAR(p.Pag_FechaPago) = @Anio
      AND MONTH(p.Pag_FechaPago) = @Mes
    GROUP BY cp.Cpa_Descripcion
    ORDER BY Total DESC;

    -- ── RS10: Alertas Dinámicas ──────────────────────────────────────────
    SELECT TOP 10 Mensaje, Tipo, Urgencia, Orden FROM (

        -- Mora total alta
        SELECT
            N'Cartera en mora: L ' + FORMAT(@MoraTotal, 'N2') AS Mensaje,
            N'mora' AS Tipo, N'alta' AS Urgencia, 1 AS Orden
        WHERE @MoraTotal > 0

        UNION ALL

        -- % cobranza bajo
        SELECT
            N'Cobranza del mes: ' + FORMAT(
                CASE WHEN @TotalFacturadoMes > 0
                     THEN (@TotalCobradoMes * 100.0 / @TotalFacturadoMes) ELSE 0 END, 'N1') + N'%' AS Mensaje,
            N'cobranza' AS Tipo,
            CASE WHEN @TotalFacturadoMes > 0 AND (@TotalCobradoMes * 100.0 / @TotalFacturadoMes) < 50 THEN N'alta'
                 WHEN @TotalFacturadoMes > 0 AND (@TotalCobradoMes * 100.0 / @TotalFacturadoMes) < 75 THEN N'media'
                 ELSE N'baja' END AS Urgencia,
            2 AS Orden
        WHERE @TotalFacturadoMes > 0

        UNION ALL

        -- Alumnos morosos
        SELECT
            CAST(@AlumnosMorosos AS VARCHAR) + N' alumnos con cuentas vencidas' AS Mensaje,
            N'morosos' AS Tipo, N'alta' AS Urgencia, 3 AS Orden
        WHERE @AlumnosMorosos > 0

        UNION ALL

        -- Cuentas por vencer en 7 días
        SELECT
            CAST(COUNT(*) AS VARCHAR) + N' cuentas vencen en los próximos 7 días' AS Mensaje,
            N'vencer' AS Tipo, N'media' AS Urgencia, 4 AS Orden
        FROM finanza.tbCuentasCobrar
        WHERE Cco_EsEliminado = 0 AND Cco_MontoPendiente > 0
          AND Cco_FechaVencimiento BETWEEN @Hoy AND @ProximoSemana
        HAVING COUNT(*) > 0

        UNION ALL

        -- Pago grande del día
        SELECT TOP 1
            N'Mayor cobro del mes: L ' + FORMAT(Pag_MontoTotal, 'N2') AS Mensaje,
            N'pago' AS Tipo, N'baja' AS Urgencia, 5 AS Orden
        FROM finanza.tbPagos
        WHERE Pag_EsEliminado = 0 AND Pag_EsAnulado = 0
          AND YEAR(Pag_FechaPago) = @Anio AND MONTH(Pag_FechaPago) = @Mes
        ORDER BY Pag_MontoTotal DESC

    ) a
    ORDER BY Orden, Mensaje;

END
GO

PRINT 'Script 122 completado.';
GO
