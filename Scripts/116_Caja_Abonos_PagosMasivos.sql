/* ======================================================================
   116 · Caja: abono que se reparte solo, pagos masivos y excedente en el recibo
   Ejecutar con: sqlcmd -S localhost,1433 -U sa -P ... -d DB_GestionColegial -I -f 65001 -i este_archivo.sql
   Idempotente (CREATE OR ALTER / IF NOT EXISTS).
   Objetos propios:
     - finanza.FN_Caja_Audiencia            (alumnos activos filtrados por nivel/grado/sección)
     - finanza.PR_Caja_AudienciaOpciones    (opciones en cascada Nivel → Grado → Sección)
     - finanza.PR_tbPagos_Registrar         (se amplía con @RepartoAutomatico; sigue sirviendo igual)
     - finanza.PR_Pagos_PrevisualizarAbono  (vista previa del reparto de un abono)
     - finanza.tbPagosMasivos / tbPagosMasivosDetalle
     - finanza.PR_PagosMasivos_Previsualizar / _Aplicar / _Listar
     - finanza.PR_tbPagos_GetRecibo         (agrega Excedente = lo que pasó a saldo a favor)
     - Pantalla "Pagos masivos" (permiso) para admin y contador
   ====================================================================== */
USE DB_GestionColegial;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;
GO

/* ---------- Audiencia: alumnos activos con filtro opcional ---------- */
CREATE OR ALTER FUNCTION finanza.FN_Caja_Audiencia (@Niv_Id int, @Cun_Id int, @Sec_Id int)
RETURNS TABLE
AS RETURN
(
    SELECT a.Alu_Id,
           Nombre = LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, N' ', ISNULL(p.Per_SegundoNombre, N''), N' ',
                                       p.Per_ApellidoPaterno, N' ', ISNULL(p.Per_ApellidoMaterno, N'')))),
           Identidad = p.Per_Identidad,
           a.Niv_Id, a.Cun_Id, a.Sec_Id,
           Nivel = n.Niv_Descripcion,
           Grado = g.Cun_Descripcion,
           Seccion = s.Sec_Descripcion,
           Orden = ISNULL(n.Niv_Id, 0) * 1000000 + ISNULL(g.Cun_Orden, 0) * 1000 + ISNULL(a.Sec_Id, 0)
    FROM app.tbAlumnos a
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id AND p.Per_EsEliminado = 0
    LEFT JOIN app.tbNivelesEducativos n ON n.Niv_Id = a.Niv_Id
    LEFT JOIN app.tbCursosNiveles g ON g.Cun_Id = a.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
    WHERE a.Est_Id = 1
      AND (@Niv_Id IS NULL OR a.Niv_Id = @Niv_Id)
      AND (@Cun_Id IS NULL OR a.Cun_Id = @Cun_Id)
      AND (@Sec_Id IS NULL OR a.Sec_Id = @Sec_Id)
);
GO

/* ---------- Opciones en cascada: Nivel → Grado → Sección (solo lo que existe en alumnos activos) ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_Caja_AudienciaOpciones
    @Niv_Id int = NULL,
    @Cun_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Json = (
        SELECT
            Niveles = (SELECT Id = n.Niv_Id, Nombre = n.Niv_Descripcion
                       FROM app.tbNivelesEducativos n
                       WHERE EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Est_Id = 1 AND a.Niv_Id = n.Niv_Id)
                       ORDER BY n.Niv_Id FOR JSON PATH),
            Grados = (SELECT Id = g.Cun_Id, Nombre = g.Cun_Descripcion
                      FROM app.tbCursosNiveles g
                      WHERE @Niv_Id IS NOT NULL
                        AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Est_Id = 1 AND a.Niv_Id = @Niv_Id AND a.Cun_Id = g.Cun_Id)
                      ORDER BY g.Cun_Orden, g.Cun_Id FOR JSON PATH),
            Secciones = (SELECT Id = s.Sec_Id, Nombre = s.Sec_Descripcion
                         FROM app.tbSecciones s
                         WHERE @Cun_Id IS NOT NULL
                           AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Est_Id = 1 AND a.Cun_Id = @Cun_Id AND a.Sec_Id = s.Sec_Id
                                       AND (@Niv_Id IS NULL OR a.Niv_Id = @Niv_Id))
                         ORDER BY s.Sec_Descripcion FOR JSON PATH)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Registrar pago: ahora también puede repartirse solo entre todos los cargos pendientes ---------- */
