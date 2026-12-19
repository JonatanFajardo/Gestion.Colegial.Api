/* ======================================================================
   117 · Caja: vencimiento y comentario en cargos masivos, cargo a un grupo y estados de cuenta en lote
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (CREATE OR ALTER / IF NOT EXISTS).
   Objetos propios / ampliados:
     - finanza.PR_GenerarMensualidad        (+ @FechaVencimiento y @Comentario opcionales; sin ellos igual que antes)
     - finanza.PR_CargosMasivos_Previsualizar / _Generar   (un concepto y monto a un grupo de alumnos)
     - finanza.PR_EstadoCuenta_Lote         (datos de los estados de cuenta de varios alumnos)
     - Pantalla "Estados de cuenta en lote" (permiso) para admin, cajero, contador y director
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

/* ---------- Mensualidades: fecha de vencimiento y comentario opcionales ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_GenerarMensualidad
    @Mes TINYINT,              -- 1-12
    @Anio SMALLINT,            -- 2025
    @Usu_Id INT,               -- Usuario que ejecuta
    @ConceptoMensualidadId INT = NULL,  -- ID del concepto "Mensualidad" (si es NULL, se busca automáticamente)
    @FechaVencimiento DATE = NULL,      -- si es NULL: 10 días después de hoy (como antes)
    @Comentario NVARCHAR(200) = NULL    -- se agrega al texto del cargo
AS
BEGIN
    SET NOCOUNT ON;

    -- Tar_Id queda vacío: TarMen_Id es de otra tabla (tbTarifasMensualidades) y chocaba con la llave a tbTarifas.
    DECLARE @FechaEmision DATE = GETDATE()
    SET @FechaVencimiento = ISNULL(@FechaVencimiento, DATEADD(DAY, 10, @FechaEmision))
    SET @Comentario = NULLIF(LTRIM(RTRIM(@Comentario)), N'')
    DECLARE @EstadoPendienteId INT = 1  -- ID del estado "Pendiente"
    DECLARE @TotalGenerados INT = 0
    DECLARE @MontoTotal DECIMAL(18,2) = 0
    DECLARE @NombreMes NVARCHAR(20)

    IF @Mes < 1 OR @Mes > 12
    BEGIN
        RAISERROR('El mes debe estar entre 1 y 12', 16, 1)
        RETURN
    END

    IF @Anio < 2020 OR @Anio > 2100
    BEGIN
        RAISERROR('El año debe estar entre 2020 y 2100', 16, 1)
        RETURN
    END

    IF @ConceptoMensualidadId IS NULL
    BEGIN
        SELECT TOP 1 @ConceptoMensualidadId = Cpa_Id
        FROM finanza.tbConceptosPago
        WHERE Cpa_Descripcion LIKE '%Mensualidad%'
          AND Cpa_EsEliminado = 0

        IF @ConceptoMensualidadId IS NULL
        BEGIN
            RAISERROR('No se encontró un concepto de pago tipo "Mensualidad"', 16, 1)
            RETURN
        END
    END

    SET @NombreMes = CASE @Mes
        WHEN 1 THEN 'Enero' WHEN 2 THEN 'Febrero' WHEN 3 THEN 'Marzo'
        WHEN 4 THEN 'Abril' WHEN 5 THEN 'Mayo' WHEN 6 THEN 'Junio'
        WHEN 7 THEN 'Julio' WHEN 8 THEN 'Agosto' WHEN 9 THEN 'Septiembre'
        WHEN 10 THEN 'Octubre' WHEN 11 THEN 'Noviembre' WHEN 12 THEN 'Diciembre'
    END

    DECLARE @Texto NVARCHAR(300) = LEFT('Mensualidad ' + @NombreMes + ' ' + CAST(@Anio AS NVARCHAR(4))
                                        + ISNULL(N' · ' + @Comentario, N''), 300)

    BEGIN TRY
        BEGIN TRANSACTION

        INSERT INTO finanza.tbCuentasCobrar (
            Alu_Id, Cpa_Id, Tar_Id, Cco_MontoOriginal, Cco_MontoDescuento, Cco_MontoMora, Cco_MontoTotal,
            Cco_MontoPendiente, Cco_FechaEmision, Cco_FechaVencimiento, Epa_Id, Cco_Mes, Cco_Anio,
            Cco_Observaciones, Cco_EsEliminado, Cco_UsuarioRegistra, Cco_FechaRegistra
        )
        SELECT
            A.Alu_Id, @ConceptoMensualidadId, NULL, TM.TarMen_Monto, 0, 0, TM.TarMen_Monto, TM.TarMen_Monto,
            @FechaEmision, @FechaVencimiento,
            CASE WHEN @FechaVencimiento < @FechaEmision THEN 3 ELSE @EstadoPendienteId END,
            @Mes, @Anio, @Texto, 0, @Usu_Id, GETDATE()
        FROM app.tbAlumnos A
        INNER JOIN app.tbPersonas P ON A.Per_Id = P.Per_Id
        INNER JOIN finanza.tbTarifasMensualidades TM
            ON TM.Cun_Id = A.Cun_Id
            AND TM.Mda_Id = A.Mda_Id
            AND TM.TarMen_EsActivo = 1
            AND TM.TarMen_EsEliminado = 0
        WHERE P.Per_EsEliminado = 0
          AND A.Est_Id = 1
          AND ISNULL(A.AnioCursado, 0) <= @Anio
          AND NOT EXISTS (
              SELECT 1
              FROM finanza.tbCuentasCobrar CC
              WHERE CC.Alu_Id = A.Alu_Id
                AND CC.Cpa_Id = @ConceptoMensualidadId
                AND CC.Cco_Mes = @Mes
                AND CC.Cco_Anio = @Anio
                AND CC.Cco_EsEliminado = 0
          )

        SET @TotalGenerados = @@ROWCOUNT

        SELECT @MontoTotal = SUM(TM.TarMen_Monto)
        FROM app.tbAlumnos A
        INNER JOIN app.tbPersonas P ON A.Per_Id = P.Per_Id
        INNER JOIN finanza.tbTarifasMensualidades TM
            ON TM.Cun_Id = A.Cun_Id
            AND TM.Mda_Id = A.Mda_Id
            AND TM.TarMen_EsActivo = 1
        INNER JOIN finanza.tbCuentasCobrar CC
            ON CC.Alu_Id = A.Alu_Id
            AND CC.Cco_Mes = @Mes
            AND CC.Cco_Anio = @Anio
            AND CC.Cco_EsEliminado = 0
        WHERE P.Per_EsEliminado = 0
          AND A.Est_Id = 1
          AND ISNULL(A.AnioCursado, 0) <= @Anio

        COMMIT TRANSACTION

        SELECT
            @TotalGenerados AS TotalGenerados,
            ISNULL(@MontoTotal, 0) AS MontoTotal,
            @Mes AS Mes,
            @NombreMes AS NombreMes,
            @Anio AS Anio,
            'Mensualidades generadas exitosamente' AS Mensaje

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION

        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE()
        DECLARE @ErrorSeverity INT = ERROR_SEVERITY()
        DECLARE @ErrorState INT = ERROR_STATE()

        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState)
    END CATCH
END
GO

/* ---------- Cargo a un grupo: vista previa ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_CargosMasivos_Previsualizar
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sec_Id int = NULL,
    @Cpa_Id int,
    @Monto  decimal(18,2),
    @FechaVencimiento date = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbConceptosPago WHERE Cpa_Id = @Cpa_Id AND Cpa_EsEliminado = 0)
        THROW 50080, N'Elija el concepto del cargo.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50081, N'El monto del cargo debe ser mayor que cero.', 1;

    DECLARE @T TABLE (AlumnoId int, Nombre nvarchar(250), Identidad nvarchar(40), Nivel nvarchar(100), Grado nvarchar(100),
                      Seccion nvarchar(50), Orden bigint, Pendiente decimal(18,2), YaTiene int);

    INSERT INTO @T
    SELECT a.Alu_Id, a.Nombre, a.Identidad, a.Nivel, a.Grado, a.Seccion, a.Orden,
           Pendiente = ISNULL((SELECT SUM(c.Cco_MontoPendiente) FROM finanza.tbCuentasCobrar c
                               WHERE c.Alu_Id = a.Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4), 0),
           -- ya tiene un cargo del mismo concepto con ese mes de vencimiento (aviso para no duplicar)
           YaTiene = (SELECT COUNT(*) FROM finanza.tbCuentasCobrar c
                      WHERE c.Alu_Id = a.Alu_Id AND c.Cpa_Id = @Cpa_Id AND c.Cco_EsEliminado = 0
                        AND @FechaVencimiento IS NOT NULL
                        AND c.Cco_Mes = MONTH(@FechaVencimiento) AND c.Cco_Anio = YEAR(@FechaVencimiento))
    FROM finanza.FN_Caja_Audiencia(@Niv_Id, @Cun_Id, @Sec_Id) a;

    SELECT Json = (
        SELECT Resumen = JSON_QUERY((SELECT Alumnos = COUNT(*), Total = COUNT(*) * @Monto, YaTienen = SUM(CASE WHEN YaTiene > 0 THEN 1 ELSE 0 END)
                                     FROM @T FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)),
               Alumnos = (SELECT AlumnoId, Nombre, Identidad, Nivel, Grado, Seccion, Pendiente, YaTiene
                          FROM @T ORDER BY Orden, Nombre FOR JSON PATH)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Cargo a un grupo: generar ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_CargosMasivos_Generar
    @Alumnos          nvarchar(max),        -- Ids separados por coma (los marcados en la vista previa)
    @Cpa_Id           int,
    @Monto            decimal(18,2),
    @FechaVencimiento date,
    @Comentario       nvarchar(200) = NULL,
    @Usu_Id           int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Comentario = NULLIF(LTRIM(RTRIM(@Comentario)), N'');

    DECLARE @Concepto nvarchar(100) = (SELECT Cpa_Descripcion FROM finanza.tbConceptosPago WHERE Cpa_Id = @Cpa_Id AND Cpa_EsEliminado = 0);
    IF @Concepto IS NULL THROW 50080, N'Elija el concepto del cargo.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50081, N'El monto del cargo debe ser mayor que cero.', 1;
    IF @FechaVencimiento IS NULL THROW 50082, N'Indique la fecha de vencimiento del cargo.', 1;

    DECLARE @Ids TABLE (Alu_Id int PRIMARY KEY);
    INSERT INTO @Ids SELECT DISTINCT TRY_CAST(value AS int) FROM STRING_SPLIT(@Alumnos, ',') WHERE TRY_CAST(value AS int) IS NOT NULL;
    IF NOT EXISTS (SELECT 1 FROM @Ids) THROW 50072, N'Marque al menos un alumno.', 1;
    IF (SELECT COUNT(*) FROM @Ids) > 1500 THROW 50073, N'Se pueden generar como máximo 1500 cargos por vez.', 1;
    IF EXISTS (SELECT 1 FROM @Ids i WHERE NOT EXISTS (SELECT 1 FROM finanza.FN_Caja_Audiencia(NULL, NULL, NULL) a WHERE a.Alu_Id = i.Alu_Id))
        THROW 50074, N'Uno de los alumnos marcados ya no está activo. Vuelva a ver la vista previa.', 1;

    DECLARE @Hoy date = CAST(GETDATE() AS date);
    DECLARE @Texto nvarchar(300) = LEFT(ISNULL(@Comentario, @Concepto), 300);

    INSERT INTO finanza.tbCuentasCobrar (Alu_Id, Cpa_Id, Cco_MontoOriginal, Cco_MontoDescuento, Cco_MontoMora, Cco_MontoTotal,
                                         Cco_MontoPendiente, Cco_FechaEmision, Cco_FechaVencimiento, Epa_Id, Cco_Mes, Cco_Anio,
                                         Cco_Observaciones, Cco_EsEliminado, Cco_UsuarioRegistra, Cco_FechaRegistra)
    SELECT i.Alu_Id, @Cpa_Id, @Monto, 0, 0, @Monto, @Monto, @Hoy, @FechaVencimiento,
           CASE WHEN @FechaVencimiento < @Hoy THEN 3 ELSE 1 END,
           MONTH(@FechaVencimiento), YEAR(@FechaVencimiento), @Texto, 0, @Usu_Id, GETDATE()
    FROM @Ids i;

    DECLARE @n int = @@ROWCOUNT;
    SELECT Json = (SELECT Generados = @n, Total = @n * @Monto, Concepto = @Concepto FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Estados de cuenta en lote ---------- */
