/* =============================================================================
   125 · Foto del alumno y retiro / reingreso de alumnos
         (RosarioSIS: Students/AddDrop.php y EnrollmentCodes.php)

   - Foto: la dirección de la imagen queda en Per_Imagen de la persona del alumno
     (igual que la foto de Mi Perfil). Los carnets ya leen Per_Imagen.
   - Retiro: el alumno pasa a estado "Retirado" (se crea en tbEstados si no existe), su
     inscripción activa del año queda "Retirado" (Mta_Estado = 4) y se libera el cupo.
     Nada se borra: el historial (notas, pagos, asistencia) se conserva.
   - Reingreso: vuelve a "Activo" y, si la sección sigue abierta y tiene cupo, se reactiva su
     inscripción; si no, el procedimiento avisa que hay que inscribirlo en el año.
   - Cada retiro y reingreso queda en app.tbMovimientosAlumno (fecha, motivo, observación y la
     ubicación que tenía en ese momento) para el reporte de altas y bajas.
   - Motivos: traslado · domicilio (cambio de domicilio) · economico · otro (pide observación).

   Solo agrega objetos nuevos; se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Estado Retirado */
IF NOT EXISTS (SELECT 1 FROM app.tbEstados WHERE Est_Descripcion = N'Retirado')
BEGIN
    INSERT INTO app.tbEstados (Est_Descripcion, Est_EsEliminado, Est_UsuarioRegistra, Est_FechaRegistra)
    VALUES (N'Retirado', 0, 1, GETDATE());
END
GO

/* ---------------------------------------------------------------- Tabla */
IF OBJECT_ID('app.tbMovimientosAlumno') IS NULL
BEGIN
    CREATE TABLE app.tbMovimientosAlumno
    (
        Mov_Id            int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbMovimientosAlumno PRIMARY KEY,
        Alu_Id            int           NOT NULL CONSTRAINT FK_tbMovimientosAlumno_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Mov_Tipo          varchar(10)   NOT NULL,
        Mov_Fecha         date          NOT NULL,
        Mov_Motivo        varchar(20)   NULL,
        Mov_Observacion   nvarchar(500) NULL,
        Ani_Id            int           NULL,
        Sea_Id            int           NULL,
        Niv_Id            int           NULL,
        Cun_Id            int           NULL,
        Sec_Id            int           NULL,
        Est_IdAnterior    int           NULL,
        Mov_Usuario       int           NULL,
        Mov_FechaRegistra datetime2(0)  NOT NULL CONSTRAINT DF_tbMovimientosAlumno_FechaRegistra DEFAULT (SYSDATETIME()),
        CONSTRAINT CK_tbMovimientosAlumno_Tipo   CHECK (Mov_Tipo IN ('retiro','reingreso')),
        CONSTRAINT CK_tbMovimientosAlumno_Motivo CHECK (Mov_Motivo IS NULL OR Mov_Motivo IN ('traslado','domicilio','economico','otro'))
    );
    CREATE INDEX IX_tbMovimientosAlumno_Alumno ON app.tbMovimientosAlumno (Alu_Id, Mov_Id DESC);
    CREATE INDEX IX_tbMovimientosAlumno_Fecha  ON app.tbMovimientosAlumno (Mov_Fecha, Mov_Tipo);
END
GO

/* ---------------------------------------------------------------- Funciones */
CREATE OR ALTER FUNCTION app.FN_MotivoRetiroTexto (@Motivo varchar(20))
RETURNS nvarchar(40)
AS
BEGIN
    RETURN CASE @Motivo
        WHEN 'traslado'  THEN N'Traslado a otro centro'
        WHEN 'domicilio' THEN N'Cambio de domicilio'
        WHEN 'economico' THEN N'Motivo económico'
        WHEN 'otro'      THEN N'Otro motivo'
        ELSE N'' END;
END
GO