-- @RepartoAutomatico = 1: el pago se aplica a TODOS los cargos pendientes del alumno, del más viejo al más nuevo
-- (por fecha de vencimiento); lo que sobra entra al saldo a favor. Con @Cargos o sin él, el comportamiento anterior no cambia.
CREATE OR ALTER PROCEDURE finanza.PR_tbPagos_Registrar
    @Alu_Id               int,
    @Enc_Id               int = NULL,
    @Fpa_Id               int,
    @Pag_MontoTotal       decimal(18,2),
    @Pag_FechaPago        datetime2(0) = NULL,
    @Pag_NumeroReferencia nvarchar(60) = NULL,
    @Pag_Observaciones    nvarchar(300) = NULL,
    @Usu_Id               int = NULL,
    @Cargos               nvarchar(max) = NULL,
    @RepartoAutomatico    bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Pag_FechaPago = ISNULL(@Pag_FechaPago, GETDATE());

    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50060, N'El alumno no existe.', 1;
    IF @Pag_MontoTotal IS NULL OR @Pag_MontoTotal <= 0
        THROW 50061, N'El monto del pago debe ser mayor que cero.', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND Fpa_EsEliminado = 0)
        THROW 50062, N'Elija una forma de pago válida.', 1;

    DECLARE @Lista TABLE (Cco_Id int PRIMARY KEY);
    IF @Cargos IS NOT NULL AND LTRIM(RTRIM(@Cargos)) <> ''
        INSERT INTO @Lista (Cco_Id)
        SELECT DISTINCT TRY_CAST(value AS int) FROM STRING_SPLIT(@Cargos, ',')
        WHERE TRY_CAST(value AS int) IS NOT NULL;

    IF EXISTS (SELECT 1 FROM @Lista l
               LEFT JOIN finanza.tbCuentasCobrar c ON c.Cco_Id = l.Cco_Id AND c.Alu_Id = @Alu_Id AND c.Cco_EsEliminado = 0
               WHERE c.Cco_Id IS NULL)
        THROW 50063, N'Uno de los cargos elegidos no pertenece al alumno.', 1;

    -- Reparto automático: todos los cargos con saldo del alumno.
    IF ISNULL(@RepartoAutomatico, 0) = 1 AND NOT EXISTS (SELECT 1 FROM @Lista)
        INSERT INTO @Lista (Cco_Id)
        SELECT c.Cco_Id FROM finanza.tbCuentasCobrar c
        WHERE c.Alu_Id = @Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4;

    DECLARE @ConReparto bit = CASE WHEN EXISTS (SELECT 1 FROM @Lista) OR ISNULL(@RepartoAutomatico, 0) = 1 THEN 1 ELSE 0 END;
    DECLARE @Pag_Id int, @Restante decimal(18,2) = @Pag_MontoTotal, @Aplicado decimal(18,2) = 0;

    BEGIN TRAN;

    INSERT INTO finanza.tbPagos (Alu_Id, Enc_Id, Fpa_Id, Pag_MontoTotal, Pag_FechaPago, Pag_NumeroReferencia,
                                 Pag_Observaciones, Usu_Id, Pag_UsuarioRegistra)
    VALUES (@Alu_Id, @Enc_Id, @Fpa_Id, @Pag_MontoTotal, @Pag_FechaPago, @Pag_NumeroReferencia,
            @Pag_Observaciones, @Usu_Id, @Usu_Id);
    SET @Pag_Id = SCOPE_IDENTITY();

    IF @ConReparto = 1
    BEGIN
        DECLARE @Cco int, @Pend decimal(18,2), @Monto decimal(18,2);
        DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
            SELECT c.Cco_Id, c.Cco_MontoPendiente
            FROM finanza.tbCuentasCobrar c JOIN @Lista l ON l.Cco_Id = c.Cco_Id
            WHERE c.Cco_MontoPendiente > 0
            ORDER BY c.Cco_FechaVencimiento, c.Cco_Id;
        OPEN cur;
        FETCH NEXT FROM cur INTO @Cco, @Pend;
        WHILE @@FETCH_STATUS = 0 AND @Restante > 0
        BEGIN
            SET @Monto = CASE WHEN @Pend < @Restante THEN @Pend ELSE @Restante END;

            INSERT INTO finanza.tbPagosDetalle (Pag_Id, Cco_Id, Pde_MontoAplicado, Pde_UsuarioRegistra)
            VALUES (@Pag_Id, @Cco, @Monto, @Usu_Id);

            UPDATE finanza.tbCuentasCobrar
               SET Cco_MontoPendiente = Cco_MontoPendiente - @Monto,
                   Epa_Id = CASE WHEN Cco_MontoPendiente - @Monto <= 0 THEN 2
                                 WHEN Cco_FechaVencimiento < CAST(GETDATE() AS date) THEN 3 ELSE 1 END,
                   Cco_UsuarioModifica = @Usu_Id, Cco_FechaModifica = GETDATE()
             WHERE Cco_Id = @Cco;

            SET @Restante -= @Monto;
            SET @Aplicado += @Monto;
            FETCH NEXT FROM cur INTO @Cco, @Pend;
        END
        CLOSE cur; DEALLOCATE cur;

        IF @Restante > 0
        BEGIN
            INSERT INTO finanza.tbSaldoFavorMovimientos (Alu_Id, Sfm_Origen, Sfm_Monto, Pag_Id, Sfm_Motivo, Sfm_UsuarioRegistra)
            VALUES (@Alu_Id, 'Excedente', @Restante, @Pag_Id, N'Excedente del pago', @Usu_Id);

            INSERT INTO finanza.tbCorrecciones (Alu_Id, Cor_Tipo, Cor_Detalle, Cor_Motivo, Cor_Monto, Pag_Id, Cor_UsuarioRegistra)
            VALUES (@Alu_Id, N'Saldo a favor',
                    CONCAT(N'Excedente del pago #', @Pag_Id, N' (pagó ', FORMAT(@Pag_MontoTotal, 'N2'),
                           N', cubrió ', FORMAT(@Aplicado, 'N2'), N')'),
                    N'El pago superó lo pendiente de los cargos', @Restante, @Pag_Id, @Usu_Id);
        END
    END

    COMMIT;

    SELECT CAST(@Pag_Id AS decimal(18,0)) AS NewId,
           CASE WHEN @ConReparto = 1 THEN @Aplicado ELSE CAST(0 AS decimal(18,2)) END AS MontoAplicado,
           CASE WHEN @ConReparto = 1 THEN @Restante ELSE CAST(0 AS decimal(18,2)) END AS Excedente,
           finanza.FN_SaldoFavor(@Alu_Id) AS SaldoFavor;
