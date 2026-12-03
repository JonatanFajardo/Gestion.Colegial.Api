/* =============================================================================
   107 · Ajustes de paridad con la app guía

   1. Recuperaciones por el docente (Cierre del año, script 090): el docente registra la nota de
      recuperación de SUS alumnos y materias (según app.tbHorarios del año) mientras el año está en
      «Cerrando» y la decisión del alumno no está confirmada. Dirección sigue viendo y corrigiendo
      todo desde «Cierre del año». Permiso nuevo: «Registrar recuperaciones» (Docente).
   2. Grupo como destinatario de un anuncio (Centro de anuncios, script 097): nueva audiencia
      «grupo»; el portal lo muestra solo a los encargados de los miembros activos.
   3. Aviso al guardar un elemento fijo del horario sobre clases (script 100): lista de las clases que
      quedan encima, con el mismo alcance del elemento.
   4. Saldo inicial de efectivo sin depositar y presupuesto por trimestre (script 095).

   Solo agrega objetos nuevos o columnas opcionales; los procedimientos existentes que cambian
   conservan firma (parámetros nuevos opcionales al final) y comportamiento. Se puede ejecutar varias veces.
   Crear SIEMPRE con QUOTED_IDENTIFIER ON.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ───────────────────── 1 · Recuperaciones por el docente ───────────────────── */

-- Materias en recuperación de las clases del docente, en los años que están «Cerrando».
CREATE OR ALTER PROCEDURE app.PR_CierreAnio_RecuperacionesDocente
    @Emp_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.Rea_Id, r.Ani_Id, a.Ani_Anio AS Anio,
           r.Rea_Alumno AS Alumno, r.Rea_Identidad AS Identidad, r.Rea_Materia AS Materia,
           r.Rea_Grado AS Grado, r.Rea_Seccion AS Seccion,
           r.Rea_Promedio AS Promedio, r.Rea_NotaRecuperacion AS NotaRecuperacion,
           r.Rea_NotaFinal AS NotaFinal, r.Rea_Resultado AS Resultado,
           r.Rea_AproboRecuperacion AS AproboRecuperacion,
           rg.NotaMinima,
           CAST(CASE WHEN ISNULL(p.Pra_Confirmada, 0) = 1 THEN 0 ELSE 1 END AS bit) AS Editable,
           CAST(ISNULL(p.Pra_Confirmada, 0) AS bit) AS Confirmada,
           r.Rea_FechaRecuperacion AS FechaRecuperacion
    FROM app.tbResultadosAnio r
    INNER JOIN app.tbAnioLectivo a ON a.Ani_Id = r.Ani_Id AND a.Ani_EsEliminado = 0 AND a.Ani_Estado = 4
    OUTER APPLY (SELECT TOP (1) g.NotaMinima FROM app.FN_CierreAnio_Reglas(r.Ani_Id) g WHERE g.Niv_Id = r.Niv_Id) rg
    LEFT JOIN app.tbPromocionesAnio p ON p.Ani_Id = r.Ani_Id AND p.Alu_Id = r.Alu_Id AND p.Pra_EsEliminado = 0
    WHERE r.Rea_EsEliminado = 0
      AND (r.Rea_Resultado = 'recuperacion' OR r.Rea_AproboRecuperacion IS NOT NULL)
      AND EXISTS (SELECT 1 FROM app.tbHorarios h
                  WHERE h.Hor_EsEliminado = 0 AND h.Emp_Id = @Emp_Id AND h.Hor_Año = a.Ani_Anio
                    AND h.Mat_Id = r.Mat_Id AND h.Cun_Id = r.Cun_Id AND h.Sec_Id = r.Sec_Id
                    AND (r.Cur_Id IS NULL OR h.Cur_Id = r.Cur_Id))
    ORDER BY r.Rea_Grado, r.Rea_Seccion, r.Rea_Materia, r.Rea_Alumno;
END
GO

-- El docente registra (o corrige) la nota de recuperación de una materia suya. Mismas reglas de nota
-- que Dirección; además: el año debe estar «Cerrando», la materia debe ser de sus clases y la decisión
-- del alumno no debe estar confirmada.
CREATE OR ALTER PROCEDURE app.PR_CierreAnio_RecuperacionDocente
    @Rea_Id  int,
    @Nota    decimal(5,2) = NULL,
    @Usuario int,
    @Emp_Id  int
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@Emp_Id, 0) <= 0 OR NOT EXISTS (SELECT 1 FROM seguridad.tbUsuarios WHERE Usu_Id = @Usuario AND ISNULL(Usu_EsEliminado, 0) = 0)
        THROW 50091, N'Solo el personal docente con clases asignadas puede registrar recuperaciones.', 1;

    DECLARE @Ani_Id int, @Alu_Id int, @Resultado varchar(12), @Aprobo bit, @Anio int, @Estado int,
            @Mat_Id int, @Cun_Id int, @Sec_Id int, @Cur_Id int;
    SELECT @Ani_Id = Ani_Id, @Alu_Id = Alu_Id, @Resultado = Rea_Resultado, @Aprobo = Rea_AproboRecuperacion,
           @Mat_Id = Mat_Id, @Cun_Id = Cun_Id, @Sec_Id = Sec_Id, @Cur_Id = Cur_Id
    FROM app.tbResultadosAnio WHERE Rea_Id = @Rea_Id AND Rea_EsEliminado = 0;
    IF @Ani_Id IS NULL
        THROW 50094, N'No se encontró el resultado.', 1;
    SELECT @Anio = Ani_Anio, @Estado = Ani_Estado FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Id AND Ani_EsEliminado = 0;
    IF ISNULL(@Estado, 0) <> 4
        THROW 50092, N'El año no está en cierre: las recuperaciones solo se registran mientras está «Cerrando».', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbHorarios h
                   WHERE h.Hor_EsEliminado = 0 AND h.Emp_Id = @Emp_Id AND h.Hor_Año = @Anio
                     AND h.Mat_Id = @Mat_Id AND h.Cun_Id = @Cun_Id AND h.Sec_Id = @Sec_Id
                     AND (@Cur_Id IS NULL OR h.Cur_Id = @Cur_Id))
        THROW 50093, N'Esta materia no es de sus clases: solo puede registrar la recuperación de sus propios alumnos.', 1;
    IF EXISTS (SELECT 1 FROM app.tbPromocionesAnio WHERE Ani_Id = @Ani_Id AND Alu_Id = @Alu_Id AND Pra_Confirmada = 1 AND Pra_EsEliminado = 0)
        THROW 50097, N'La decisión de este alumno ya está confirmada: pida a Dirección que deshaga la confirmación de su sección.', 1;
    IF @Resultado <> 'recuperacion' AND @Aprobo IS NULL
        THROW 50094, N'Esta materia no está en recuperación.', 1;
    IF @Nota IS NOT NULL AND (@Nota < 0 OR @Nota > 100 OR @Nota <> ROUND(@Nota, 0))
        THROW 50094, N'La nota de recuperación debe ser un número entero entre 0 y 100.', 1;

    BEGIN TRANSACTION;
    UPDATE app.tbResultadosAnio
    SET Rea_NotaRecuperacion = @Nota, Rea_UsuarioRecuperacion = @Usuario, Rea_FechaRecuperacion = GETDATE()
    WHERE Rea_Id = @Rea_Id;
    EXEC app.PR_CierreAnio_Clasificar @Ani_Id, @Alu_Id;
    COMMIT TRANSACTION;

    SELECT r.Rea_Id, r.Rea_Resultado AS Resultado, r.Rea_NotaFinal AS NotaFinal, r.Rea_AproboRecuperacion AS AproboRecuperacion,
           p.Pra_Propuesta AS Propuesta
    FROM app.tbResultadosAnio r
    LEFT JOIN app.tbPromocionesAnio p ON p.Ani_Id = r.Ani_Id AND p.Alu_Id = r.Alu_Id AND p.Pra_EsEliminado = 0
    WHERE r.Rea_Id = @Rea_Id;