/* ---------------------------------------------------------------- Foto */
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_AlumnoPer
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.Alu_Id, a.Per_Id, a.Est_Id
    FROM app.tbAlumnos a
    WHERE a.Alu_Id = @Alu_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Estudiantes_FotoGuardar
    @Alu_Id  int,
    @Imagen  varchar(300),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Per_Id int = (SELECT Per_Id FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id);
    IF @Per_Id IS NULL
        THROW 50201, N'El alumno ya no existe.', 1;

    UPDATE app.tbPersonas
    SET Per_Imagen = NULLIF(LTRIM(RTRIM(@Imagen)), ''),
        Per_UsuarioModifica = @Usuario,
        Per_FechaModifica = GETDATE()
    WHERE Per_Id = @Per_Id;

    SELECT @Per_Id AS Per_Id, CAST(1 AS bit) AS Ok;
END
GO

/* ---------------------------------------------------------------- Retirar */
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Retirar
    @Alu_Id      int,
    @Fecha       date,
    @Motivo      varchar(20),
    @Observacion nvarchar(500) = NULL,
    @Usuario     int           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @EstRetirado int = (SELECT TOP (1) Est_Id FROM app.tbEstados WHERE Est_Descripcion = N'Retirado' AND Est_EsEliminado = 0 ORDER BY Est_Id);
    SET @Observacion = NULLIF(LTRIM(RTRIM(@Observacion)), N'');
    SET @Motivo = LOWER(LTRIM(RTRIM(ISNULL(@Motivo, ''))));

    DECLARE @EstActual int, @Niv int, @Cun int, @Sec int;
    SELECT @EstActual = Est_Id, @Niv = Niv_Id, @Cun = Cun_Id, @Sec = Sec_Id FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id;

    IF @EstActual IS NULL
        THROW 50202, N'El alumno ya no existe.', 1;
    IF @EstRetirado IS NULL
        THROW 50203, N'Falta el estado "Retirado". Ejecute el script 125 completo.', 1;
    IF @EstActual = @EstRetirado
        THROW 50204, N'Este alumno ya está retirado.', 1;
    IF @EstActual = 3
        THROW 50205, N'Un alumno graduado no se retira: ya terminó sus estudios.', 1;
    IF @Fecha IS NULL OR @Fecha > @Hoy OR @Fecha < '2000-01-01'
        THROW 50206, N'Revise la fecha del retiro: no puede ser futura.', 1;
    IF @Motivo NOT IN ('traslado','domicilio','economico','otro')
        THROW 50207, N'Elija el motivo del retiro.', 1;
    IF @Motivo = 'otro' AND @Observacion IS NULL
        THROW 50208, N'Con el motivo "Otro" escriba una observación.', 1;

    DECLARE @Sea int, @Ani int;
    SELECT TOP (1) @Sea = Sea_Id, @Ani = Ani_Id
    FROM app.tbMatriculaAnio
    WHERE Alu_Id = @Alu_Id AND Mta_EsEliminado = 0 AND Mta_Estado IN (1, 4)
    ORDER BY Ani_Id DESC, Mta_Id DESC;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE app.tbMatriculaAnio
        SET Mta_Estado = 4, Mta_UsuarioModifica = @Usuario, Mta_FechaModifica = GETDATE()
        WHERE Alu_Id = @Alu_Id AND Mta_EsEliminado = 0 AND Mta_Estado = 1;

        UPDATE app.tbAlumnos SET Est_Id = @EstRetirado WHERE Alu_Id = @Alu_Id;

        INSERT INTO app.tbMovimientosAlumno
            (Alu_Id, Mov_Tipo, Mov_Fecha, Mov_Motivo, Mov_Observacion, Ani_Id, Sea_Id, Niv_Id, Cun_Id, Sec_Id, Est_IdAnterior, Mov_Usuario)
        VALUES
            (@Alu_Id, 'retiro', @Fecha, @Motivo, @Observacion, @Ani, @Sea, @Niv, @Cun, @Sec, @EstActual, @Usuario);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS bit) AS Ok, SCOPE_IDENTITY() AS Mov_Id;
END
GO