END
GO

/* ---------- Vista previa del abono: cómo se repartiría, del más viejo al más nuevo ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_Pagos_PrevisualizarAbono
    @Alu_Id int,
    @Monto  decimal(18,2)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50060, N'El alumno no existe.', 1;
    IF @Monto IS NULL OR @Monto <= 0
        THROW 50061, N'El monto del pago debe ser mayor que cero.', 1;

    DECLARE @Hoy date = CAST(GETDATE() AS date);
    DECLARE @L TABLE (Cco_Id int, Concepto nvarchar(100), Mes int, Anio int, Observaciones nvarchar(600),
                      Vence date, Pendiente decimal(18,2), Aplicar decimal(18,2), Queda decimal(18,2), Vencido bit);

    ;WITH c AS (
        SELECT cc.Cco_Id, cp.Cpa_Descripcion AS Concepto, CAST(cc.Cco_Mes AS int) AS Mes, CAST(cc.Cco_Anio AS int) AS Anio,
               cc.Cco_Observaciones AS Observaciones, cc.Cco_FechaVencimiento AS Vence, cc.Cco_MontoPendiente AS Pendiente,
               Acum = SUM(cc.Cco_MontoPendiente) OVER (ORDER BY cc.Cco_FechaVencimiento, cc.Cco_Id ROWS UNBOUNDED PRECEDING)
        FROM finanza.tbCuentasCobrar cc
        JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = cc.Cpa_Id
        WHERE cc.Alu_Id = @Alu_Id AND cc.Cco_EsEliminado = 0 AND cc.Cco_MontoPendiente > 0 AND cc.Epa_Id <> 4
    )
    INSERT INTO @L
    SELECT Cco_Id, Concepto, Mes, Anio, Observaciones, Vence, Pendiente,
           Aplicar = CASE WHEN Acum <= @Monto THEN Pendiente
                          WHEN Acum - Pendiente < @Monto THEN @Monto - (Acum - Pendiente)
                          ELSE 0 END,
           Queda = Pendiente - CASE WHEN Acum <= @Monto THEN Pendiente
                                    WHEN Acum - Pendiente < @Monto THEN @Monto - (Acum - Pendiente)
                                    ELSE 0 END,
           Vencido = CASE WHEN Vence < @Hoy THEN 1 ELSE 0 END
    FROM c;

    DECLARE @Aplicado decimal(18,2) = ISNULL((SELECT SUM(Aplicar) FROM @L), 0),
            @Pendiente decimal(18,2) = ISNULL((SELECT SUM(Pendiente) FROM @L), 0);

    SELECT Json = (
        SELECT Monto = @Monto,
               Aplicado = @Aplicado,
               Excedente = @Monto - @Aplicado,
               PendienteTotal = @Pendiente,
               QuedaPendiente = @Pendiente - @Aplicado,
               SaldoFavorActual = finanza.FN_SaldoFavor(@Alu_Id),
               Lineas = (SELECT CuentaCobrarId = Cco_Id, Concepto, Mes, Anio, Observaciones, Vence, Pendiente, Aplicar, Queda, Vencido
                         FROM @L ORDER BY Vence, Cco_Id FOR JSON PATH)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Pagos masivos: lotes ---------- */
