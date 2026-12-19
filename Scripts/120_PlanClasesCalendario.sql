/* =============================================================================
   120 · Plan de clases (copiar a otra sección / año) y Calendario escolar (días que se repiten)

   Plan de clases
   - Un plan es de un grupo (materia + sección + docente + semestre + año; ver script 119). Se puede
     copiar a otros grupos de la MISMA materia: otra sección o el año siguiente cuando su horario ya exista.
   - PR_PlanClases_Destinos propone los grupos; PR_PlanClases_Copiar con @Confirmar = 0 devuelve la
     vista previa (qué semanas se copian y cuáles chocan) y con @Confirmar = 1 copia. Las copias nacen
     "Pendiente". Semana ya planificada en el destino: se omite, o se reemplaza con @Reemplazar = 1.
   - El docente solo copia desde y hacia grupos suyos (@Emp_Id lo fija la API; NULL = todo).

   Calendario escolar
   - Días que se repiten cada semana o cada mes hasta una fecha (máximo 120 días). Cada repetición es un
     día normal del calendario (así lo leen igual el portal, los cierres y los dashboards); las del mismo
     grupo comparten la clave 'SERIE-<10 caracteres>-<n>' en Eve_ClaveOrigen. Nacen borrador.
   - Publicar o quitar toda la serie (o desde un día en adelante) de una vez.
   Permiso nuevo "Ver todos los planes de clases" (admin). Respuestas en JSON. Errores de validación: THROW 50120. Idempotente.
   ============================================================================= */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ───────────── Plan de clases ───────────── */

-- { Grupo: {Hor_Id, Anio, Materia, Grado, Seccion, Docente, Alumnos}, Planes: [...] } de todo el grupo.
CREATE OR ALTER PROCEDURE app.PR_PlanClases_Grupo
    @Hor_Id int,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Docente_Puede(@Hor_Id, @Emp_Id) = 0 THROW 50120, N'Ese grupo no es de sus clases.', 1;
    SELECT
        JSON_QUERY((SELECT TOP (1) (SELECT MIN(z.Hor_Id) FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z) AS Hor_Id,
                    h.Hor_Año AS Anio, LTRIM(RTRIM(m.Mat_Nombre)) AS Materia, LTRIM(RTRIM(cn.Cun_Descripcion)) AS Grado,
                    LTRIM(RTRIM(s.Sec_Descripcion)) AS Seccion, app.FN_Sustitucion_Nombre(h.Emp_Id) AS Docente,
                    (SELECT COUNT(*) FROM app.FN_Evaluacion_Alumnos(h.Hor_Año, h.Sec_Id, h.Cur_Id, h.Cun_Id)) AS Alumnos
                    FROM app.tbHorarios h
                    LEFT JOIN app.tbMaterias m ON m.Mat_Id = h.Mat_Id
                    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = h.Cun_Id
                    LEFT JOIN app.tbSecciones s ON s.Sec_Id = h.Sec_Id
                    WHERE h.Hor_Id = @Hor_Id
                    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)) AS Grupo,
        (SELECT p.Pla_Id, p.Hor_Id, p.Pla_Semana, p.Pla_Tema, p.Pla_Objetivos, p.Pla_Recursos, p.Pla_Estado
         FROM app.tbPlanClases p
         WHERE p.Pla_EsEliminado = 0
           AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z WHERE z.Hor_Id = p.Hor_Id)
         ORDER BY p.Pla_Semana, p.Pla_Id
         FOR JSON PATH) AS Planes
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- Grupos de la misma materia a donde se puede copiar el plan (no el mismo grupo).
CREATE OR ALTER PROCEDURE app.PR_PlanClases_Destinos
    @Hor_Id int,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Docente_Puede(@Hor_Id, @Emp_Id) = 0 THROW 50120, N'Ese grupo no es de sus clases.', 1;
    DECLARE @Anio int, @Mat int, @Sem int, @Sec int, @Cur int, @Cun int, @Emp int;
    SELECT @Anio = Hor_Año, @Mat = Mat_Id, @Sem = Sem_Id, @Sec = Sec_Id, @Cur = Cur_Id, @Cun = Cun_Id, @Emp = Emp_Id
    FROM app.tbHorarios WHERE Hor_Id = @Hor_Id;

    SELECT g.Hor_Id, g.Anio, g.Emp_Id,
           LTRIM(RTRIM(m.Mat_Nombre)) AS Materia, LTRIM(RTRIM(cn.Cun_Descripcion)) AS Grado, LTRIM(RTRIM(s.Sec_Descripcion)) AS Seccion,
           app.FN_Sustitucion_Nombre(g.Emp_Id) AS Docente,
           CAST(CASE WHEN g.Cun_Id = @Cun THEN 1 ELSE 0 END AS bit) AS MismoGrado,
           CAST(CASE WHEN g.Anio > @Anio THEN 1 ELSE 0 END AS bit) AS AnioSiguiente,
           (SELECT COUNT(*) FROM app.tbPlanClases p
            WHERE p.Pla_EsEliminado = 0
              AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(g.Hor_Id) z WHERE z.Hor_Id = p.Hor_Id)) AS PlanesActuales
    FROM app.FN_Docente_Grupos(@Emp_Id, NULL) g
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = g.Mat_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = g.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = g.Sec_Id
    WHERE g.Mat_Id = @Mat AND g.Anio >= @Anio - 1
      AND NOT (g.Anio = @Anio AND g.Sem_Id = @Sem AND g.Sec_Id = @Sec AND g.Cur_Id = @Cur AND g.Cun_Id = @Cun AND g.Emp_Id = @Emp)
    ORDER BY g.Anio DESC, CASE WHEN g.Cun_Id = @Cun THEN 0 ELSE 1 END, cn.Cun_Id, s.Sec_Descripcion
    FOR JSON PATH;