/* ---------------------------------------------------------------- Reingresar */
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Reingresar
    @Alu_Id      int,
    @Fecha       date,
    @Observacion nvarchar(500) = NULL,
    @Usuario     int           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    DECLARE @EstRetirado int = (SELECT TOP (1) Est_Id FROM app.tbEstados WHERE Est_Descripcion = N'Retirado' AND Est_EsEliminado = 0 ORDER BY Est_Id);
    SET @Observacion = NULLIF(LTRIM(RTRIM(@Observacion)), N'');

    DECLARE @EstActual int, @Niv int, @Cun int, @Sec int;
    SELECT @EstActual = Est_Id, @Niv = Niv_Id, @Cun = Cun_Id, @Sec = Sec_Id FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id;

    IF @EstActual IS NULL
        THROW 50202, N'El alumno ya no existe.', 1;
    IF @EstActual <> @EstRetirado
        THROW 50209, N'Solo se puede reingresar a un alumno retirado.', 1;
    IF @Fecha IS NULL OR @Fecha > @Hoy OR @Fecha < '2000-01-01'
        THROW 50206, N'Revise la fecha del reingreso: no puede ser futura.', 1;

    -- Última inscripción retirada, solo si su año sigue abierto.
    DECLARE @Mta int, @Sea int, @Ani int, @Cupo int, @Ocupados int, @Aviso nvarchar(300) = NULL;
    SELECT TOP (1) @Mta = mt.Mta_Id, @Sea = mt.Sea_Id, @Ani = mt.Ani_Id
    FROM app.tbMatriculaAnio mt
    JOIN app.tbAnioLectivo an ON an.Ani_Id = mt.Ani_Id AND an.Ani_EsEliminado = 0 AND an.Ani_Estado BETWEEN 1 AND 3
    WHERE mt.Alu_Id = @Alu_Id AND mt.Mta_EsEliminado = 0 AND mt.Mta_Estado = 4
    ORDER BY mt.Ani_Id DESC, mt.Mta_Id DESC;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Mta IS NOT NULL
        BEGIN
            SELECT @Cupo = Sea_Cupo FROM app.tbSeccionesAnio WHERE Sea_Id = @Sea;
            SELECT @Ocupados = COUNT(*) FROM app.tbMatriculaAnio WHERE Sea_Id = @Sea AND Mta_EsEliminado = 0 AND Mta_Estado = 1;
            IF @Cupo IS NOT NULL AND @Ocupados >= @Cupo
                SET @Aviso = N'La sección ya no tiene cupo: inscríbalo en otra sección desde Matrícula por año.';
            ELSE
                UPDATE app.tbMatriculaAnio SET Mta_Estado = 1, Mta_UsuarioModifica = @Usuario, Mta_FechaModifica = GETDATE() WHERE Mta_Id = @Mta;
        END
        ELSE
            SET @Aviso = N'No tenía una inscripción abierta este año: inscríbalo desde Matrícula por año.';

        UPDATE app.tbAlumnos SET Est_Id = 1 WHERE Alu_Id = @Alu_Id;

        INSERT INTO app.tbMovimientosAlumno
            (Alu_Id, Mov_Tipo, Mov_Fecha, Mov_Motivo, Mov_Observacion, Ani_Id, Sea_Id, Niv_Id, Cun_Id, Sec_Id, Est_IdAnterior, Mov_Usuario)
        VALUES
            (@Alu_Id, 'reingreso', @Fecha, NULL, @Observacion, @Ani, @Sea, @Niv, @Cun, @Sec, @EstActual, @Usuario);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT CAST(1 AS bit) AS Ok, @Aviso AS Aviso;
END
GO