END
GO

DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES (N'Registrar recuperaciones', N'|admin|docente|');
INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Academico' FROM @Pantallas x
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = x.Nombre);
INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
JOIN @Pantallas x ON x.Nombre = p.Pan_Descripcion
JOIN seguridad.tbRoles r ON r.Rol_EsEliminado = 0
                        AND x.Roles LIKE N'%|' + LOWER(LTRIM(RTRIM(r.Rol_Descripcion))) + N'|%'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas y WHERE y.Rol_Id = r.Rol_Id AND y.Pan_Id = p.Pan_Id);
GO

/* ───────────────────── 2 · Grupo como destinatario de un anuncio ───────────────────── */

IF COL_LENGTH('app.tbAnuncios', 'Anu_GruId') IS NULL
    ALTER TABLE app.tbAnuncios ADD Anu_GruId int NULL CONSTRAINT FK_tbAnuncios_tbGruposActividades REFERENCES app.tbGruposActividades (Gru_Id);
GO

-- La lista suma el grupo (columna nueva al final) y el texto «Grupo: nombre».
CREATE OR ALTER PROCEDURE app.PR_CentroAnuncios_List
    @SoloActivos BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);

    SELECT a.Anu_Id, a.Anu_Titulo, a.Anu_Contenido, a.Anu_FechaPublicacion, a.Anu_FechaExpiracion, a.Anu_Activo,
           CASE WHEN a.Anu_Activo = 1 AND (a.Anu_FechaExpiracion IS NULL OR a.Anu_FechaExpiracion >= @Hoy)
                THEN 1 ELSE 0 END AS EsVigente,
           a.Anu_FechaRegistra,
           u.Usu_Name            AS PublicadoPor,
           a.Anu_Publico, a.Anu_NivId, a.Anu_CunId, a.Anu_SecId,
           CASE a.Anu_Publico
                WHEN 'todos'    THEN N'Todo el colegio'
                WHEN 'personal' THEN N'Solo personal'
                WHEN 'grupo'    THEN N'Grupo: ' + ISNULL(gru.Gru_Nombre, N'(grupo eliminado)')
                ELSE N'Familias: ' + CASE
                        WHEN a.Anu_SecId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'') + N' sección ' + ISNULL(s.Sec_Descripcion, N'')
                        WHEN a.Anu_CunId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'')
                        WHEN a.Anu_NivId IS NOT NULL THEN ISNULL(niv.Niv_Descripcion, N'')
                        ELSE N'todas' END
           END AS PublicoTexto,
           a.Anu_Tipo, tav.Tav_Nombre AS TipoNombre, a.Anu_EsUrgente, a.Anu_GruId
    FROM app.tbAnuncios a
    LEFT JOIN seguridad.tbUsuarios u       ON u.Usu_Id = a.Anu_UsuarioRegistra
    LEFT JOIN app.tbNivelesEducativos niv  ON niv.Niv_Id = a.Anu_NivId
    LEFT JOIN app.tbCursosNiveles cun      ON cun.Cun_Id = a.Anu_CunId
    LEFT JOIN app.tbSecciones s            ON s.Sec_Id = a.Anu_SecId
    LEFT JOIN app.tbTiposAviso tav         ON tav.Tav_Codigo = a.Anu_Tipo
    LEFT JOIN app.tbGruposActividades gru  ON gru.Gru_Id = a.Anu_GruId
    WHERE a.Anu_EsEliminado = 0
      AND (@SoloActivos = 0
           OR (a.Anu_Activo = 1 AND (a.Anu_FechaExpiracion IS NULL OR a.Anu_FechaExpiracion >= @Hoy)))
    ORDER BY a.Anu_FechaPublicacion DESC, a.Anu_Id DESC;
END
GO

-- Opciones del formulario. Nuevo tipo 'grupo': los grupos activos del año de trabajo que quien publica
-- puede ver (los restringidos solo los ve su responsable o quien tiene «Ver grupos restringidos»).
CREATE OR ALTER PROCEDURE app.PR_CentroAnuncios_Opciones
    @Tipo            VARCHAR(10),
    @Padre           INT = NULL,
    @EmpId           INT = NULL,
    @PuedeEditar     BIT = 0,
    @PuedeMiembros   BIT = 0,
    @VerRestringidos BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    IF @Tipo = 'nivel'
        SELECT Niv_Id AS Id, Niv_Descripcion AS Texto FROM app.tbNivelesEducativos
        WHERE Niv_EsEliminado = 0 ORDER BY Niv_Id;
    ELSE IF @Tipo = 'grado'
        SELECT Cun_Id AS Id, Cun_Descripcion AS Texto FROM app.tbCursosNiveles
        WHERE Cun_EsEliminado = 0 AND Niv_Id = @Padre ORDER BY Cun_Orden;
    ELSE IF @Tipo = 'seccion'
        SELECT s.Sec_Id AS Id, s.Sec_Descripcion AS Texto FROM app.tbSecciones s
        WHERE s.Sec_EsEliminado = 0
          AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Cun_Id = @Padre AND a.Sec_Id = s.Sec_Id)
        ORDER BY s.Sec_Descripcion;
    ELSE IF @Tipo = 'grupo'
    BEGIN
        DECLARE @Activo int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'anio_lectivo_activo_id');
        SELECT g.Gru_Id AS Id,
               CAST(CONCAT(g.Gru_Nombre, N' (', m.N, CASE WHEN m.N = 1 THEN N' miembro)' ELSE N' miembros)' END) AS nvarchar(200)) AS Texto
        FROM app.tbGruposActividades g
        CROSS APPLY (SELECT COUNT(*) AS N FROM app.tbGruposMiembros x WHERE x.Gru_Id = g.Gru_Id AND x.Gmi_FechaBaja IS NULL) m
        WHERE g.Gru_EsEliminado = 0 AND g.Gru_EsActivo = 1 AND g.Ani_Id = @Activo
          AND app.FN_Grupos_Alcance(g.Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) > 0
        ORDER BY g.Gru_Nombre;
    END
    ELSE
        SELECT CAST(NULL AS INT) AS Id, CAST(NULL AS NVARCHAR(100)) AS Texto WHERE 1 = 0;
END
GO