END
GO

-- Vista previa (@Confirmar = 0) o copia (@Confirmar = 1). @Destinos = "Hor_Id,Hor_Id". @Semanas = "1,2,5" (NULL = todas).
CREATE OR ALTER PROCEDURE app.PR_PlanClases_Copiar
    @Hor_Id     int,
    @Destinos   varchar(max),
    @Semanas    varchar(200) = NULL,
    @Reemplazar bit = 0,
    @Confirmar  bit = 0,
    @Usuario    int = NULL,
    @Emp_Id     int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF app.FN_Docente_Puede(@Hor_Id, @Emp_Id) = 0 THROW 50120, N'Ese grupo no es de sus clases.', 1;
    SET @Reemplazar = ISNULL(@Reemplazar, 0);

    DECLARE @D TABLE (Hor_Id int PRIMARY KEY);
    INSERT INTO @D SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@Destinos, ',')
    WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    IF NOT EXISTS (SELECT 1 FROM @D) THROW 50120, N'Elija a dónde copiar el plan.', 1;
    IF EXISTS (SELECT 1 FROM @D d WHERE app.FN_Docente_Puede(d.Hor_Id, @Emp_Id) = 0)
        THROW 50120, N'Uno de los grupos de destino no es de sus clases.', 1;
    -- Un destino por grupo, y nunca el mismo grupo de origen.
    DECLARE @G TABLE (Hor_Id int PRIMARY KEY);
    INSERT INTO @G SELECT DISTINCT (SELECT MIN(z.Hor_Id) FROM app.FN_Docente_HorariosDelGrupo(d.Hor_Id) z) FROM @D d;
    DELETE g FROM @G g WHERE EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z WHERE z.Hor_Id = g.Hor_Id);
    IF NOT EXISTS (SELECT 1 FROM @G) THROW 50120, N'El destino es el mismo grupo de origen.', 1;
    IF EXISTS (SELECT 1 FROM @G g JOIN app.tbHorarios hd ON hd.Hor_Id = g.Hor_Id
               JOIN app.tbHorarios ho ON ho.Hor_Id = @Hor_Id WHERE hd.Mat_Id <> ho.Mat_Id)
        THROW 50120, N'Solo se copia el plan a grupos de la misma materia.', 1;

    DECLARE @S TABLE (Semana smallint PRIMARY KEY);
    IF @Semanas IS NOT NULL AND LTRIM(RTRIM(@Semanas)) <> ''
        INSERT INTO @S SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS smallint) FROM STRING_SPLIT(@Semanas, ',')
        WHERE TRY_CAST(LTRIM(RTRIM(value)) AS smallint) IS NOT NULL;

    -- Planes de origen a copiar (una fila por semana; si hubiera dos en la misma semana, se copian ambas).
    DECLARE @O TABLE (Pla_Id int PRIMARY KEY, Semana smallint, Tema nvarchar(200), Objetivos nvarchar(max), Recursos nvarchar(300));
    INSERT INTO @O
    SELECT p.Pla_Id, p.Pla_Semana, p.Pla_Tema, p.Pla_Objetivos, p.Pla_Recursos
    FROM app.tbPlanClases p
    WHERE p.Pla_EsEliminado = 0
      AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z WHERE z.Hor_Id = p.Hor_Id)
      AND (NOT EXISTS (SELECT 1 FROM @S) OR p.Pla_Semana IN (SELECT Semana FROM @S));
    IF NOT EXISTS (SELECT 1 FROM @O) THROW 50120, N'El plan de origen no tiene semanas para copiar.', 1;

    IF ISNULL(@Confirmar, 0) = 0
    BEGIN
        SELECT g.Hor_Id,
               LTRIM(RTRIM(m.Mat_Nombre)) AS Materia, LTRIM(RTRIM(cn.Cun_Descripcion)) AS Grado, LTRIM(RTRIM(s.Sec_Descripcion)) AS Seccion,
               h.Hor_Año AS Anio,
               (SELECT COUNT(*) FROM @O) AS Semanas,
               (SELECT COUNT(DISTINCT o.Semana) FROM @O o WHERE EXISTS (
                    SELECT 1 FROM app.tbPlanClases p WHERE p.Pla_EsEliminado = 0 AND p.Pla_Semana = o.Semana
                      AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(g.Hor_Id) z WHERE z.Hor_Id = p.Hor_Id))) AS Chocan,
               (SELECT o.Semana, o.Tema,
                       CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbPlanClases p WHERE p.Pla_EsEliminado = 0 AND p.Pla_Semana = o.Semana
                            AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(g.Hor_Id) z WHERE z.Hor_Id = p.Hor_Id))
                            THEN 1 ELSE 0 END AS bit) AS Choca
                FROM @O o ORDER BY o.Semana FOR JSON PATH) AS Detalle
        FROM @G g
        JOIN app.tbHorarios h ON h.Hor_Id = g.Hor_Id
        LEFT JOIN app.tbMaterias m ON m.Mat_Id = h.Mat_Id
        LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = h.Cun_Id
        LEFT JOIN app.tbSecciones s ON s.Sec_Id = h.Sec_Id
        ORDER BY h.Hor_Año, s.Sec_Descripcion
        FOR JSON PATH;
        RETURN;
    END

    DECLARE @Copiadas int = 0, @Omitidas int = 0, @Reemplazadas int = 0;
    BEGIN TRANSACTION;
    IF @Reemplazar = 1
    BEGIN
        UPDATE p SET Pla_EsEliminado = 1, Pla_UsuarioModifica = @Usuario, Pla_FechaModifica = GETDATE()
        FROM app.tbPlanClases p
        JOIN @G g ON EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(g.Hor_Id) z WHERE z.Hor_Id = p.Hor_Id)
        WHERE p.Pla_EsEliminado = 0 AND p.Pla_Semana IN (SELECT Semana FROM @O);
        SET @Reemplazadas = @@ROWCOUNT;
    END

    INSERT INTO app.tbPlanClases (Hor_Id, Pla_Semana, Pla_Tema, Pla_Objetivos, Pla_Recursos, Pla_Estado, Pla_UsuarioRegistra, Pla_FechaRegistra)
    SELECT g.Hor_Id, o.Semana, o.Tema, o.Objetivos, o.Recursos, N'Pendiente', ISNULL(@Usuario, 0), GETDATE()
    FROM @G g CROSS JOIN @O o
    WHERE NOT EXISTS (SELECT 1 FROM app.tbPlanClases p
                      WHERE p.Pla_EsEliminado = 0 AND p.Pla_Semana = o.Semana
                        AND EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(g.Hor_Id) z WHERE z.Hor_Id = p.Hor_Id));
    SET @Copiadas = @@ROWCOUNT;
    SET @Omitidas = (SELECT COUNT(*) FROM @G) * (SELECT COUNT(*) FROM @O) - @Copiadas;
    COMMIT TRANSACTION;

    SELECT CAST(1 AS bit) AS Ok, @Copiadas AS Copiadas, @Omitidas AS Omitidas, @Reemplazadas AS Reemplazadas
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- Crear (@Pla_Id NULL/0) o cambiar una semana del plan. El docente solo toca planes de sus grupos.
CREATE OR ALTER PROCEDURE app.PR_PlanClases_Guardar
    @Pla_Id        int = NULL,
    @Hor_Id        int,
    @Pla_Semana    smallint,
    @Pla_Tema      nvarchar(200),
    @Pla_Objetivos nvarchar(max) = NULL,
    @Pla_Recursos  nvarchar(300) = NULL,
    @Pla_Estado    nvarchar(20) = N'Pendiente',
    @Usuario       int = NULL,
    @Emp_Id        int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Pla_Tema = LTRIM(RTRIM(ISNULL(@Pla_Tema, N'')));
    SET @Pla_Objetivos = NULLIF(LTRIM(RTRIM(@Pla_Objetivos)), N'');
    SET @Pla_Recursos = NULLIF(LTRIM(RTRIM(@Pla_Recursos)), N'');
    IF @Pla_Tema = N'' THROW 50120, N'Escriba el tema de la semana.', 1;
    IF LEN(@Pla_Tema) > 200 THROW 50120, N'El tema admite hasta 200 caracteres.', 1;
    IF LEN(ISNULL(@Pla_Recursos, N'')) > 300 THROW 50120, N'Los recursos admiten hasta 300 caracteres.', 1;
    IF @Pla_Semana IS NULL OR @Pla_Semana < 1 OR @Pla_Semana > 60 THROW 50120, N'La semana debe ir de 1 a 60.', 1;
    IF ISNULL(@Pla_Estado, N'') NOT IN (N'Pendiente', N'Impartido') SET @Pla_Estado = N'Pendiente';

    IF ISNULL(@Pla_Id, 0) > 0
    BEGIN
        DECLARE @Hor int = (SELECT Hor_Id FROM app.tbPlanClases WHERE Pla_Id = @Pla_Id AND Pla_EsEliminado = 0);
        IF @Hor IS NULL THROW 50120, N'Esa semana del plan ya no existe. Recargue la página.', 1;
        IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50120, N'Ese plan no es de sus clases.', 1;
        UPDATE app.tbPlanClases
        SET Pla_Semana = @Pla_Semana, Pla_Tema = @Pla_Tema, Pla_Objetivos = @Pla_Objetivos, Pla_Recursos = @Pla_Recursos,
            Pla_Estado = @Pla_Estado, Pla_UsuarioModifica = @Usuario, Pla_FechaModifica = GETDATE()
        WHERE Pla_Id = @Pla_Id;
        SELECT CAST(1 AS bit) AS Ok, @Pla_Id AS Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
        RETURN;
    END

    IF app.FN_Docente_Puede(@Hor_Id, @Emp_Id) = 0 THROW 50120, N'Ese grupo no es de sus clases.', 1;
    INSERT INTO app.tbPlanClases (Hor_Id, Pla_Semana, Pla_Tema, Pla_Objetivos, Pla_Recursos, Pla_Estado, Pla_UsuarioRegistra, Pla_FechaRegistra)
    VALUES ((SELECT MIN(z.Hor_Id) FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z), @Pla_Semana, @Pla_Tema, @Pla_Objetivos, @Pla_Recursos,
            @Pla_Estado, ISNULL(@Usuario, 0), GETDATE());
    SELECT CAST(1 AS bit) AS Ok, CAST(SCOPE_IDENTITY() AS int) AS Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