/* ---------------------------------------------------------------- Lecturas */
-- Movimientos (retiros y reingresos) con filtros; el más reciente primero.
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Movimientos
    @Desde  date        = NULL,
    @Hasta  date        = NULL,
    @Niv_Id int         = NULL,
    @Cun_Id int         = NULL,
    @Sec_Id int         = NULL,
    @Tipo   varchar(10) = NULL,
    @Motivo varchar(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Tipo = NULLIF(LTRIM(RTRIM(@Tipo)), '');
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), '');
    DECLARE @EstRetirado int = (SELECT TOP (1) Est_Id FROM app.tbEstados WHERE Est_Descripcion = N'Retirado' AND Est_EsEliminado = 0 ORDER BY Est_Id);

    SELECT m.Mov_Id, m.Alu_Id,
           app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           p.Per_Identidad AS Identidad,
           m.Mov_Tipo,
           CASE m.Mov_Tipo WHEN 'retiro' THEN N'Retiro' ELSE N'Reingreso' END AS TipoTexto,
           m.Mov_Fecha,
           m.Mov_Motivo,
           app.FN_MotivoRetiroTexto(m.Mov_Motivo) AS MotivoTexto,
           m.Mov_Observacion,
           nv.Niv_Descripcion AS Nivel,
           cn.Cun_Descripcion AS Grado,
           sc.Sec_Descripcion AS Seccion,
           app.FN_NombreUsuario(m.Mov_Usuario) AS Registro,
           CAST(CASE WHEN m.Mov_Tipo = 'retiro' AND a.Est_Id = @EstRetirado
                          AND m.Mov_Id = (SELECT MAX(x.Mov_Id) FROM app.tbMovimientosAlumno x WHERE x.Alu_Id = m.Alu_Id)
                     THEN 1 ELSE 0 END AS bit) AS PuedeReingresar
    FROM app.tbMovimientosAlumno m
    JOIN app.tbAlumnos a ON a.Alu_Id = m.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbNivelesEducativos nv ON nv.Niv_Id = m.Niv_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = m.Cun_Id
    LEFT JOIN app.tbSecciones sc ON sc.Sec_Id = m.Sec_Id
    WHERE (@Desde IS NULL OR m.Mov_Fecha >= @Desde)
      AND (@Hasta IS NULL OR m.Mov_Fecha <= @Hasta)
      AND (@Niv_Id IS NULL OR m.Niv_Id = @Niv_Id)
      AND (@Cun_Id IS NULL OR m.Cun_Id = @Cun_Id)
      AND (@Sec_Id IS NULL OR m.Sec_Id = @Sec_Id)
      AND (@Tipo IS NULL OR m.Mov_Tipo = @Tipo)
      AND (@Motivo IS NULL OR m.Mov_Motivo = @Motivo)
    ORDER BY m.Mov_Fecha DESC, m.Mov_Id DESC;
END
GO