-- El alta acepta público 'grupo' (parámetros nuevos al final, opcionales). El grupo debe existir, estar
-- activo, ser visible para quien publica y tener al menos un miembro activo.
CREATE OR ALTER PROCEDURE app.PR_CentroAnuncios_Insert
    @Anu_Titulo           NVARCHAR(200),
    @Anu_Contenido        NVARCHAR(MAX),
    @Anu_FechaPublicacion DATE        = NULL,
    @Anu_FechaExpiracion  DATE        = NULL,
    @Anu_UsuarioRegistra  INT,
    @Anu_Publico          VARCHAR(10) = 'personal',
    @Anu_NivId            INT         = NULL,
    @Anu_CunId            INT         = NULL,
    @Anu_SecId            INT         = NULL,
    @Anu_Tipo             VARCHAR(15) = 'general',
    @Anu_EsUrgente        BIT         = 0,
    @Anu_GruId            INT         = NULL,
    @EmpId                INT         = NULL,
    @PuedeEditar          BIT         = 0,
    @PuedeMiembros        BIT         = 0,
    @VerRestringidos      BIT         = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @Anu_Publico NOT IN ('todos', 'personal', 'familias', 'grupo')
        THROW 50083, 'El público del anuncio no es válido.', 1;

    -- El tipo tiene que existir y aplicar al público (el grupo cuenta como familias)
    IF NOT EXISTS (SELECT 1 FROM app.tbTiposAviso t
                   WHERE t.Tav_Codigo = ISNULL(@Anu_Tipo, '')
                     AND ((@Anu_Publico IN ('familias', 'grupo') AND t.Tav_Familias = 1)
                       OR (@Anu_Publico = 'personal' AND t.Tav_Personal = 1)
                       OR (@Anu_Publico = 'todos'    AND (t.Tav_Familias = 1 OR t.Tav_Personal = 1))))
        THROW 50099, 'El tipo de aviso no es válido para ese público.', 1;

    IF @Anu_Publico <> 'familias'
        SELECT @Anu_NivId = NULL, @Anu_CunId = NULL, @Anu_SecId = NULL;
    ELSE
    BEGIN
        -- Cascada: no puede quedar un hijo sin su padre
        IF @Anu_SecId IS NOT NULL AND @Anu_CunId IS NULL
            THROW 50084, 'Para elegir una sección hay que elegir primero el grado.', 1;
        IF @Anu_CunId IS NOT NULL AND @Anu_NivId IS NULL
            THROW 50084, 'Para elegir un grado hay que elegir primero el nivel.', 1;
        IF @Anu_NivId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbNivelesEducativos WHERE Niv_Id = @Anu_NivId AND Niv_EsEliminado = 0)
            THROW 50084, 'El nivel elegido no existe.', 1;
        IF @Anu_CunId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbCursosNiveles WHERE Cun_Id = @Anu_CunId AND Niv_Id = @Anu_NivId AND Cun_EsEliminado = 0)
            THROW 50084, 'El grado elegido no pertenece a ese nivel.', 1;
        IF @Anu_SecId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbSecciones WHERE Sec_Id = @Anu_SecId AND Sec_EsEliminado = 0)
            THROW 50084, 'La sección elegida no existe.', 1;
    END

    IF @Anu_Publico = 'grupo'
    BEGIN
        IF @Anu_GruId IS NULL
            THROW 50084, 'Elija el grupo al que va dirigido el anuncio.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbGruposActividades WHERE Gru_Id = @Anu_GruId AND Gru_EsEliminado = 0 AND Gru_EsActivo = 1)
            THROW 50084, 'El grupo elegido no existe o ya no está activo.', 1;
        IF app.FN_Grupos_Alcance(@Anu_GruId, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) = 0
            THROW 50084, 'No tiene acceso a ese grupo.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbGruposMiembros WHERE Gru_Id = @Anu_GruId AND Gmi_FechaBaja IS NULL)
            THROW 50084, 'El grupo no tiene miembros activos: el anuncio no llegaría a nadie.', 1;
    END
    ELSE
        SET @Anu_GruId = NULL;

    IF @Anu_FechaPublicacion IS NULL SET @Anu_FechaPublicacion = CAST(GETDATE() AS DATE);

    INSERT INTO app.tbAnuncios
        (Anu_Titulo, Anu_Contenido, Anu_FechaPublicacion, Anu_FechaExpiracion, Anu_Activo, Anu_EsEliminado,
         Anu_UsuarioRegistra, Anu_FechaRegistra, Anu_Publico, Anu_NivId, Anu_CunId, Anu_SecId, Anu_Tipo, Anu_EsUrgente, Anu_GruId)
    VALUES
        (@Anu_Titulo, @Anu_Contenido, @Anu_FechaPublicacion, @Anu_FechaExpiracion, 1, 0,
         @Anu_UsuarioRegistra, GETDATE(), @Anu_Publico, @Anu_NivId, @Anu_CunId, @Anu_SecId, @Anu_Tipo, ISNULL(@Anu_EsUrgente, 0), @Anu_GruId);

    SELECT CAST(SCOPE_IDENTITY() AS INT) AS Anu_Id;
END
GO

-- Portal: el anuncio de un grupo le llega a los encargados de sus miembros activos.
CREATE OR ALTER PROCEDURE app.PR_Portal_Anuncios
    @Usu_Id INT,
    @IncluirSilenciados BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Enc_Id INT = app.FN_Portal_Encargado(@Usu_Id);
    DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);

    SELECT * FROM (
        SELECT a.Anu_Id, a.Anu_Titulo, a.Anu_Contenido, a.Anu_FechaPublicacion, a.Anu_FechaExpiracion, a.Anu_Activo,
               CAST(1 AS INT) AS EsVigente, a.Anu_FechaRegistra, CAST(NULL AS NVARCHAR(100)) AS PublicadoPor,
               a.Anu_Tipo, t.Tav_Nombre AS TipoNombre, a.Anu_EsUrgente,
               CAST(CASE WHEN a.Anu_EsUrgente = 0 AND EXISTS (
                         SELECT 1 FROM app.tbPreferenciasAviso p
                         WHERE p.Usu_Id = @Usu_Id AND p.Tav_Codigo = a.Anu_Tipo AND p.Pre_EnApp = 0)
                    THEN 1 ELSE 0 END AS BIT) AS Silenciado
        FROM app.tbAnuncios a
        INNER JOIN app.tbTiposAviso t ON t.Tav_Codigo = a.Anu_Tipo
        WHERE @Enc_Id IS NOT NULL
          AND a.Anu_EsEliminado = 0 AND a.Anu_Activo = 1
          AND (a.Anu_FechaExpiracion IS NULL OR a.Anu_FechaExpiracion >= @Hoy)
          AND (a.Anu_Publico = 'todos'
               OR (a.Anu_Publico = 'familias'
                   AND (a.Anu_NivId IS NULL
                        OR EXISTS (SELECT 1
                                   FROM app.tbEncargados_tbAlumnos ea
                                   INNER JOIN app.tbAlumnos al ON al.Alu_Id = ea.Alu_Id
                                   WHERE ea.Enc_Id = @Enc_Id
                                     AND al.Est_Id <> 3 -- los graduados ya no reciben avisos de su grado
                                     AND al.Niv_Id = a.Anu_NivId
                                     AND (a.Anu_CunId IS NULL OR al.Cun_Id = a.Anu_CunId)
                                     AND (a.Anu_SecId IS NULL OR al.Sec_Id = a.Anu_SecId))))
               OR (a.Anu_Publico = 'grupo'
                   AND EXISTS (SELECT 1
                               FROM app.tbGruposMiembros gm
                               INNER JOIN app.tbGruposActividades g ON g.Gru_Id = gm.Gru_Id AND g.Gru_EsEliminado = 0 AND g.Gru_EsActivo = 1
                               INNER JOIN app.tbEncargados_tbAlumnos ea ON ea.Alu_Id = gm.Alu_Id AND ea.Enc_Id = @Enc_Id
                               INNER JOIN app.tbAlumnos al ON al.Alu_Id = gm.Alu_Id
                               WHERE gm.Gru_Id = a.Anu_GruId AND gm.Gmi_FechaBaja IS NULL
                                 AND al.Est_Id <> 3)))
    ) z
    WHERE @IncluirSilenciados = 1 OR z.Silenciado = 0
    ORDER BY z.Anu_EsUrgente DESC, z.Anu_FechaPublicacion DESC, z.Anu_Id DESC;
END
GO

/* ───────────────────── 3 · Aviso al guardar un elemento fijo sobre clases ───────────────────── */

-- Clases vivas del año que quedarían encima de un elemento con estos datos (todavía sin guardar).
-- Mismas reglas que FN_HorarioElementos_ClasesEnChoque, que lee un elemento ya guardado.
CREATE OR ALTER FUNCTION app.FN_HorarioElementos_ClasesProbables
    (@Ani_Id int, @Dias varchar(13), @MinInicio int, @MinFin int, @Alcance varchar(10), @Niv_Id int, @Sea_Id int, @Mda_Id int)