CREATE OR ALTER PROCEDURE app.PR_PlanClases_Quitar
    @Pla_Id  int,
    @Usuario int = NULL,
    @Emp_Id  int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hor int = (SELECT Hor_Id FROM app.tbPlanClases WHERE Pla_Id = @Pla_Id AND Pla_EsEliminado = 0);
    IF @Hor IS NULL THROW 50120, N'Esa semana del plan ya no existe. Recargue la página.', 1;
    IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50120, N'Ese plan no es de sus clases.', 1;
    UPDATE app.tbPlanClases SET Pla_EsEliminado = 1, Pla_UsuarioModifica = @Usuario, Pla_FechaModifica = GETDATE() WHERE Pla_Id = @Pla_Id;
    SELECT CAST(1 AS bit) AS Ok, @Pla_Id AS Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Calendario: días que se repiten ───────────── */

-- Crea un día y lo repite cada semana ('semana') o cada mes ('mes') hasta @RepiteHasta. Nacen borrador (o @Publicar).
CREATE OR ALTER PROCEDURE app.PR_tbEventosCalendario_GuardarSerie
    @Eve_Titulo      nvarchar(150),
    @Eve_Descripcion nvarchar(2000) = NULL,
    @Eve_Tipo        varchar(20),
    @Eve_Lugar       nvarchar(150)  = NULL,
    @Eve_TodoElDia   bit            = 1,
    @Eve_Inicio      datetime2(0),
    @Eve_Fin         datetime2(0),
    @Secciones       varchar(max)   = NULL,
    @Roles           varchar(max)   = NULL,
    @Empleados       varchar(max)   = NULL,
    @Alumnos         varchar(max)   = NULL,
    @Repite          varchar(10),
    @RepiteHasta     date,
    @Publicar        bit            = NULL,
    @Usuario         int            = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Eve_Titulo      = LTRIM(RTRIM(ISNULL(@Eve_Titulo, N'')));
    SET @Eve_Descripcion = NULLIF(LTRIM(RTRIM(@Eve_Descripcion)), N'');
    SET @Eve_Lugar       = NULLIF(LTRIM(RTRIM(@Eve_Lugar)), N'');
    SET @Secciones       = NULLIF(LTRIM(RTRIM(@Secciones)), '');
    SET @Roles           = NULLIF(LTRIM(RTRIM(@Roles)), '');
    SET @Empleados       = NULLIF(LTRIM(RTRIM(@Empleados)), '');
    SET @Alumnos         = NULLIF(LTRIM(RTRIM(@Alumnos)), '');

    IF @Eve_Tipo IN ('feriado','cierre')
    BEGIN
        SET @Eve_TodoElDia = 1;
        IF @Roles IS NOT NULL OR @Empleados IS NOT NULL OR @Alumnos IS NOT NULL
            THROW 50120, N'Un feriado o cierre es para todo el colegio o para secciones: quite los roles y las personas.', 1;
    END
    IF YEAR(@Eve_Inicio) NOT BETWEEN 2000 AND 2100 OR YEAR(@Eve_Fin) NOT BETWEEN 2000 AND 2100
        THROW 50120, N'Revise el año de las fechas.', 1;
    IF @Eve_TodoElDia = 1
    BEGIN
        SET @Eve_Inicio = CAST(CAST(@Eve_Inicio AS date) AS datetime2(0));
        SET @Eve_Fin    = DATEADD(SECOND, -1, DATEADD(DAY, 1, CAST(CAST(@Eve_Fin AS date) AS datetime2(0))));
    END
    IF @Eve_Titulo = N'' THROW 50120, N'Escriba un título.', 1;
    IF @Eve_Tipo NOT IN ('feriado','cierre','dia_especial','acto_civico','actividad','reunion_padres','cita','examen','otro')
        THROW 50120, N'Ese tipo de día no existe.', 1;
    IF @Eve_Fin < @Eve_Inicio THROW 50120, N'Un día del calendario no puede terminar antes de empezar.', 1;
    IF DATEADD(YEAR, 1, @Eve_Inicio) < @Eve_Fin THROW 50120, N'Un día del calendario no puede durar más de un año. Revise el año.', 1;
    IF ISNULL(@Repite, '') NOT IN ('semana', 'mes') THROW 50120, N'Elija si el día se repite cada semana o cada mes.', 1;
    IF @RepiteHasta IS NULL OR YEAR(@RepiteHasta) NOT BETWEEN 2000 AND 2100 THROW 50120, N'Indique hasta cuándo se repite.', 1;
    IF @RepiteHasta < CAST(CASE WHEN @Repite = 'semana' THEN DATEADD(WEEK, 1, @Eve_Inicio) ELSE DATEADD(MONTH, 1, @Eve_Inicio) END AS date)
        THROW 50120, N'La fecha final debe dejar al menos una repetición después del primer día.', 1;
    -- Cada repetición dura lo mismo que el primer día, que no puede ser más largo que el espacio entre repeticiones.
    IF @Repite = 'semana' AND @Eve_Fin >= DATEADD(WEEK, 1, @Eve_Inicio) THROW 50120, N'El día dura más que una semana: no puede repetirse cada semana.', 1;
    IF @Repite = 'mes' AND @Eve_Fin >= DATEADD(MONTH, 1, @Eve_Inicio) THROW 50120, N'El día dura más que un mes: no puede repetirse cada mes.', 1;

    -- Fechas de cada repetición (la primera es el día original).
    DECLARE @Fechas TABLE (N int PRIMARY KEY, Inicio datetime2(0), Fin datetime2(0));
    DECLARE @k int = 0, @ini datetime2(0), @dur int = DATEDIFF(SECOND, @Eve_Inicio, @Eve_Fin);
    WHILE 1 = 1
    BEGIN
        SET @ini = CASE WHEN @Repite = 'semana' THEN DATEADD(WEEK, @k, @Eve_Inicio) ELSE DATEADD(MONTH, @k, @Eve_Inicio) END;
        IF CAST(@ini AS date) > @RepiteHasta BREAK;
        IF @k >= 120 THROW 50120, N'Son demasiadas repeticiones (máximo 120 días). Acorte la fecha final.', 1;
        INSERT INTO @Fechas VALUES (@k, @ini, DATEADD(SECOND, @dur, @ini));
        SET @k += 1;
    END

    DECLARE @Token char(10) = LOWER(LEFT(REPLACE(CAST(NEWID() AS varchar(36)), '-', ''), 10));
    DECLARE @Ids TABLE (N int PRIMARY KEY, Eve_Id int);
    BEGIN TRANSACTION;

    -- Cada día con su fecha; el año lectivo sale de la fecha de inicio de cada uno.
    DECLARE @cn int, @ci datetime2(0), @cf datetime2(0), @cid int;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT N, Inicio, Fin FROM @Fechas ORDER BY N;
    OPEN c;
    FETCH NEXT FROM c INTO @cn, @ci, @cf;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        INSERT INTO app.tbEventosCalendario
            (Ani_Id, Eve_Titulo, Eve_Descripcion, Eve_Tipo, Eve_Lugar, Eve_TodoElDia, Eve_Inicio, Eve_Fin,
             Eve_EsPublicado, Eve_ClaveOrigen, Eve_UsuarioRegistra, Eve_FechaRegistra)
        VALUES
            ((SELECT Ani_Id FROM app.FN_AnioLectivoDeFecha(CAST(@ci AS date))), @Eve_Titulo, @Eve_Descripcion, @Eve_Tipo, @Eve_Lugar,
             @Eve_TodoElDia, @ci, @cf, ISNULL(@Publicar, 0), CONCAT('SERIE-', @Token, '-', @cn), @Usuario, GETDATE());
        SET @cid = CAST(SCOPE_IDENTITY() AS int);
        INSERT INTO @Ids VALUES (@cn, @cid);
        FETCH NEXT FROM c INTO @cn, @ci, @cf;
    END
    CLOSE c; DEALLOCATE c;

    -- "Para quién": el mismo para todas las repeticiones.
    DECLARE @A TABLE (Sea_Id int, Rol_Id int, Emp_Id int, Alu_Id int);
    INSERT INTO @A (Sea_Id) SELECT DISTINCT sa.Sea_Id FROM STRING_SPLIT(@Secciones, ',') v
        JOIN app.tbSeccionesAnio sa ON sa.Sea_Id = TRY_CAST(LTRIM(RTRIM(v.value)) AS int);
    INSERT INTO @A (Rol_Id) SELECT DISTINCT r.Rol_Id FROM STRING_SPLIT(@Roles, ',') v
        JOIN seguridad.tbRoles r ON r.Rol_Id = TRY_CAST(LTRIM(RTRIM(v.value)) AS int) AND r.Rol_EsEliminado = 0;
    INSERT INTO @A (Emp_Id) SELECT DISTINCT e.Emp_Id FROM STRING_SPLIT(@Empleados, ',') v
        JOIN app.tbEmpleados e ON e.Emp_Id = TRY_CAST(LTRIM(RTRIM(v.value)) AS int);
    INSERT INTO @A (Alu_Id) SELECT DISTINCT a.Alu_Id FROM STRING_SPLIT(@Alumnos, ',') v
        JOIN app.tbAlumnos a ON a.Alu_Id = TRY_CAST(LTRIM(RTRIM(v.value)) AS int);
    IF (@Secciones IS NOT NULL OR @Roles IS NOT NULL OR @Empleados IS NOT NULL OR @Alumnos IS NOT NULL)
       AND NOT EXISTS (SELECT 1 FROM @A)
        THROW 50120, N'Las secciones, roles o personas elegidos ya no existen. Elija de nuevo para quién es.', 1;

    INSERT INTO app.tbEventosCalendarioAudiencia (Eve_Id, Sea_Id, Rol_Id, Emp_Id, Alu_Id)
    SELECT i.Eve_Id, a.Sea_Id, a.Rol_Id, a.Emp_Id, a.Alu_Id FROM @Ids i CROSS JOIN @A a;
    COMMIT TRANSACTION;

    SELECT CAST(1 AS bit) AS Ok, (SELECT COUNT(*) FROM @Ids) AS Creados,
           (SELECT Eve_Id FROM @Ids WHERE N = 0) AS Primero, @Token AS Serie
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- ¿El día es parte de una serie? { EnSerie, Total, Desde, Hasta, Publicados, Posicion }
CREATE OR ALTER PROCEDURE app.PR_tbEventosCalendario_SerieInfo
    @Eve_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Clave varchar(60) = (SELECT Eve_ClaveOrigen FROM app.tbEventosCalendario WHERE Eve_Id = @Eve_Id AND Eve_EsEliminado = 0);
    IF @Clave IS NULL OR @Clave NOT LIKE 'SERIE-__________-%'
    BEGIN
        SELECT CAST(0 AS bit) AS EnSerie FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
        RETURN;
    END
    DECLARE @Pref varchar(20) = LEFT(@Clave, 17);   -- 'SERIE-' + 10 + '-'
    DECLARE @Mio datetime2(0) = (SELECT Eve_Inicio FROM app.tbEventosCalendario WHERE Eve_Id = @Eve_Id);
    SELECT CAST(1 AS bit) AS EnSerie, COUNT(*) AS Total,
           CONVERT(char(10), MIN(Eve_Inicio), 23) AS Desde, CONVERT(char(10), MAX(Eve_Inicio), 23) AS Hasta,
           SUM(CASE WHEN Eve_EsPublicado = 1 THEN 1 ELSE 0 END) AS Publicados,
           SUM(CASE WHEN Eve_Inicio < @Mio THEN 1 ELSE 0 END) + 1 AS Posicion
    FROM app.tbEventosCalendario
    WHERE Eve_ClaveOrigen LIKE @Pref + '%' AND Eve_EsEliminado = 0
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- Publica (o vuelve borrador) toda la serie del día, o solo desde ese día en adelante.
CREATE OR ALTER PROCEDURE app.PR_tbEventosCalendario_PublicarSerie
    @Eve_Id    int,
    @Publicar  bit,
    @DesdeEste bit = 0,
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Clave varchar(60), @Ini datetime2(0);
    SELECT @Clave = Eve_ClaveOrigen, @Ini = Eve_Inicio FROM app.tbEventosCalendario WHERE Eve_Id = @Eve_Id AND Eve_EsEliminado = 0;
    IF @Clave IS NULL OR @Clave NOT LIKE 'SERIE-__________-%' THROW 50120, N'Ese día no es parte de una serie.', 1;
    UPDATE app.tbEventosCalendario
    SET Eve_EsPublicado = @Publicar, Eve_UsuarioModifica = @Usuario, Eve_FechaModifica = GETDATE()
    WHERE Eve_ClaveOrigen LIKE LEFT(@Clave, 17) + '%' AND Eve_EsEliminado = 0 AND (ISNULL(@DesdeEste, 0) = 0 OR Eve_Inicio >= @Ini);
    SELECT CAST(1 AS bit) AS Ok, @@ROWCOUNT AS Cambiados, @Publicar AS Publicado FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- Quita toda la serie del día, o solo desde ese día en adelante. Devuelve el mes del día para volver a él.