-- @Alumnos (ids separados por coma) manda sobre el filtro. @Modo: Saldo (con saldo pendiente) · Morosos (con cargos vencidos) · Todos.
-- @SoloResumen = 1 devuelve solo la lista (para la vista previa); 0 trae también cargos y últimos pagos de cada uno.
CREATE OR ALTER PROCEDURE finanza.PR_EstadoCuenta_Lote
    @Alumnos nvarchar(max) = NULL,
    @Niv_Id  int = NULL,
    @Cun_Id  int = NULL,
    @Sec_Id  int = NULL,
    @Modo    varchar(10) = 'Saldo',
    @SoloResumen bit = 1
AS
BEGIN
    SET NOCOUNT ON;
    IF @Modo NOT IN ('Saldo', 'Morosos', 'Todos') THROW 50090, N'Elija a quiénes se les imprime el estado de cuenta.', 1;

    DECLARE @Hoy date = CAST(GETDATE() AS date);
    DECLARE @Sel TABLE (Alu_Id int PRIMARY KEY);
    IF @Alumnos IS NOT NULL AND LTRIM(RTRIM(@Alumnos)) <> ''
        INSERT INTO @Sel SELECT DISTINCT TRY_CAST(value AS int) FROM STRING_SPLIT(@Alumnos, ',') WHERE TRY_CAST(value AS int) IS NOT NULL;

    DECLARE @T TABLE (AlumnoId int PRIMARY KEY, Nombre nvarchar(250), Identidad nvarchar(40), Nivel nvarchar(100), Grado nvarchar(100),
                      Seccion nvarchar(50), Orden bigint, Pendiente decimal(18,2), Vencido decimal(18,2), Mora decimal(18,2),
                      DiasAtraso int, SaldoFavor decimal(18,2));

    INSERT INTO @T
    SELECT a.Alu_Id, a.Nombre, a.Identidad, a.Nivel, a.Grado, a.Seccion, a.Orden,
           Pendiente = ISNULL(d.Pendiente, 0), Vencido = ISNULL(d.Vencido, 0), Mora = ISNULL(d.Mora, 0), DiasAtraso = ISNULL(d.Dias, 0),
           SaldoFavor = finanza.FN_SaldoFavor(a.Alu_Id)
    FROM finanza.FN_Caja_Audiencia(CASE WHEN EXISTS (SELECT 1 FROM @Sel) THEN NULL ELSE @Niv_Id END,
                                   CASE WHEN EXISTS (SELECT 1 FROM @Sel) THEN NULL ELSE @Cun_Id END,
                                   CASE WHEN EXISTS (SELECT 1 FROM @Sel) THEN NULL ELSE @Sec_Id END) a
    OUTER APPLY (SELECT Pendiente = SUM(c.Cco_MontoPendiente),
                        Vencido = SUM(CASE WHEN c.Cco_FechaVencimiento < @Hoy THEN c.Cco_MontoPendiente ELSE 0 END),
                        Mora = SUM(c.Cco_MontoMora),
                        Dias = MAX(CASE WHEN c.Cco_FechaVencimiento < @Hoy THEN DATEDIFF(DAY, c.Cco_FechaVencimiento, @Hoy) ELSE 0 END)
                 FROM finanza.tbCuentasCobrar c
                 WHERE c.Alu_Id = a.Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4) d
    WHERE (NOT EXISTS (SELECT 1 FROM @Sel) OR a.Alu_Id IN (SELECT Alu_Id FROM @Sel));

    DELETE FROM @T WHERE (@Modo = 'Saldo' AND Pendiente <= 0) OR (@Modo = 'Morosos' AND Vencido <= 0);

    IF @SoloResumen = 0 AND (SELECT COUNT(*) FROM @T) > 400
        THROW 50091, N'Son más de 400 estados de cuenta: elija una sección o un grado para imprimir en partes.', 1;

    SELECT Json = (
        SELECT Fecha = @Hoy,
               Colegio = JSON_QUERY((SELECT Nombre = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_nombre'),
                                            Telefono = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_telefono'),
                                            Direccion = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_direccion')
                                     FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)),
               Resumen = JSON_QUERY((SELECT Alumnos = COUNT(*), Pendiente = ISNULL(SUM(Pendiente), 0), Vencido = ISNULL(SUM(Vencido), 0)
                                     FROM @T FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)),
               Alumnos = (SELECT t.AlumnoId, t.Nombre, t.Identidad, t.Nivel, t.Grado, t.Seccion, t.Pendiente, t.Vencido, t.Mora, t.DiasAtraso, t.SaldoFavor,
                          Cargos = JSON_QUERY(CASE WHEN @SoloResumen = 1 THEN NULL ELSE (
                              SELECT Concepto = cp.Cpa_Descripcion, Mes = CAST(c.Cco_Mes AS int), Anio = CAST(c.Cco_Anio AS int),
                                     Observaciones = c.Cco_Observaciones, Vence = c.Cco_FechaVencimiento,
                                     Original = c.Cco_MontoOriginal, Descuento = c.Cco_MontoDescuento, Mora = c.Cco_MontoMora,
                                     Total = c.Cco_MontoTotal, Pendiente = c.Cco_MontoPendiente,
                                     DiasAtraso = CASE WHEN c.Cco_FechaVencimiento < @Hoy THEN DATEDIFF(DAY, c.Cco_FechaVencimiento, @Hoy) ELSE 0 END
                              FROM finanza.tbCuentasCobrar c
                              JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = c.Cpa_Id
                              WHERE c.Alu_Id = t.AlumnoId AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4
                              ORDER BY c.Cco_FechaVencimiento, c.Cco_Id FOR JSON PATH) END),
                          Pagos = JSON_QUERY(CASE WHEN @SoloResumen = 1 THEN NULL ELSE (
                              SELECT TOP (5) Fecha = p.Pag_FechaPago, Recibo = r.Rec_NumeroRecibo, FormaPago = fp.Fpa_Descripcion, Monto = p.Pag_MontoTotal
                              FROM finanza.tbPagos p
                              JOIN finanza.tbFormasPago fp ON fp.Fpa_Id = p.Fpa_Id
                              LEFT JOIN finanza.tbRecibos r ON r.Pag_Id = p.Pag_Id AND r.Rec_EsEliminado = 0
                              WHERE p.Alu_Id = t.AlumnoId AND p.Pag_EsEliminado = 0 AND p.Pag_EsAnulado = 0
                              ORDER BY p.Pag_FechaPago DESC, p.Pag_Id DESC FOR JSON PATH) END)
                          FROM @T t ORDER BY t.Orden, t.Nombre FOR JSON PATH, INCLUDE_NULL_VALUES)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Permisos: pantalla "Estados de cuenta en lote" ---------- */
INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT N'Estados de cuenta en lote', 1, 0, 'Financiero'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Estados de cuenta en lote');

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM (VALUES (1), (1002), (1005), (1006)) r(Rol_Id)
CROSS JOIN (SELECT Pan_Id FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Estados de cuenta en lote') p
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 117 completado.';
GO