RETURNS TABLE
AS
RETURN
    SELECT h.Hor_Id, h.Dia_Id, hi.Minuto AS MinInicio, hf.Minuto AS MinFin, h.Mat_Id, h.Emp_Id, h.Cun_Id, h.Sec_Id, h.Mda_Id
    FROM app.tbAnioLectivo al
    JOIN app.tbHorarios h ON h.Hor_Año = al.Ani_Anio AND h.Hor_EsEliminado = 0
    JOIN app.FN_Sustitucion_Horas() hi ON hi.Hor_Id = h.Hor_HoraInicio
    JOIN app.FN_Sustitucion_Horas() hf ON hf.Hor_Id = h.Hor_HoraFinaliza
    WHERE al.Ani_Id = @Ani_Id
      AND EXISTS (SELECT 1 FROM STRING_SPLIT(@Dias, ',') d WHERE TRY_CAST(d.value AS int) = h.Dia_Id)
      AND hi.Minuto < @MinFin AND hf.Minuto > @MinInicio
      AND (@Mda_Id IS NULL OR @Mda_Id = h.Mda_Id)
      AND (   @Alcance = 'colegio'
           OR (@Alcance = 'nivel' AND EXISTS (SELECT 1 FROM app.tbCursosNiveles cn
                                              WHERE cn.Cun_Id = h.Cun_Id AND cn.Niv_Id = @Niv_Id))
           OR (@Alcance = 'seccion' AND EXISTS (SELECT 1 FROM app.tbSeccionesAnio s
                                                WHERE s.Sea_Id = @Sea_Id AND s.Cun_Id = h.Cun_Id
                                                  AND s.Sec_Id = h.Sec_Id AND s.Mda_Id = h.Mda_Id)));
GO

-- Lista de clases que quedarían encima (hasta 100, con el total en cada fila) para mostrarla antes de guardar.
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Afectadas
    @Ani_Id         int,
    @Hel_Dias       varchar(30),
    @Hel_HoraInicio varchar(8),
    @Hel_HoraFin    varchar(8),
    @Hel_Alcance    varchar(10),
    @Niv_Id         int = NULL,
    @Sea_Id         int = NULL,
    @Mda_Id         int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ini time(0) = TRY_CAST(@Hel_HoraInicio AS time(0)), @Fin time(0) = TRY_CAST(@Hel_HoraFin AS time(0));
    IF @Ini IS NULL OR @Fin IS NULL OR @Fin <= @Ini OR @Hel_Alcance NOT IN ('colegio','nivel','seccion') RETURN;
    IF EXISTS (SELECT 1 FROM STRING_SPLIT(ISNULL(@Hel_Dias, ''), ',') d
               WHERE ISNULL(TRY_CAST(LTRIM(RTRIM(d.value)) AS int), 0) NOT BETWEEN 1 AND 7) RETURN;
    DECLARE @Dias varchar(13) = (SELECT STRING_AGG(CAST(v AS varchar(1)), ',') WITHIN GROUP (ORDER BY v)
                                 FROM (SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(d.value)) AS int) AS v
                                       FROM STRING_SPLIT(@Hel_Dias, ',') d) x);
    IF @Hel_Alcance = 'colegio' SELECT @Niv_Id = NULL, @Sea_Id = NULL;
    IF @Hel_Alcance = 'nivel'   SET @Sea_Id = NULL;
    IF @Hel_Alcance = 'seccion' SELECT @Niv_Id = NULL, @Mda_Id = NULL;

    SELECT TOP (100)
           c.Hor_Id,
           CAST(dia.Dia_Descripcion AS nvarchar(30)) AS Dia,
           CONVERT(varchar(5), DATEADD(MINUTE, c.MinInicio, CAST('00:00' AS time(0))), 108) AS HoraInicio,
           CONVERT(varchar(5), DATEADD(MINUTE, c.MinFin,    CAST('00:00' AS time(0))), 108) AS HoraFin,
           CAST(m.Mat_Nombre AS nvarchar(150)) AS Materia,
           CAST(ISNULL(app.FN_Grupos_Nombre(e.Per_Id), N'Sin docente') AS nvarchar(200)) AS Docente,
           CAST(cn.Cun_Descripcion AS nvarchar(100)) AS Grado,
           CAST(s.Sec_Descripcion AS nvarchar(50)) AS Seccion,
           CAST(md.Mda_Descripcion AS nvarchar(100)) AS Turno,
           COUNT(*) OVER () AS Total
    FROM app.FN_HorarioElementos_ClasesProbables(@Ani_Id, @Dias, DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @Ini),
                                                 DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @Fin), @Hel_Alcance, @Niv_Id, @Sea_Id, @Mda_Id) c
    LEFT JOIN app.tbDias dia ON dia.Dia_Id = c.Dia_Id
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = c.Mat_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = c.Emp_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = c.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = c.Sec_Id
    LEFT JOIN app.tbModalidades md ON md.Mda_Id = c.Mda_Id
    ORDER BY c.Dia_Id, c.MinInicio, cn.Cun_Descripcion, s.Sec_Descripcion;
END
GO