CREATE OR ALTER PROCEDURE app.PR_tbEventosCalendario_EliminarSerie
    @Eve_Id    int,
    @DesdeEste bit = 0,
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Clave varchar(60), @Ini datetime2(0);
    SELECT @Clave = Eve_ClaveOrigen, @Ini = Eve_Inicio FROM app.tbEventosCalendario WHERE Eve_Id = @Eve_Id AND Eve_EsEliminado = 0;
    IF @Clave IS NULL OR @Clave NOT LIKE 'SERIE-__________-%' THROW 50120, N'Ese día no es parte de una serie.', 1;
    UPDATE app.tbEventosCalendario
    SET Eve_EsEliminado = 1, Eve_UsuarioModifica = @Usuario, Eve_FechaModifica = GETDATE()
    WHERE Eve_ClaveOrigen LIKE LEFT(@Clave, 17) + '%' AND Eve_EsEliminado = 0 AND (ISNULL(@DesdeEste, 0) = 0 OR Eve_Inicio >= @Ini);
    SELECT CAST(1 AS bit) AS Ok, @@ROWCOUNT AS Quitados, CONVERT(char(7), @Ini, 126) AS Mes FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Permiso nuevo ───────────── */

IF NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Ver todos los planes de clases')
    INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
    VALUES (N'Ver todos los planes de clases', 1, 0, 'Academico');
GO

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT 1, p.Pan_Id FROM seguridad.tbPantallas p
WHERE p.Pan_Descripcion = N'Ver todos los planes de clases'
  AND NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = 1 AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 120 completado.';
GO