IF OBJECT_ID('finanza.tbPagosMasivos') IS NULL
CREATE TABLE finanza.tbPagosMasivos (
    Pms_Id              int IDENTITY(1,1) PRIMARY KEY,
    Pms_Fecha           datetime2(0) NOT NULL CONSTRAINT DF_tbPagosMasivos_Fecha DEFAULT (SYSDATETIME()),
    Pms_Tipo            nvarchar(40)  NOT NULL,           -- Pago de empresa · Beca · Convenio · Otro
    Pms_Descripcion     nvarchar(200) NULL,
    Pms_Referencia      nvarchar(60)  NULL,
    Fpa_Id              int NOT NULL,
    Pms_Modo            varchar(10) NOT NULL,             -- Fijo (mismo monto a cada uno) · Total (cubre toda la deuda de cada uno)
    Pms_MontoPorAlumno  decimal(18,2) NULL,
    Pms_Filtro          nvarchar(200) NULL,
    Pms_Alumnos         int NOT NULL,
    Pms_Total           decimal(18,2) NOT NULL,
    Pms_Aplicado        decimal(18,2) NOT NULL,
    Pms_Excedente       decimal(18,2) NOT NULL,
    Pms_Usuario         int NOT NULL
);
GO
IF OBJECT_ID('finanza.tbPagosMasivosDetalle') IS NULL
CREATE TABLE finanza.tbPagosMasivosDetalle (
    Pmd_Id       int IDENTITY(1,1) PRIMARY KEY,
    Pms_Id       int NOT NULL CONSTRAINT FK_tbPagosMasivosDetalle_Lote REFERENCES finanza.tbPagosMasivos(Pms_Id),
    Alu_Id       int NOT NULL,
    Pag_Id       int NOT NULL,
    Pmd_Monto    decimal(18,2) NOT NULL,
    Pmd_Aplicado decimal(18,2) NOT NULL,
    Pmd_Excedente decimal(18,2) NOT NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbPagosMasivosDetalle_Lote' AND object_id = OBJECT_ID('finanza.tbPagosMasivosDetalle'))
    CREATE INDEX IX_tbPagosMasivosDetalle_Lote ON finanza.tbPagosMasivosDetalle (Pms_Id);
GO

/* ---------- Pagos masivos: vista previa ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_PagosMasivos_Previsualizar
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sec_Id int = NULL,
    @Modo   varchar(10),
    @Monto  decimal(18,2) = NULL,
    @SoloConDeuda bit = 1
AS
BEGIN
    SET NOCOUNT ON;
    IF @Modo NOT IN ('Fijo', 'Total') THROW 50070, N'Elija si el pago es un monto igual para cada alumno o cubre toda su deuda.', 1;
    IF @Modo = 'Fijo' AND (@Monto IS NULL OR @Monto <= 0) THROW 50061, N'El monto del pago debe ser mayor que cero.', 1;

    DECLARE @T TABLE (AlumnoId int, Nombre nvarchar(250), Identidad nvarchar(40), Nivel nvarchar(100), Grado nvarchar(100),
                      Seccion nvarchar(50), Orden bigint, Pendiente decimal(18,2), Pago decimal(18,2), Aplicar decimal(18,2), Excedente decimal(18,2));

    INSERT INTO @T (AlumnoId, Nombre, Identidad, Nivel, Grado, Seccion, Orden, Pendiente, Pago, Aplicar, Excedente)
    SELECT x.Alu_Id, x.Nombre, x.Identidad, x.Nivel, x.Grado, x.Seccion, x.Orden, x.Pendiente,
           Pago = CASE WHEN @Modo = 'Total' THEN x.Pendiente ELSE @Monto END,
           Aplicar = CASE WHEN @Modo = 'Total' THEN x.Pendiente WHEN @Monto < x.Pendiente THEN @Monto ELSE x.Pendiente END,
           Excedente = CASE WHEN @Modo = 'Total' THEN 0 WHEN @Monto > x.Pendiente THEN @Monto - x.Pendiente ELSE 0 END
    FROM (
        SELECT a.Alu_Id, a.Nombre, a.Identidad, a.Nivel, a.Grado, a.Seccion, a.Orden,
               Pendiente = ISNULL((SELECT SUM(c.Cco_MontoPendiente) FROM finanza.tbCuentasCobrar c
                                   WHERE c.Alu_Id = a.Alu_Id AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4), 0)
        FROM finanza.FN_Caja_Audiencia(@Niv_Id, @Cun_Id, @Sec_Id) a
    ) x
    WHERE (@Modo = 'Total' AND x.Pendiente > 0) OR (@Modo = 'Fijo' AND (@SoloConDeuda = 0 OR x.Pendiente > 0));

    SELECT Json = (
        SELECT Resumen = JSON_QUERY((SELECT Alumnos = COUNT(*), Pago = ISNULL(SUM(Pago), 0), Aplicar = ISNULL(SUM(Aplicar), 0),
                                 Excedente = ISNULL(SUM(Excedente), 0) FROM @T FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)),
               Alumnos = (SELECT AlumnoId, Nombre, Identidad, Nivel, Grado, Seccion, Pendiente, Pago, Aplicar, Excedente
                          FROM @T ORDER BY Orden, Nombre FOR JSON PATH)
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Pagos masivos: aplicar (cada alumno recibe un pago normal con su recibo) ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_PagosMasivos_Aplicar
    @Alumnos      nvarchar(max),             -- Ids separados por coma (los que quedaron marcados en la vista previa)
    @Modo         varchar(10),
    @Monto        decimal(18,2) = NULL,
    @Fpa_Id       int,
    @Tipo         nvarchar(40),
    @Descripcion  nvarchar(200) = NULL,
    @Referencia   nvarchar(60) = NULL,
    @Filtro       nvarchar(200) = NULL,
    @Usu_Id       int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Usu_Id = ISNULL(NULLIF(@Usu_Id, 0), 1);
    SET @Tipo = NULLIF(LTRIM(RTRIM(@Tipo)), N'');
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Referencia = NULLIF(LTRIM(RTRIM(@Referencia)), N'');

    IF @Modo NOT IN ('Fijo', 'Total') THROW 50070, N'Elija si el pago es un monto igual para cada alumno o cubre toda su deuda.', 1;
    IF @Modo = 'Fijo' AND (@Monto IS NULL OR @Monto <= 0) THROW 50061, N'El monto del pago debe ser mayor que cero.', 1;
    IF @Tipo IS NULL THROW 50071, N'Elija el tipo de pago (pago de empresa, beca, convenio…).', 1;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbFormasPago WHERE Fpa_Id = @Fpa_Id AND Fpa_EsEliminado = 0)
        THROW 50062, N'Elija una forma de pago válida.', 1;

    DECLARE @Ids TABLE (Alu_Id int PRIMARY KEY);
    INSERT INTO @Ids SELECT DISTINCT TRY_CAST(value AS int) FROM STRING_SPLIT(@Alumnos, ',') WHERE TRY_CAST(value AS int) IS NOT NULL;
    IF NOT EXISTS (SELECT 1 FROM @Ids) THROW 50072, N'Marque al menos un alumno.', 1;
    IF (SELECT COUNT(*) FROM @Ids) > 1000 THROW 50073, N'Se pueden aplicar como máximo 1000 alumnos por vez.', 1;
    IF EXISTS (SELECT 1 FROM @Ids i WHERE NOT EXISTS (SELECT 1 FROM finanza.FN_Caja_Audiencia(NULL, NULL, NULL) a WHERE a.Alu_Id = i.Alu_Id))
        THROW 50074, N'Uno de los alumnos marcados ya no está activo. Vuelva a ver la vista previa.', 1;

    DECLARE @Lote int, @n int = 0, @Total decimal(18,2) = 0, @Aplic decimal(18,2) = 0, @Exc decimal(18,2) = 0;
    DECLARE @Obs nvarchar(300);
    DECLARE @R TABLE (NewId decimal(18,0), MontoAplicado decimal(18,2), Excedente decimal(18,2), SaldoFavor decimal(18,2));

    BEGIN TRAN;

    INSERT INTO finanza.tbPagosMasivos (Pms_Tipo, Pms_Descripcion, Pms_Referencia, Fpa_Id, Pms_Modo, Pms_MontoPorAlumno, Pms_Filtro,
                                        Pms_Alumnos, Pms_Total, Pms_Aplicado, Pms_Excedente, Pms_Usuario)
    VALUES (@Tipo, @Descripcion, @Referencia, @Fpa_Id, @Modo, @Monto, @Filtro, 0, 0, 0, 0, @Usu_Id);
    SET @Lote = SCOPE_IDENTITY();
    SET @Obs = LEFT(CONCAT(@Tipo, ISNULL(CONCAT(N': ', @Descripcion), N''), N' (lote #', @Lote, N')'), 300);

    DECLARE @Alu int, @Pago decimal(18,2), @Pend decimal(18,2), @PagId int;
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT Alu_Id FROM @Ids ORDER BY Alu_Id;
    OPEN cur;
    FETCH NEXT FROM cur INTO @Alu;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT @Pend = ISNULL(SUM(c.Cco_MontoPendiente), 0) FROM finanza.tbCuentasCobrar c
        WHERE c.Alu_Id = @Alu AND c.Cco_EsEliminado = 0 AND c.Cco_MontoPendiente > 0 AND c.Epa_Id <> 4;
        SET @Pago = CASE WHEN @Modo = 'Total' THEN @Pend ELSE @Monto END;

        IF @Pago > 0
        BEGIN
            DELETE FROM @R;
            INSERT INTO @R
            EXEC finanza.PR_tbPagos_Registrar @Alu_Id = @Alu, @Enc_Id = NULL, @Fpa_Id = @Fpa_Id, @Pag_MontoTotal = @Pago,
                 @Pag_FechaPago = NULL, @Pag_NumeroReferencia = @Referencia, @Pag_Observaciones = @Obs, @Usu_Id = @Usu_Id,
                 @Cargos = NULL, @RepartoAutomatico = 1;

            SELECT @PagId = CAST(NewId AS int), @Pago = @Pago FROM @R;
            INSERT INTO finanza.tbPagosMasivosDetalle (Pms_Id, Alu_Id, Pag_Id, Pmd_Monto, Pmd_Aplicado, Pmd_Excedente)
            SELECT @Lote, @Alu, @PagId, @Pago, MontoAplicado, Excedente FROM @R;

            SET @n += 1; SET @Total += @Pago;
            SELECT @Aplic += MontoAplicado, @Exc += Excedente FROM @R;
        END
        FETCH NEXT FROM cur INTO @Alu;
    END
    CLOSE cur; DEALLOCATE cur;

    IF @n = 0 THROW 50075, N'Ninguno de los alumnos marcados tiene deuda que cubrir.', 1;

    UPDATE finanza.tbPagosMasivos SET Pms_Alumnos = @n, Pms_Total = @Total, Pms_Aplicado = @Aplic, Pms_Excedente = @Exc WHERE Pms_Id = @Lote;
    COMMIT;

    SELECT Json = (SELECT LoteId = @Lote, Alumnos = @n, Total = @Total, Aplicado = @Aplic, Excedente = @Exc
                   FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
END
GO

/* ---------- Pagos masivos: historial de lotes ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_PagosMasivos_Listar
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Json = ISNULL((
        SELECT TOP (30) LoteId = m.Pms_Id, Fecha = m.Pms_Fecha, Tipo = m.Pms_Tipo, Descripcion = m.Pms_Descripcion,
               Referencia = m.Pms_Referencia, FormaPago = f.Fpa_Descripcion, Filtro = m.Pms_Filtro, Alumnos = m.Pms_Alumnos,
               Total = m.Pms_Total, Aplicado = m.Pms_Aplicado, Excedente = m.Pms_Excedente, Usuario = u.Usu_Name
        FROM finanza.tbPagosMasivos m
        JOIN finanza.tbFormasPago f ON f.Fpa_Id = m.Fpa_Id
        LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = m.Pms_Usuario
        ORDER BY m.Pms_Id DESC FOR JSON PATH), N'[]');
END
GO

/* ---------- Recibo: agrega lo que pasó a saldo a favor ---------- */
CREATE OR ALTER PROCEDURE finanza.PR_tbPagos_GetRecibo
    @Pag_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM finanza.tbPagos WHERE Pag_Id = @Pag_Id AND Pag_EsEliminado = 0)
        RETURN;

    IF NOT EXISTS (SELECT 1 FROM finanza.tbRecibos WHERE Pag_Id = @Pag_Id AND Rec_EsEliminado = 0)
    BEGIN TRY
        INSERT INTO finanza.tbRecibos (Pag_Id, Rec_NumeroRecibo, Rec_FechaEmision, Rec_EsEliminado, Rec_UsuarioRegistra, Rec_FechaRegistra)
        SELECT p.Pag_Id,
               N'REC-' + CONVERT(nvarchar(4), YEAR(p.Pag_FechaPago)) + N'-' + FORMAT(p.Pag_Id, '0000'),
               p.Pag_FechaRegistra, 0, p.Pag_UsuarioRegistra, SYSDATETIME()
        FROM finanza.tbPagos p WHERE p.Pag_Id = @Pag_Id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() NOT IN (2627, 2601) THROW;
    END CATCH;

    SELECT
        r.Rec_Id                    AS ReciboId,
        r.Rec_NumeroRecibo          AS NumeroRecibo,
        r.Rec_FechaEmision          AS FechaEmision,
        p.Pag_Id                    AS PagoId,
        p.Pag_FechaPago             AS FechaPago,
        p.Pag_MontoTotal            AS MontoTotal,
        p.Pag_NumeroReferencia      AS NumeroReferencia,
        p.Pag_Observaciones         AS Observaciones,
        fp.Fpa_Descripcion          AS FormaPago,
        AlumnoNombre = LTRIM(RTRIM(CONCAT(pa.Per_PrimerNombre, ' ', ISNULL(pa.Per_SegundoNombre,''), ' ',
                                          pa.Per_ApellidoPaterno, ' ', ISNULL(pa.Per_ApellidoMaterno,'')))),
        pa.Per_Identidad            AS AlumnoIdentidad,
        EncargadoNombre = CASE WHEN p.Enc_Id IS NULL THEN NULL ELSE
                          LTRIM(RTRIM(CONCAT(pe.Per_PrimerNombre, ' ', ISNULL(pe.Per_SegundoNombre,''), ' ',
                                             pe.Per_ApellidoPaterno, ' ', ISNULL(pe.Per_ApellidoMaterno,'')))) END,
        NombreCompletoUsuarioRegistra = ISNULL(u.Usu_Name, N''),
        CAST(ISNULL(p.Pag_EsAnulado, 0) AS bit) AS EsAnulado,
        p.Pag_MotivoAnulacion       AS MotivoAnulacion,
        p.Pag_FechaAnulacion        AS FechaAnulacion,
        SaldoPendiente = ISNULL((SELECT SUM(c.Cco_MontoPendiente) FROM finanza.tbCuentasCobrar c
                                 WHERE c.Alu_Id = p.Alu_Id AND c.Cco_EsEliminado = 0), 0),
        ColegioNombre   = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_nombre'),
        ColegioTelefono = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_telefono'),
        ColegioDireccion = (SELECT TOP 1 Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = N'institucion_direccion'),
        Lineas = (SELECT cp.Cpa_Descripcion AS Concepto, c.Cco_Mes AS Mes, c.Cco_Anio AS Anio,
                         d.Pde_MontoAplicado AS Monto, c.Cco_MontoDescuento AS Descuento
                  FROM finanza.tbPagosDetalle d
                  JOIN finanza.tbCuentasCobrar c ON c.Cco_Id = d.Cco_Id
                  LEFT JOIN finanza.tbConceptosPago cp ON cp.Cpa_Id = c.Cpa_Id
                  WHERE d.Pag_Id = p.Pag_Id AND d.Pde_EsEliminado = 0
                  ORDER BY c.Cco_Anio, c.Cco_Mes, d.Pde_Id
                  FOR JSON PATH),
        Excedente = CAST(ISNULL((SELECT SUM(s.Sfm_Monto) FROM finanza.tbSaldoFavorMovimientos s
                                 WHERE s.Pag_Id = p.Pag_Id AND s.Sfm_Origen = 'Excedente'), 0) AS decimal(18,2))
    FROM finanza.tbPagos p
    JOIN finanza.tbFormasPago fp ON fp.Fpa_Id = p.Fpa_Id
    JOIN finanza.tbRecibos r ON r.Pag_Id = p.Pag_Id AND r.Rec_EsEliminado = 0
    LEFT JOIN app.tbAlumnos a ON a.Alu_Id = p.Alu_Id
    LEFT JOIN app.tbPersonas pa ON pa.Per_Id = a.Per_Id
    LEFT JOIN app.tbEncargados e ON e.Enc_Id = p.Enc_Id
    LEFT JOIN app.tbPersonas pe ON pe.Per_Id = e.Per_Id
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = p.Usu_Id
    WHERE p.Pag_Id = @Pag_Id AND p.Pag_EsEliminado = 0;
END
GO

/* ---------- Permisos: pantalla "Pagos masivos" (admin y contador) ---------- */
INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT N'Pagos masivos', 1, 0, 'Financiero'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Pagos masivos');

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM (VALUES (1), (1006)) r(Rol_Id)
CROSS JOIN (SELECT Pan_Id FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Pagos masivos') p
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 116 completado.';
GO