-- Guardar un elemento fijo: misma firma que en el script 100 más @ConfirmarClases (opcional, al final).
-- Si hay clases encima y no se confirma, rechaza con el aviso; con la confirmación guarda como siempre.
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Guardar
    @Hel_Id         int = NULL,
    @Ani_Id         int,
    @Hel_Nombre     nvarchar(80),
    @Hel_Tipo       varchar(15),
    @Hel_Dias       varchar(30),
    @Hel_HoraInicio varchar(8),
    @Hel_HoraFin    varchar(8),
    @Hel_Alcance    varchar(10),
    @Niv_Id         int = NULL,
    @Sea_Id         int = NULL,
    @Mda_Id         int = NULL,
    @Hel_Color      varchar(12),
    @Hel_Icono      varchar(30),
    @Hel_Activo     bit = 1,
    @Usuario        int = NULL,
    @ConfirmarClases bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Estado int = (SELECT al.Ani_Estado FROM app.tbAnioLectivo al WHERE al.Ani_Id = @Ani_Id AND al.Ani_EsEliminado = 0);
    IF @Estado IS NULL THROW 50091, N'Elija el año lectivo.', 1;
    IF @Estado >= 5 THROW 50091, N'Ese año lectivo ya está cerrado: su horario no se cambia.', 1;

    SET @Hel_Nombre = LTRIM(RTRIM(ISNULL(@Hel_Nombre, N'')));
    IF @Hel_Nombre = N'' THROW 50091, N'Escriba el nombre (por ejemplo: Recreo).', 1;
    IF @Hel_Tipo NOT IN ('recreo','almuerzo','formacion','acto','otro') THROW 50091, N'Elija el tipo.', 1;
    IF @Hel_Color NOT IN ('primary','success','warning','info','danger','secondary','dark') THROW 50091, N'Elija un color de la lista.', 1;
    IF @Hel_Icono NOT IN ('bi-cup-hot','bi-egg-fried','bi-flag','bi-megaphone','bi-music-note-beamed','bi-bell','bi-book','bi-people','bi-trophy','bi-star')
        THROW 50091, N'Elija un ícono de la lista.', 1;

    -- Días: solo del 1 (lunes) al 7 (domingo), sin repetir, en orden.
    IF EXISTS (SELECT 1 FROM STRING_SPLIT(ISNULL(@Hel_Dias, ''), ',') d
               WHERE ISNULL(TRY_CAST(LTRIM(RTRIM(d.value)) AS int), 0) NOT BETWEEN 1 AND 7)
        THROW 50091, N'Elija al menos un día de la semana.', 1;
    DECLARE @Dias varchar(13) = (SELECT STRING_AGG(CAST(v AS varchar(1)), ',') WITHIN GROUP (ORDER BY v)
                                 FROM (SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(d.value)) AS int) AS v
                                       FROM STRING_SPLIT(@Hel_Dias, ',') d) x);

    DECLARE @Ini time(0) = TRY_CAST(@Hel_HoraInicio AS time(0)), @Fin time(0) = TRY_CAST(@Hel_HoraFin AS time(0));
    IF @Ini IS NULL OR @Fin IS NULL THROW 50091, N'Indique la hora de inicio y la de fin.', 1;
    IF @Fin <= @Ini THROW 50091, N'La hora de fin debe ser después de la de inicio.', 1;

    IF @Hel_Alcance NOT IN ('colegio','nivel','seccion') THROW 50091, N'Elija a quién aplica.', 1;
    IF @Hel_Alcance = 'colegio' BEGIN SET @Niv_Id = NULL; SET @Sea_Id = NULL; END
    IF @Hel_Alcance = 'nivel'
    BEGIN
        SET @Sea_Id = NULL;
        IF @Niv_Id IS NULL OR NOT EXISTS (SELECT 1 FROM app.tbSeccionesAnio s WHERE s.Ani_Id = @Ani_Id AND s.Niv_Id = @Niv_Id AND s.Sea_EsEliminado = 0)
            THROW 50091, N'Elija un nivel que tenga secciones en ese año.', 1;
    END
    IF @Hel_Alcance = 'seccion'
    BEGIN
        SET @Niv_Id = NULL; SET @Mda_Id = NULL;
        IF @Sea_Id IS NULL OR NOT EXISTS (SELECT 1 FROM app.tbSeccionesAnio s WHERE s.Sea_Id = @Sea_Id AND s.Ani_Id = @Ani_Id AND s.Sea_EsEliminado = 0)
            THROW 50091, N'Elija una sección de ese año lectivo.', 1;
    END
    IF @Mda_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbModalidades m WHERE m.Mda_Id = @Mda_Id AND m.Mda_EsEliminado = 0)
        THROW 50091, N'Ese turno no existe.', 1;

    IF @Hel_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbHorarioElementos e WHERE e.Hel_Id = @Hel_Id AND e.Ani_Id = @Ani_Id AND e.Hel_EsEliminado = 0)
        THROW 50091, N'Ese elemento ya no existe.', 1;

    IF EXISTS (SELECT 1 FROM app.tbHorarioElementos e
               WHERE e.Ani_Id = @Ani_Id AND e.Hel_EsEliminado = 0 AND e.Hel_Id <> ISNULL(@Hel_Id, 0)
                 AND LOWER(e.Hel_Nombre) = LOWER(@Hel_Nombre) AND e.Hel_Alcance = @Hel_Alcance
                 AND ISNULL(e.Niv_Id, 0) = ISNULL(@Niv_Id, 0) AND ISNULL(e.Sea_Id, 0) = ISNULL(@Sea_Id, 0)
                 AND ISNULL(e.Mda_Id, 0) = ISNULL(@Mda_Id, 0) AND e.Hel_Dias = @Dias
                 AND e.Hel_HoraInicio = @Ini AND e.Hel_HoraFin = @Fin)
        THROW 50091, N'Ya existe un elemento igual (mismo nombre, días, horas y destino).', 1;

    -- Clases del horario que quedan encima: se guarda solo si quien edita lo confirma (la lista la da
    -- PR_tbHorarioElementos_Afectadas). Un elemento inactivo no tapa nada.
    IF ISNULL(@Hel_Activo, 1) = 1 AND ISNULL(@ConfirmarClases, 0) = 0
    BEGIN
        DECLARE @Cuantas int = (SELECT COUNT(*) FROM app.FN_HorarioElementos_ClasesProbables(
                                    @Ani_Id, @Dias, DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @Ini),
                                    DATEDIFF(MINUTE, CAST('00:00' AS time(0)), @Fin), @Hel_Alcance, @Niv_Id, @Sea_Id, @Mda_Id));
        IF @Cuantas > 0
        BEGIN
            DECLARE @Aviso nvarchar(300) = CONCAT(N'Hay ', @Cuantas, CASE WHEN @Cuantas = 1 THEN N' clase del horario que queda' ELSE N' clases del horario que quedan' END,
                                                  N' encima de este elemento. Revise cuáles y confirme para guardarlo igual.');
            THROW 50095, @Aviso, 1;
        END
    END

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @Hel_Id IS NULL
        BEGIN
            INSERT INTO app.tbHorarioElementos
                (Ani_Id, Hel_Nombre, Hel_Tipo, Hel_Dias, Hel_HoraInicio, Hel_HoraFin, Hel_Alcance, Niv_Id, Sea_Id, Mda_Id,
                 Hel_Color, Hel_Icono, Hel_Activo, Hel_UsuarioRegistra)
            VALUES (@Ani_Id, @Hel_Nombre, @Hel_Tipo, @Dias, @Ini, @Fin, @Hel_Alcance, @Niv_Id, @Sea_Id, @Mda_Id,
                    @Hel_Color, @Hel_Icono, ISNULL(@Hel_Activo, 1), @Usuario);
            SET @Hel_Id = SCOPE_IDENTITY();
        END
        ELSE
            UPDATE app.tbHorarioElementos
            SET Hel_Nombre = @Hel_Nombre, Hel_Tipo = @Hel_Tipo, Hel_Dias = @Dias, Hel_HoraInicio = @Ini, Hel_HoraFin = @Fin,
                Hel_Alcance = @Hel_Alcance, Niv_Id = @Niv_Id, Sea_Id = @Sea_Id, Mda_Id = @Mda_Id,
                Hel_Color = @Hel_Color, Hel_Icono = @Hel_Icono, Hel_Activo = ISNULL(@Hel_Activo, 1),
                Hel_UsuarioModifica = @Usuario, Hel_FechaModifica = SYSDATETIME()
            WHERE Hel_Id = @Hel_Id;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Hel_Id AS Id, (SELECT COUNT(*) FROM app.FN_HorarioElementos_ClasesEnChoque(@Hel_Id)) AS ClasesEnChoque;
END
GO

/* ───────────────────── 4a · Saldo inicial de efectivo sin depositar ───────────────────── */

-- Efectivo que ya había en caja sin depositar a una fecha (arranque del sistema). Se registra una sola
-- vez, con motivo, y suma al cuadre «efectivo cobrado vs depositado» desde su fecha. Si se equivocaron,
-- se anula con motivo y se registra otro.
IF OBJECT_ID('finanza.tbSaldoInicialEfectivo') IS NULL
CREATE TABLE finanza.tbSaldoInicialEfectivo (
    Sie_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbSaldoInicialEfectivo PRIMARY KEY,
    Sie_Fecha           date           NOT NULL,
    Sie_Monto           decimal(18,2)  NOT NULL CONSTRAINT CK_tbSaldoInicialEfectivo_Monto CHECK (Sie_Monto > 0),
    Sie_Motivo          nvarchar(300)  NOT NULL,
    Sie_EsAnulado       bit            NOT NULL CONSTRAINT DF_tbSaldoInicialEfectivo_EsAnulado DEFAULT (0),
    Sie_MotivoAnulacion nvarchar(300)  NULL,
    Sie_FechaAnulacion  datetime2(0)   NULL,
    Sie_UsuarioAnula    int            NULL,
    Sie_UsuarioRegistra int            NULL,
    Sie_FechaRegistra   datetime2(0)   NOT NULL CONSTRAINT DF_tbSaldoInicialEfectivo_Fecha DEFAULT (SYSDATETIME())
);
GO
-- Una sola vez: solo puede haber uno sin anular.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbSaldoInicialEfectivo_Vigente')
    CREATE UNIQUE INDEX UX_tbSaldoInicialEfectivo_Vigente ON finanza.tbSaldoInicialEfectivo (Sie_EsAnulado) WHERE Sie_EsAnulado = 0;