-- Resumen de altas y bajas. @Por: 'seccion' | 'motivo' | 'mes'.
-- Altas = alumnos nuevos registrados en el período; Reingresos y Retiros salen de los movimientos.
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_AltasBajas
    @Por    varchar(10),
    @Desde  date = NULL,
    @Hasta  date = NULL,
    @Niv_Id int  = NULL,
    @Cun_Id int  = NULL,
    @Sec_Id int  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Por = LOWER(LTRIM(RTRIM(ISNULL(@Por, 'seccion'))));

    -- Eventos: una fila por alta, reingreso o retiro.
    CREATE TABLE #Ev (Tipo varchar(10) NOT NULL, Fecha date NOT NULL, Motivo varchar(20) NULL,
                      Niv_Id int NULL, Cun_Id int NULL, Sec_Id int NULL);

    INSERT INTO #Ev (Tipo, Fecha, Motivo, Niv_Id, Cun_Id, Sec_Id)
    SELECT 'alta', CAST(p.Per_FechaRegistra AS date), NULL, a.Niv_Id, a.Cun_Id, a.Sec_Id
    FROM app.tbAlumnos a
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id AND p.Per_EsEliminado = 0;

    INSERT INTO #Ev (Tipo, Fecha, Motivo, Niv_Id, Cun_Id, Sec_Id)
    SELECT m.Mov_Tipo, m.Mov_Fecha, m.Mov_Motivo, m.Niv_Id, m.Cun_Id, m.Sec_Id
    FROM app.tbMovimientosAlumno m;

    DELETE FROM #Ev
    WHERE (@Desde IS NOT NULL AND Fecha < @Desde)
       OR (@Hasta IS NOT NULL AND Fecha > @Hasta)
       OR (@Niv_Id IS NOT NULL AND ISNULL(Niv_Id, -1) <> @Niv_Id)
       OR (@Cun_Id IS NOT NULL AND ISNULL(Cun_Id, -1) <> @Cun_Id)
       OR (@Sec_Id IS NOT NULL AND ISNULL(Sec_Id, -1) <> @Sec_Id);

    IF @Por = 'motivo'
    BEGIN
        SELECT app.FN_MotivoRetiroTexto(e.Motivo) AS Etiqueta, e.Motivo AS Clave,
               CAST(0 AS int) AS Altas, CAST(0 AS int) AS Reingresos, COUNT(*) AS Retiros
        FROM #Ev e WHERE e.Tipo = 'retiro'
        GROUP BY e.Motivo
        ORDER BY COUNT(*) DESC, e.Motivo;
    END
    ELSE IF @Por = 'mes'
    BEGIN
        SELECT CONVERT(varchar(7), e.Fecha, 120) AS Clave,
               CONCAT(app.FN_NombreMes(MONTH(e.Fecha)), N' ', YEAR(e.Fecha)) AS Etiqueta,
               SUM(CASE WHEN e.Tipo = 'alta' THEN 1 ELSE 0 END) AS Altas,
               SUM(CASE WHEN e.Tipo = 'reingreso' THEN 1 ELSE 0 END) AS Reingresos,
               SUM(CASE WHEN e.Tipo = 'retiro' THEN 1 ELSE 0 END) AS Retiros
        FROM #Ev e
        GROUP BY CONVERT(varchar(7), e.Fecha, 120), YEAR(e.Fecha), MONTH(e.Fecha)
        ORDER BY Clave;
    END
    ELSE
    BEGIN
        SELECT CONCAT(ISNULL(cn.Cun_Descripcion, N'Sin grado'), N' · ', ISNULL(sc.Sec_Descripcion, N'sin sección')) AS Etiqueta,
               CONCAT(RIGHT('0000' + CAST(ISNULL(cn.Cun_Orden, 999) AS varchar(4)), 4), '-', ISNULL(cn.Cun_Descripcion, ''), '-', ISNULL(sc.Sec_Descripcion, '')) AS Clave,
               SUM(CASE WHEN e.Tipo = 'alta' THEN 1 ELSE 0 END) AS Altas,
               SUM(CASE WHEN e.Tipo = 'reingreso' THEN 1 ELSE 0 END) AS Reingresos,
               SUM(CASE WHEN e.Tipo = 'retiro' THEN 1 ELSE 0 END) AS Retiros
        FROM #Ev e
        LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = e.Cun_Id
        LEFT JOIN app.tbSecciones sc ON sc.Sec_Id = e.Sec_Id
        GROUP BY cn.Cun_Descripcion, cn.Cun_Orden, sc.Sec_Descripcion
        ORDER BY Clave;
    END
END
GO

-- Opciones para los filtros Nivel → Grado → Sección (Tipo: nivel | grado (Padre = nivel) | seccion).
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_FiltrosUbicacion
AS
BEGIN
    SET NOCOUNT ON;
    SELECT 'nivel' AS Tipo, n.Niv_Id AS Id, CAST(NULL AS int) AS Padre, CAST(n.Niv_Descripcion AS nvarchar(100)) AS Texto, n.Niv_Id AS Orden
    FROM app.tbNivelesEducativos n WHERE n.Niv_EsEliminado = 0
    UNION ALL
    SELECT 'grado', g.Cun_Id, g.Niv_Id, CAST(g.Cun_Descripcion AS nvarchar(100)), ISNULL(g.Cun_Orden, g.Cun_Id)
    FROM app.tbCursosNiveles g WHERE g.Cun_EsEliminado = 0
    UNION ALL
    SELECT 'seccion', s.Sec_Id, NULL, CAST(s.Sec_Descripcion AS nvarchar(100)), s.Sec_Id
    FROM app.tbSecciones s WHERE s.Sec_EsEliminado = 0
    ORDER BY Tipo, Orden;
END
GO

/* ---------------------------------------------------------------- Permisos */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Altas y bajas de alumnos', N'|admin|director|secretaria|'),
    (N'Retirar alumnos',          N'|admin|secretaria|');

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Alumnos'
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