GO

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
      - ISNULL((SELECT SUM(g.Gas_Monto) FROM finanza.tbGastos g
                WHERE g.Fpa_Id = @Efectivo AND g.Gas_EsAnulado = 0 AND g.Gas_Fecha <= @Hasta
                  AND (@ExcluirGasId IS NULL OR g.Gas_Id <> @ExcluirGasId)), 0)
      - ISNULL((SELECT SUM(d.Dep_Monto) FROM finanza.tbDepositosBanco d
                WHERE d.Dep_EsAnulado = 0 AND d.Dep_Fecha <= @Hasta
                  AND (@ExcluirDepId IS NULL OR d.Dep_Id <> @ExcluirDepId)), 0);
END
GO

-- El saldo inicial vigente (sin filas si no hay).
CREATE OR ALTER PROCEDURE finanza.PR_SaldoInicialEfectivo_Obtener
AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.Sie_Id, s.Sie_Fecha, s.Sie_Monto, s.Sie_Motivo, s.Sie_FechaRegistra,
           u.Usu_Name AS RegistradoPor
    FROM finanza.tbSaldoInicialEfectivo s
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = s.Sie_UsuarioRegistra
    WHERE s.Sie_EsAnulado = 0;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_SaldoInicialEfectivo_Guardar
    @Fecha   date,
    @Monto   decimal(18,2),
    @Motivo  nvarchar(300),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);

    IF @Fecha IS NULL OR YEAR(@Fecha) < 2000 THROW 50090, N'Indique la fecha del saldo inicial.', 1;
    IF @Fecha > @Hoy THROW 50090, N'El saldo inicial no puede tener fecha futura.', 1;
    IF @Monto IS NULL OR @Monto <= 0 THROW 50090, N'El monto debe ser mayor que cero.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;
    IF @Motivo IS NULL THROW 50090, N'Escriba el motivo (por ejemplo: efectivo en caja al empezar a usar el sistema).', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1
        THROW 50090, N'Ese mes está cerrado: no se puede registrar un saldo inicial con esa fecha.', 1;

    DECLARE @Sie_Id int;
    BEGIN TRAN;
    IF EXISTS (SELECT 1 FROM finanza.tbSaldoInicialEfectivo WITH (UPDLOCK, HOLDLOCK) WHERE Sie_EsAnulado = 0)
        THROW 50090, N'Ya hay un saldo inicial registrado: se registra una sola vez. Si se equivocó, anúlelo con motivo y registre el correcto.', 1;
    INSERT INTO finanza.tbSaldoInicialEfectivo (Sie_Fecha, Sie_Monto, Sie_Motivo, Sie_UsuarioRegistra)
    VALUES (@Fecha, ROUND(@Monto, 2), @Motivo, @Usuario);
    SET @Sie_Id = SCOPE_IDENTITY();
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('saldoinicial', @Sie_Id, 'registrado',
            finanza.FN_Lempiras(@Monto) + N' · ' + FORMAT(@Fecha, 'dd/MM/yyyy') + N' · ' + @Motivo, @Usuario);
    COMMIT;

    SELECT @Sie_Id AS Id, CAST('registrado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

CREATE OR ALTER PROCEDURE finanza.PR_SaldoInicialEfectivo_Anular
    @Motivo  nvarchar(300),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50090, N'Escriba por qué se anula el saldo inicial.', 1;

    DECLARE @Sie_Id int, @Fecha date, @Monto decimal(18,2);
    BEGIN TRAN;
    SELECT @Sie_Id = Sie_Id, @Fecha = Sie_Fecha, @Monto = Sie_Monto
    FROM finanza.tbSaldoInicialEfectivo WITH (UPDLOCK) WHERE Sie_EsAnulado = 0;
    IF @Sie_Id IS NULL THROW 50090, N'No hay un saldo inicial registrado.', 1;
    IF finanza.FN_MesContableCerrado(@Fecha) = 1 THROW 50090, N'El mes del saldo inicial está cerrado: reábralo para anularlo.', 1;

    UPDATE finanza.tbSaldoInicialEfectivo
    SET Sie_EsAnulado = 1, Sie_MotivoAnulacion = @Motivo, Sie_FechaAnulacion = SYSDATETIME(), Sie_UsuarioAnula = @Usuario
    WHERE Sie_Id = @Sie_Id;
    INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
    VALUES ('saldoinicial', @Sie_Id, 'anulado', finanza.FN_Lempiras(@Monto) + N' · Motivo: ' + @Motivo, @Usuario);
    COMMIT;

    SELECT @Sie_Id AS Id, CAST('anulado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

-- Indicadores de Depósitos: las mismas columnas del script 095 y, al final, el saldo inicial vigente.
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
           (SELECT COUNT(*) FROM finanza.tbCuentasBanco WHERE Cba_EsActiva = 1) AS CuentasActivas,
           si.Sie_Fecha AS SaldoInicialFecha,
           si.Sie_Monto AS SaldoInicialMonto,
           si.Sie_Motivo AS SaldoInicialMotivo
    FROM (SELECT 1 AS x) uno
    OUTER APPLY (SELECT TOP (1) d.Dep_Fecha, d.Dep_Monto, b.Cba_Banco + N' · ' + b.Cba_Numero AS Cuenta
                 FROM finanza.tbDepositosBanco d JOIN finanza.tbCuentasBanco b ON b.Cba_Id = d.Cba_Id
                 WHERE d.Dep_EsAnulado = 0 ORDER BY d.Dep_Fecha DESC, d.Dep_Id DESC) u
    OUTER APPLY (SELECT TOP (1) s.Sie_Fecha, s.Sie_Monto, s.Sie_Motivo
                 FROM finanza.tbSaldoInicialEfectivo s WHERE s.Sie_EsAnulado = 0) si;
END
GO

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

DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES (N'Registrar saldo inicial de efectivo', N'|admin|contador|');
INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Financiero' FROM @Pantallas x
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = x.Nombre);
INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
JOIN @Pantallas x ON x.Nombre = p.Pan_Descripcion
JOIN seguridad.tbRoles r ON r.Rol_EsEliminado = 0
                        AND x.Roles LIKE N'%|' + LOWER(LTRIM(RTRIM(r.Rol_Descripcion))) + N'|%'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas y WHERE y.Rol_Id = r.Rol_Id AND y.Pan_Id = p.Pan_Id);
GO

/* ───────────────────── 4b · Presupuesto por trimestre ───────────────────── */

-- Pre_Trimestre vacío = monto del año (como siempre); 1 a 4 = monto de ese trimestre. Una categoría o
-- concepto se define o por año o por trimestres, no las dos cosas a la vez.
IF COL_LENGTH('finanza.tbPresupuestos', 'Pre_Trimestre') IS NULL
    ALTER TABLE finanza.tbPresupuestos ADD Pre_Trimestre tinyint NULL CONSTRAINT CK_tbPresupuestos_Trimestre CHECK (Pre_Trimestre BETWEEN 1 AND 4);
GO
IF COL_LENGTH('finanza.tbPresupuestos', 'Pre_Periodo') IS NULL
    ALTER TABLE finanza.tbPresupuestos ADD Pre_Periodo AS (CAST(ISNULL(Pre_Trimestre, 0) AS tinyint)) PERSISTED;
GO
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Gasto' AND object_id = OBJECT_ID('finanza.tbPresupuestos')
           AND NOT EXISTS (SELECT 1 FROM sys.index_columns ic JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                           WHERE ic.object_id = OBJECT_ID('finanza.tbPresupuestos') AND ic.index_id = indexes.index_id AND c.name = 'Pre_Periodo'))
    DROP INDEX UX_tbPresupuestos_Gasto ON finanza.tbPresupuestos;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Gasto')
    CREATE UNIQUE INDEX UX_tbPresupuestos_Gasto ON finanza.tbPresupuestos (Pre_Anio, Cga_Id, Pre_Periodo) WHERE Pre_Tipo = 'G';
GO
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Ingreso' AND object_id = OBJECT_ID('finanza.tbPresupuestos')
           AND NOT EXISTS (SELECT 1 FROM sys.index_columns ic JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                           WHERE ic.object_id = OBJECT_ID('finanza.tbPresupuestos') AND ic.index_id = indexes.index_id AND c.name = 'Pre_Periodo'))
    DROP INDEX UX_tbPresupuestos_Ingreso ON finanza.tbPresupuestos;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_tbPresupuestos_Ingreso')
    CREATE UNIQUE INDEX UX_tbPresupuestos_Ingreso ON finanza.tbPresupuestos (Pre_Anio, Cpa_Id, Pre_Periodo) WHERE Pre_Tipo = 'I';
GO

-- Presupuesto vs real. Sin @Trimestre es el año completo (con el presupuesto del año o la suma de sus
-- trimestres). Con @Trimestre (1 a 4) compara solo ese trimestre: lo gastado o cobrado en sus tres meses
-- contra el monto de ese trimestre; lo que tiene presupuesto anual queda con estado 'anual' (sin comparar).
-- Columnas nuevas al final: Trimestre, TipoPresupuesto ('anual' | 'trimestres' | 'ninguno').
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Ejecucion
    @Anio      int,
    @Trimestre tinyint = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    IF @Trimestre IS NOT NULL AND @Trimestre NOT BETWEEN 1 AND 4 THROW 50090, N'El trimestre debe ser de 1 a 4.', 1;
    DECLARE @Ini date = DATEFROMPARTS(@Anio, ISNULL((@Trimestre - 1) * 3 + 1, 1), 1);
    DECLARE @Fin date = CASE WHEN @Trimestre IS NULL THEN DATEFROMPARTS(@Anio + 1, 1, 1) ELSE DATEADD(MONTH, 3, @Ini) END;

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
    -- Un renglón por categoría o concepto con lo presupuestado (año, trimestres y el trimestre pedido).
    pres AS (
        SELECT pr.Pre_Tipo, ISNULL(pr.Cga_Id, pr.Cpa_Id) AS RefId,
               MAX(CASE WHEN pr.Pre_Trimestre IS NULL THEN pr.Pre_Id END) AS IdAnual,
               SUM(CASE WHEN pr.Pre_Trimestre IS NULL THEN pr.Pre_Monto END) AS MontoAnual,
               COUNT(CASE WHEN pr.Pre_Trimestre IS NOT NULL THEN 1 END) AS NTrimestres,
               SUM(CASE WHEN pr.Pre_Trimestre IS NOT NULL THEN pr.Pre_Monto END) AS MontoTrimestres,
               MAX(CASE WHEN pr.Pre_Trimestre = @Trimestre THEN pr.Pre_Id END) AS IdTrimestre,
               SUM(CASE WHEN pr.Pre_Trimestre = @Trimestre THEN pr.Pre_Monto END) AS MontoTrimestre
        FROM finanza.tbPresupuestos pr
        WHERE pr.Pre_Anio = @Anio
        GROUP BY pr.Pre_Tipo, ISNULL(pr.Cga_Id, pr.Cpa_Id)
    ),
    filas AS (
        SELECT CAST('G' AS char(1)) AS Pre_Tipo, c.Cga_Id AS RefId, c.Cga_Codigo AS Codigo, c.Cga_Nombre AS Nombre,
               ISNULL(g.Monto, 0) AS RealMonto, p.IdAnual, p.MontoAnual, p.NTrimestres, p.MontoTrimestres, p.IdTrimestre, p.MontoTrimestre
        FROM finanza.tbCategoriasGasto c
        LEFT JOIN pres p ON p.Pre_Tipo = 'G' AND p.RefId = c.Cga_Id
        LEFT JOIN gastos g ON g.Cga_Id = c.Cga_Id
        WHERE p.RefId IS NOT NULL OR g.Monto IS NOT NULL
        UNION ALL
        SELECT 'I', cp.Cpa_Id, NULL, cp.Cpa_Descripcion,
               ISNULL(cb.Monto, 0), p.IdAnual, p.MontoAnual, p.NTrimestres, p.MontoTrimestres, p.IdTrimestre, p.MontoTrimestre
        FROM finanza.tbConceptosPago cp
        LEFT JOIN pres p ON p.Pre_Tipo = 'I' AND p.RefId = cp.Cpa_Id
        LEFT JOIN cobros cb ON cb.Cpa_Id = cp.Cpa_Id
        WHERE p.RefId IS NOT NULL OR cb.Monto IS NOT NULL
    ),
    calc AS (
        SELECT f.*,
               CAST(CASE WHEN f.IdAnual IS NOT NULL THEN 'anual' WHEN f.NTrimestres > 0 THEN 'trimestres' ELSE 'ninguno' END AS varchar(10)) AS TipoPresupuesto,
               -- Id de la fila que se puede cambiar o quitar desde esta vista
               CASE WHEN @Trimestre IS NULL THEN f.IdAnual ELSE f.IdTrimestre END AS Pre_Id,
               CASE WHEN @Trimestre IS NULL THEN ISNULL(f.MontoAnual, 0) + ISNULL(f.MontoTrimestres, 0)
                    ELSE CASE WHEN f.NTrimestres > 0 THEN ISNULL(f.MontoTrimestre, 0) ELSE 0 END END AS Presupuestado,
               CAST(CASE WHEN @Trimestre IS NULL THEN CASE WHEN f.IdAnual IS NOT NULL OR f.NTrimestres > 0 THEN 1 ELSE 0 END
                         ELSE CASE WHEN f.IdTrimestre IS NOT NULL THEN 1 ELSE 0 END END AS bit) AS TienePresupuesto
        FROM filas f
    )
    SELECT x.Pre_Id, x.Pre_Tipo, x.RefId, x.Codigo, x.Nombre, x.TienePresupuesto,
           CAST(x.Presupuestado AS decimal(18,2)) AS Presupuestado,
           CAST(x.RealMonto AS decimal(18,2)) AS RealMonto,
           CAST(x.RealMonto - x.Presupuestado AS decimal(18,2)) AS Diferencia,
           CAST(CASE WHEN x.Presupuestado > 0 THEN x.RealMonto * 100.0 / x.Presupuestado END AS decimal(9,1)) AS PorcentajeUsado,
           CAST(CASE
                    WHEN @Trimestre IS NOT NULL AND x.TipoPresupuesto = 'anual' THEN 'anual'
                    WHEN x.TienePresupuesto = 0 THEN 'sin-presupuesto'
                    WHEN x.Pre_Tipo = 'G' AND x.RealMonto > x.Presupuestado THEN 'excedido'
                    WHEN x.Pre_Tipo = 'G' AND x.Presupuestado > 0 AND x.RealMonto * 100.0 / x.Presupuestado >= 90 THEN 'alerta'
                    WHEN x.Pre_Tipo = 'G' THEN 'ok'
                    WHEN x.RealMonto >= x.Presupuestado THEN 'cumplido'
                    ELSE 'en-curso' END AS varchar(20)) AS Estado,
           reg.Pre_Nota,
           ISNULL(um.Usu_Name, ur.Usu_Name) AS UsuarioCambio,
           ISNULL(reg.Pre_FechaModifica, reg.Pre_FechaRegistra) AS FechaCambio,
           CAST(@Trimestre AS int) AS Trimestre,
           x.TipoPresupuesto
    FROM calc x
    OUTER APPLY (SELECT TOP (1) r.Pre_Nota, r.Pre_UsuarioModifica, r.Pre_UsuarioRegistra, r.Pre_FechaModifica, r.Pre_FechaRegistra
                 FROM finanza.tbPresupuestos r
                 WHERE r.Pre_Anio = @Anio AND r.Pre_Tipo = x.Pre_Tipo AND ISNULL(r.Cga_Id, r.Cpa_Id) = x.RefId
                   AND (@Trimestre IS NULL OR r.Pre_Trimestre = @Trimestre OR r.Pre_Trimestre IS NULL)
                 ORDER BY ISNULL(r.Pre_FechaModifica, r.Pre_FechaRegistra) DESC, r.Pre_Id DESC) reg
    LEFT JOIN seguridad.tbUsuarios um ON um.Usu_Id = reg.Pre_UsuarioModifica
    LEFT JOIN seguridad.tbUsuarios ur ON ur.Usu_Id = reg.Pre_UsuarioRegistra
    ORDER BY x.Pre_Tipo,   -- G (gastos) primero, I (ingresos) después
             CASE WHEN x.Pre_Tipo = 'G' AND x.TienePresupuesto = 1 AND x.RealMonto > x.Presupuestado THEN 0
                  WHEN x.Pre_Tipo = 'G' AND x.TienePresupuesto = 0 THEN 1 ELSE 2 END,
             CASE WHEN x.Pre_Tipo = 'G' THEN x.RealMonto - x.Presupuestado ELSE x.RealMonto END DESC,
             x.Nombre;
END
GO

-- Escribir o revisar el monto de una categoría (G) o concepto (I): del año (@Trimestre vacío) o de un
-- trimestre. Misma firma del script 095 más @Trimestre (opcional, al final).
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Guardar
    @Anio      int,
    @Tipo      char(1),
    @RefId     int,
    @Monto     decimal(18,2),
    @Nota      nvarchar(1000) = NULL,
    @Usuario   int = NULL,
    @Trimestre tinyint = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    IF @Anio IS NULL OR @Anio NOT BETWEEN 2000 AND 2100 THROW 50090, N'Elija un año válido.', 1;
    IF ISNULL(@Tipo, '') NOT IN ('G', 'I') THROW 50090, N'Diga si el monto es de un gasto o de un ingreso.', 1;
    IF @Trimestre IS NOT NULL AND @Trimestre NOT BETWEEN 1 AND 4 THROW 50090, N'El trimestre debe ser de 1 a 4.', 1;
    IF @Monto IS NULL OR @Monto < 0 THROW 50090, N'El monto no puede ser negativo.', 1;
    IF @Monto > 1000000000 THROW 50090, N'El monto es demasiado grande.', 1;

    DECLARE @Nombre nvarchar(150);
    IF @Tipo = 'G' SELECT @Nombre = Cga_Nombre FROM finanza.tbCategoriasGasto WHERE Cga_Id = @RefId;
    ELSE SELECT @Nombre = Cpa_Descripcion FROM finanza.tbConceptosPago WHERE Cpa_Id = @RefId AND ISNULL(Cpa_EsEliminado, 0) = 0;
    IF @Nombre IS NULL THROW 50090, N'Elija la categoría de gasto o el concepto de pago.', 1;

    DECLARE @Pre_Id int, @Antes decimal(18,2), @NotaAntes nvarchar(1000);
    DECLARE @Etiqueta nvarchar(20) = CASE WHEN @Trimestre IS NULL THEN N'' ELSE N' · Trimestre ' + CAST(@Trimestre AS nvarchar(1)) END;
    BEGIN TRAN;
    SELECT @Pre_Id = Pre_Id, @Antes = Pre_Monto, @NotaAntes = Pre_Nota
    FROM finanza.tbPresupuestos WITH (UPDLOCK, HOLDLOCK)
    WHERE Pre_Anio = @Anio AND Pre_Tipo = @Tipo AND ISNULL(Pre_Trimestre, 0) = ISNULL(@Trimestre, 0)
      AND ((@Tipo = 'G' AND Cga_Id = @RefId) OR (@Tipo = 'I' AND Cpa_Id = @RefId));

    IF @Pre_Id IS NULL
    BEGIN
        -- O el año, o los trimestres: no las dos cosas a la vez.
        IF @Trimestre IS NULL AND EXISTS (SELECT 1 FROM finanza.tbPresupuestos WHERE Pre_Anio = @Anio AND Pre_Tipo = @Tipo AND Pre_Trimestre IS NOT NULL
                                          AND ((@Tipo = 'G' AND Cga_Id = @RefId) OR (@Tipo = 'I' AND Cpa_Id = @RefId)))
            THROW 50090, N'Esa partida ya se definió por trimestre: quite los montos de los trimestres para ponerle un monto del año.', 1;
        IF @Trimestre IS NOT NULL AND EXISTS (SELECT 1 FROM finanza.tbPresupuestos WHERE Pre_Anio = @Anio AND Pre_Tipo = @Tipo AND Pre_Trimestre IS NULL
                                              AND ((@Tipo = 'G' AND Cga_Id = @RefId) OR (@Tipo = 'I' AND Cpa_Id = @RefId)))
            THROW 50090, N'Esa partida ya tiene un monto del año: quítelo para definirla por trimestre.', 1;

        INSERT INTO finanza.tbPresupuestos (Pre_Anio, Pre_Tipo, Cga_Id, Cpa_Id, Pre_Monto, Pre_Nota, Pre_UsuarioRegistra, Pre_Trimestre)
        VALUES (@Anio, @Tipo, CASE WHEN @Tipo = 'G' THEN @RefId END, CASE WHEN @Tipo = 'I' THEN @RefId END, ROUND(@Monto, 2), @Nota, @Usuario, @Trimestre);
        SET @Pre_Id = SCOPE_IDENTITY();
        INSERT INTO finanza.tbEgresosHistorial (Ehi_Entidad, Ehi_EntidadId, Ehi_Accion, Ehi_Detalle, Usu_Id)
        VALUES ('presupuesto', @Pre_Id, 'creado',
                CAST(@Anio AS nvarchar(4)) + @Etiqueta + N' · ' + CASE WHEN @Tipo = 'G' THEN N'Gasto' ELSE N'Ingreso' END + N' · ' + @Nombre + N' · ' + finanza.FN_Lempiras(@Monto),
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
            CAST(@Anio AS nvarchar(4)) + @Etiqueta + N' · ' + @Nombre + N' · ' + finanza.FN_Lempiras(@Antes) + N' → ' + finanza.FN_Lempiras(@Monto)
            + CASE WHEN ISNULL(@NotaAntes, N'') <> ISNULL(@Nota, N'') THEN N' · se cambió la nota' ELSE N'' END,
            @Usuario);
    COMMIT;

    SELECT @Pre_Id AS Id, CAST('revisado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Mensaje;
END
GO

-- Quitar un monto (del año o de un trimestre). Mismo comportamiento; el historial dice el trimestre.
CREATE OR ALTER PROCEDURE finanza.PR_Presupuesto_Quitar
    @Pre_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Detalle nvarchar(400);
    BEGIN TRAN;
    SELECT @Detalle = CAST(p.Pre_Anio AS nvarchar(4)) + ISNULL(N' · Trimestre ' + CAST(p.Pre_Trimestre AS nvarchar(1)), N'')
                      + N' · ' + ISNULL(c.Cga_Nombre, cp.Cpa_Descripcion) + N' · era ' + finanza.FN_Lempiras(p.Pre_Monto)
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
