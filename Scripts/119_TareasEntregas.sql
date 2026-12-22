/* =============================================================================
   119 · Tareas y entregas del docente (espejo de RosarioSIS "Assignments / Mass Create" y de
         Skuul "Gradebook")

   - Un "grupo" es una materia de una sección, de un docente, en un semestre y año (puede tener varias
     filas de horario, una por día/hora). La tarea sigue guardándose con un Hor_Id (el menor del grupo);
     al listar se juntan las tareas de todas las filas del grupo.
   - Crear la misma tarea en varios grupos a la vez (PR_Tareas_Crear recibe una lista de Hor_Id).
   - Entregas por alumno: estado Entregada / Tarde / Sin entregar (Tarde = fecha de entrega después de
     la fecha límite), fecha, nota y observación; se guardan todas juntas (PR_Tareas_GuardarEntregas).
   - Tareas vencidas con entregas pendientes: bandera Vencida en el panel.
   - Alcance: el docente solo toca los grupos donde él es el empleado del horario (@Emp_Id lo fija la API;
     NULL = todo, para quien ve todas las tareas). Todo se valida aquí otra vez.
   - Los adjuntos de la tarea usan app.tbAdjuntos (entidad 'Tarea', script 110).
   Respuestas en JSON (FOR JSON). Errores de validación: THROW 50119.
   Permiso nuevo "Ver todas las tareas" (admin; se puede dar a otros roles desde la matriz). Idempotente.
   ============================================================================= */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ───────────── Funciones ───────────── */

-- Grupos (materia + sección + docente + semestre + año). Hor_Id = el menor del grupo.
CREATE OR ALTER FUNCTION app.FN_Docente_Grupos (@Emp_Id int, @Anio int)
RETURNS TABLE
AS
RETURN
    SELECT MIN(h.Hor_Id) AS Hor_Id, h.Hor_Año AS Anio, h.Sem_Id, h.Sec_Id, h.Mat_Id, h.Cur_Id, h.Cun_Id, h.Emp_Id
    FROM app.tbHorarios h
    WHERE ISNULL(h.Hor_EsEliminado, 0) = 0
      AND (@Emp_Id IS NULL OR h.Emp_Id = @Emp_Id)
      AND (@Anio IS NULL OR h.Hor_Año = @Anio)
    GROUP BY h.Hor_Año, h.Sem_Id, h.Sec_Id, h.Mat_Id, h.Cur_Id, h.Cun_Id, h.Emp_Id;
GO

-- Todas las filas de horario de un grupo (a partir de cualquiera de ellas).
CREATE OR ALTER FUNCTION app.FN_Docente_HorariosDelGrupo (@Hor_Id int)
RETURNS TABLE
AS
RETURN
    SELECT x.Hor_Id
    FROM app.tbHorarios b
    JOIN app.tbHorarios x ON x.Hor_Año = b.Hor_Año AND x.Sem_Id = b.Sem_Id AND x.Sec_Id = b.Sec_Id AND x.Mat_Id = b.Mat_Id
                         AND x.Cur_Id = b.Cur_Id AND x.Cun_Id = b.Cun_Id AND x.Emp_Id = b.Emp_Id
                         AND ISNULL(x.Hor_EsEliminado, 0) = 0
    WHERE b.Hor_Id = @Hor_Id;
GO

-- ¿Ese horario es del docente? (@Emp_Id NULL = sin límite). -1 nunca coincide.
CREATE OR ALTER FUNCTION app.FN_Docente_Puede (@Hor_Id int, @Emp_Id int)
RETURNS bit
AS
BEGIN
    RETURN CASE WHEN EXISTS (SELECT 1 FROM app.tbHorarios h
                             WHERE h.Hor_Id = @Hor_Id AND ISNULL(h.Hor_EsEliminado, 0) = 0
                               AND (@Emp_Id IS NULL OR h.Emp_Id = @Emp_Id)) THEN 1 ELSE 0 END;
END
GO

-- Estado de una entrega frente a la fecha límite.
CREATE OR ALTER FUNCTION app.FN_Entrega_Estado (@Entregado bit, @FechaEntrega datetime, @Limite date)
RETURNS varchar(10)
AS
BEGIN
    RETURN CASE WHEN ISNULL(@Entregado, 0) = 0 THEN 'sin'
                WHEN CAST(@FechaEntrega AS date) > @Limite THEN 'tarde'
                ELSE 'entregada' END;
END
GO

/* ───────────── Grupos del docente ───────────── */

-- { Anio, Anios: [{Anio}], Grupos: [{Hor_Id, Anio, Materia, Grado, Seccion, Curso, Docente, Emp_Id, Alumnos}] }
CREATE OR ALTER PROCEDURE app.PR_Docente_Grupos
    @Emp_Id int = NULL,
    @Anio   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Anio IS NULL
    BEGIN
        DECLARE @Actual int = app.FN_Temario_AnioActual();
        SELECT @Anio = MAX(h.Hor_Año) FROM app.tbHorarios h
        WHERE ISNULL(h.Hor_EsEliminado, 0) = 0 AND (@Emp_Id IS NULL OR h.Emp_Id = @Emp_Id) AND h.Hor_Año <= @Actual;
        IF @Anio IS NULL SET @Anio = @Actual;
    END

    SELECT @Anio AS Anio,
        (SELECT DISTINCT h.Hor_Año AS Anio FROM app.tbHorarios h
         WHERE ISNULL(h.Hor_EsEliminado, 0) = 0 AND (@Emp_Id IS NULL OR h.Emp_Id = @Emp_Id)
         ORDER BY h.Hor_Año DESC FOR JSON PATH) AS Anios,
        (SELECT g.Hor_Id, g.Anio, g.Emp_Id,
                LTRIM(RTRIM(m.Mat_Nombre)) AS Materia, LTRIM(RTRIM(cn.Cun_Descripcion)) AS Grado,
                LTRIM(RTRIM(s.Sec_Descripcion)) AS Seccion, LTRIM(RTRIM(c.Cur_Nombre)) AS Curso,
                app.FN_Sustitucion_Nombre(g.Emp_Id) AS Docente,
                (SELECT COUNT(*) FROM app.FN_Evaluacion_Alumnos(g.Anio, g.Sec_Id, g.Cur_Id, g.Cun_Id)) AS Alumnos
         FROM app.FN_Docente_Grupos(@Emp_Id, @Anio) g
         LEFT JOIN app.tbMaterias m ON m.Mat_Id = g.Mat_Id
         LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = g.Cun_Id
         LEFT JOIN app.tbSecciones s ON s.Sec_Id = g.Sec_Id
         LEFT JOIN app.tbCursos c ON c.Cur_Id = g.Cur_Id
         ORDER BY cn.Cun_Id, s.Sec_Descripcion, m.Mat_Nombre
         FOR JSON PATH) AS Grupos
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Panel de tareas ───────────── */

-- { Hoy, Resumen: {Activas, Vencidas, Proximas}, Tareas: [...] } de los grupos del docente en el año.
CREATE OR ALTER PROCEDURE app.PR_Tareas_Panel
    @Emp_Id int = NULL,
    @Anio   int = NULL,
    @Hor_Id int = NULL       -- limita a un grupo (cualquiera de sus filas de horario)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    IF @Anio IS NULL SET @Anio = app.FN_Temario_AnioActual();

    DECLARE @T TABLE (
        Tar_Id int PRIMARY KEY, Hor_Id int, Grupo_HorId int, Tar_Titulo nvarchar(200), Tar_Descripcion nvarchar(max),
        Tar_FechaEntrega date, Tar_Punteo decimal(5,2), Tar_Estado nvarchar(20),
        Materia nvarchar(150), Grado nvarchar(100), Seccion nvarchar(50), Docente nvarchar(200), Emp_Id int,
        Alumnos int, Entregadas int, Tarde int, Sin int, Calificadas int, Adjuntos int, Vencida bit);

    INSERT INTO @T
    SELECT t.Tar_Id, t.Hor_Id, g.Hor_Id, t.Tar_Titulo, t.Tar_Descripcion, t.Tar_FechaEntrega, t.Tar_Punteo, t.Tar_Estado,
           LTRIM(RTRIM(m.Mat_Nombre)), LTRIM(RTRIM(cn.Cun_Descripcion)), LTRIM(RTRIM(s.Sec_Descripcion)),
           app.FN_Sustitucion_Nombre(g.Emp_Id), g.Emp_Id,
           ISNULL(x.Alumnos, 0), ISNULL(x.Entregadas, 0), ISNULL(x.Tarde, 0), ISNULL(x.Sin, 0), ISNULL(x.Calificadas, 0),
           (SELECT COUNT(*) FROM app.tbAdjuntos a WHERE a.Adj_Entidad = 'Tarea' AND a.Adj_EntidadId = t.Tar_Id AND a.Adj_EsActivo = 1),
           CAST(CASE WHEN t.Tar_Estado = 'Activa' AND t.Tar_FechaEntrega < @Hoy AND ISNULL(x.Sin, 0) > 0 THEN 1 ELSE 0 END AS bit)
    FROM app.tbTareas t
    JOIN app.tbHorarios th ON th.Hor_Id = t.Hor_Id
    JOIN app.FN_Docente_Grupos(@Emp_Id, @Anio) g
         ON g.Anio = th.Hor_Año AND g.Sem_Id = th.Sem_Id AND g.Sec_Id = th.Sec_Id AND g.Mat_Id = th.Mat_Id
        AND g.Cur_Id = th.Cur_Id AND g.Cun_Id = th.Cun_Id AND g.Emp_Id = th.Emp_Id
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = g.Mat_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = g.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = g.Sec_Id
    OUTER APPLY (
        SELECT COUNT(*) AS Alumnos,
               SUM(CASE WHEN k.Est = 'entregada' THEN 1 ELSE 0 END) AS Entregadas,
               SUM(CASE WHEN k.Est = 'tarde' THEN 1 ELSE 0 END) AS Tarde,
               SUM(CASE WHEN k.Est = 'sin' THEN 1 ELSE 0 END) AS Sin,
               SUM(k.Cal) AS Calificadas
        FROM (SELECT app.FN_Entrega_Estado(e.Ent_Entregado, e.Ent_FechaEntrega, t.Tar_FechaEntrega) AS Est,
                     CASE WHEN e.Ent_Nota IS NOT NULL THEN 1 ELSE 0 END AS Cal
              FROM app.FN_Evaluacion_Alumnos(g.Anio, g.Sec_Id, g.Cur_Id, g.Cun_Id) a
              LEFT JOIN app.tbEntregasTarea e ON e.Tar_Id = t.Tar_Id AND e.Alu_Id = a.Alu_Id AND e.Ent_EsEliminado = 0) k
    ) x
    WHERE t.Tar_EsEliminado = 0
      AND (@Hor_Id IS NULL OR EXISTS (SELECT 1 FROM app.FN_Docente_HorariosDelGrupo(@Hor_Id) z WHERE z.Hor_Id = t.Hor_Id));

    SELECT @Hoy AS Hoy,
        JSON_QUERY((SELECT SUM(CASE WHEN Tar_Estado = 'Activa' THEN 1 ELSE 0 END) AS Activas,
                SUM(CASE WHEN Vencida = 1 THEN 1 ELSE 0 END) AS Vencidas,
                SUM(CASE WHEN Tar_Estado = 'Activa' AND Tar_FechaEntrega BETWEEN @Hoy AND DATEADD(DAY, 7, @Hoy) THEN 1 ELSE 0 END) AS Proximas
         FROM @T FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)) AS Resumen,
        (SELECT * FROM @T ORDER BY Vencida DESC, Tar_FechaEntrega DESC, Tar_Id DESC FOR JSON PATH) AS Tareas
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Crear (en varios grupos) / editar / quitar ───────────── */

-- @Hor_Ids = "12,45,78" (un Hor_Id por grupo). Crea la misma tarea en cada grupo: todo o nada.
CREATE OR ALTER PROCEDURE app.PR_Tareas_Crear
    @Hor_Ids         varchar(max),
    @Tar_Titulo      nvarchar(200),
    @Tar_Descripcion nvarchar(max) = NULL,
    @Tar_FechaEntrega date,
    @Tar_Punteo      decimal(5,2) = 100,
    @Usuario         int,
    @Emp_Id          int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Tar_Titulo = LTRIM(RTRIM(ISNULL(@Tar_Titulo, N'')));
    SET @Tar_Descripcion = NULLIF(LTRIM(RTRIM(@Tar_Descripcion)), N'');
    IF @Tar_Titulo = N'' THROW 50119, N'Escriba el título de la tarea.', 1;
    IF LEN(@Tar_Titulo) > 200 THROW 50119, N'El título admite hasta 200 caracteres.', 1;
    IF @Tar_FechaEntrega IS NULL OR YEAR(@Tar_FechaEntrega) NOT BETWEEN 2000 AND 2100 THROW 50119, N'Indique la fecha de entrega.', 1;
    IF @Tar_Punteo IS NULL OR @Tar_Punteo <= 0 OR @Tar_Punteo > 1000 THROW 50119, N'El punteo máximo debe ser mayor que 0 y hasta 1000.', 1;

    DECLARE @H TABLE (Hor_Id int PRIMARY KEY);
    INSERT INTO @H SELECT DISTINCT TRY_CAST(LTRIM(RTRIM(value)) AS int) FROM STRING_SPLIT(@Hor_Ids, ',')
    WHERE TRY_CAST(LTRIM(RTRIM(value)) AS int) IS NOT NULL;
    IF NOT EXISTS (SELECT 1 FROM @H) THROW 50119, N'Elija al menos un grupo.', 1;
    IF (SELECT COUNT(*) FROM @H) > 200 THROW 50119, N'Elija hasta 200 grupos a la vez.', 1;
    IF EXISTS (SELECT 1 FROM @H h WHERE app.FN_Docente_Puede(h.Hor_Id, @Emp_Id) = 0)
        THROW 50119, N'Uno de los grupos no es de sus clases.', 1;

    -- Un solo Hor_Id por grupo (si llegaron dos filas del mismo grupo se queda la menor).
    DECLARE @G TABLE (Hor_Id int PRIMARY KEY);
    INSERT INTO @G SELECT MIN(g.Hor_Id) FROM @H h
        CROSS APPLY (SELECT MIN(z.Hor_Id) AS Hor_Id FROM app.FN_Docente_HorariosDelGrupo(h.Hor_Id) z) g
        GROUP BY g.Hor_Id;

    DECLARE @N TABLE (Tar_Id int, Hor_Id int);
    BEGIN TRANSACTION;
    INSERT INTO app.tbTareas (Hor_Id, Tar_Titulo, Tar_Descripcion, Tar_FechaEntrega, Tar_Punteo, Tar_UsuarioRegistra, Tar_FechaRegistra)
    OUTPUT inserted.Tar_Id, inserted.Hor_Id INTO @N
    SELECT g.Hor_Id, @Tar_Titulo, @Tar_Descripcion, @Tar_FechaEntrega, @Tar_Punteo, @Usuario, GETDATE() FROM @G g;
    COMMIT TRANSACTION;

    SELECT CAST(1 AS bit) AS Ok, (SELECT COUNT(*) FROM @N) AS Creadas,
           (SELECT Tar_Id, Hor_Id FROM @N ORDER BY Tar_Id FOR JSON PATH) AS Tareas
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Tareas_Editar
    @Tar_Id          int,
    @Tar_Titulo      nvarchar(200),
    @Tar_Descripcion nvarchar(max) = NULL,
    @Tar_FechaEntrega date,
    @Tar_Punteo      decimal(5,2),
    @Tar_Estado      nvarchar(20) = 'Activa',
    @Usuario         int,
    @Emp_Id          int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Hor int = (SELECT Hor_Id FROM app.tbTareas WHERE Tar_Id = @Tar_Id AND Tar_EsEliminado = 0);
    IF @Hor IS NULL THROW 50119, N'La tarea ya no existe. Recargue la página.', 1;
    IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50119, N'Esa tarea no es de sus clases.', 1;
    SET @Tar_Titulo = LTRIM(RTRIM(ISNULL(@Tar_Titulo, N'')));
    SET @Tar_Descripcion = NULLIF(LTRIM(RTRIM(@Tar_Descripcion)), N'');
    IF @Tar_Titulo = N'' THROW 50119, N'Escriba el título de la tarea.', 1;
    IF LEN(@Tar_Titulo) > 200 THROW 50119, N'El título admite hasta 200 caracteres.', 1;
    IF @Tar_FechaEntrega IS NULL OR YEAR(@Tar_FechaEntrega) NOT BETWEEN 2000 AND 2100 THROW 50119, N'Indique la fecha de entrega.', 1;
    IF @Tar_Punteo IS NULL OR @Tar_Punteo <= 0 OR @Tar_Punteo > 1000 THROW 50119, N'El punteo máximo debe ser mayor que 0 y hasta 1000.', 1;
    IF ISNULL(@Tar_Estado, N'') NOT IN (N'Activa', N'Cerrada') SET @Tar_Estado = N'Activa';
    IF EXISTS (SELECT 1 FROM app.tbEntregasTarea WHERE Tar_Id = @Tar_Id AND Ent_EsEliminado = 0 AND Ent_Nota > @Tar_Punteo)
        THROW 50119, N'Hay notas más altas que el nuevo punteo máximo. Corrija esas notas primero.', 1;

    UPDATE app.tbTareas
    SET Tar_Titulo = @Tar_Titulo, Tar_Descripcion = @Tar_Descripcion, Tar_FechaEntrega = @Tar_FechaEntrega,
        Tar_Punteo = @Tar_Punteo, Tar_Estado = @Tar_Estado, Tar_UsuarioModifica = @Usuario, Tar_FechaModifica = GETDATE()
    WHERE Tar_Id = @Tar_Id;
    SELECT CAST(1 AS bit) AS Ok, @Tar_Id AS Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Tareas_Quitar
    @Tar_Id  int,
    @Usuario int,
    @Emp_Id  int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hor int = (SELECT Hor_Id FROM app.tbTareas WHERE Tar_Id = @Tar_Id AND Tar_EsEliminado = 0);
    IF @Hor IS NULL THROW 50119, N'La tarea ya no existe. Recargue la página.', 1;
    IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50119, N'Esa tarea no es de sus clases.', 1;
    UPDATE app.tbTareas SET Tar_EsEliminado = 1, Tar_UsuarioModifica = @Usuario, Tar_FechaModifica = GETDATE() WHERE Tar_Id = @Tar_Id;
    SELECT CAST(1 AS bit) AS Ok, @Tar_Id AS Id FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- ¿La tarea es de ese docente? (la usa el ADM para decidir quién ve y sube adjuntos)
CREATE OR ALTER PROCEDURE app.PR_Tareas_Pertenece
    @Tar_Id int,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbTareas t
                                  WHERE t.Tar_Id = @Tar_Id AND t.Tar_EsEliminado = 0 AND app.FN_Docente_Puede(t.Hor_Id, @Emp_Id) = 1)
                     THEN 1 ELSE 0 END AS bit) AS Ok
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Entregas por alumno ───────────── */

-- { Tarea: {...}, Alumnos: [{Alu_Id, Nombre, Ent_Id, Estado, Fecha, Nota, Observacion}] }
CREATE OR ALTER PROCEDURE app.PR_Tareas_Entregas
    @Tar_Id int,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hor int, @Limite date;
    SELECT @Hor = Hor_Id, @Limite = Tar_FechaEntrega FROM app.tbTareas WHERE Tar_Id = @Tar_Id AND Tar_EsEliminado = 0;
    IF @Hor IS NULL THROW 50119, N'La tarea ya no existe. Recargue la página.', 1;
    IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50119, N'Esa tarea no es de sus clases.', 1;

    DECLARE @Anio int, @Sec int, @Cur int, @Cun int, @Mat int, @EmpH int;
    SELECT @Anio = Hor_Año, @Sec = Sec_Id, @Cur = Cur_Id, @Cun = Cun_Id, @Mat = Mat_Id, @EmpH = Emp_Id FROM app.tbHorarios WHERE Hor_Id = @Hor;

    SELECT
        JSON_QUERY((SELECT t.Tar_Id, t.Tar_Titulo, t.Tar_FechaEntrega, t.Tar_Punteo, t.Tar_Estado,
                LTRIM(RTRIM(m.Mat_Nombre)) AS Materia, LTRIM(RTRIM(cn.Cun_Descripcion)) AS Grado, LTRIM(RTRIM(s.Sec_Descripcion)) AS Seccion,
                @Anio AS Anio, @Mat AS Mat_Id,
                (SELECT MIN(z.Hor_Id) FROM app.FN_Docente_HorariosDelGrupo(@Hor) z) AS Grupo_HorId,
                CAST(CASE WHEN t.Tar_FechaEntrega < CAST(app.FN_AhoraHonduras() AS date) THEN 1 ELSE 0 END AS bit) AS YaVencio
         FROM app.tbTareas t
         LEFT JOIN app.tbMaterias m ON m.Mat_Id = @Mat
         LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = @Cun
         LEFT JOIN app.tbSecciones s ON s.Sec_Id = @Sec
         WHERE t.Tar_Id = @Tar_Id
         FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)) AS Tarea,
        (SELECT a.Alu_Id, a.Nombre, e.Ent_Id,
                app.FN_Entrega_Estado(e.Ent_Entregado, e.Ent_FechaEntrega, @Limite) AS Estado,
                CONVERT(char(10), e.Ent_FechaEntrega, 23) AS Fecha,
                e.Ent_Nota AS Nota, e.Ent_Observacion AS Observacion
         FROM app.FN_Evaluacion_Alumnos(@Anio, @Sec, @Cur, @Cun) a
         LEFT JOIN app.tbEntregasTarea e ON e.Tar_Id = @Tar_Id AND e.Alu_Id = a.Alu_Id AND e.Ent_EsEliminado = 0
         ORDER BY a.Apellido, a.PrimerNombre
         FOR JSON PATH) AS Alumnos
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

-- @Items = JSON [{Alu_Id, Estado: entregada|tarde|sin, Fecha: "yyyy-MM-dd"|null, Nota: n|null, Obs: texto|null}]
-- Guarda todas las filas o ninguna. "Tarde" sin fecha = un día después del límite; "Entregada" sin fecha = el día límite.
CREATE OR ALTER PROCEDURE app.PR_Tareas_GuardarEntregas
    @Tar_Id  int,
    @Items   nvarchar(max),
    @Usuario int,
    @Emp_Id  int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Hor int, @Limite date, @Punteo decimal(5,2);
    SELECT @Hor = Hor_Id, @Limite = Tar_FechaEntrega, @Punteo = Tar_Punteo FROM app.tbTareas WHERE Tar_Id = @Tar_Id AND Tar_EsEliminado = 0;
    IF @Hor IS NULL THROW 50119, N'La tarea ya no existe. Recargue la página.', 1;
    IF app.FN_Docente_Puede(@Hor, @Emp_Id) = 0 THROW 50119, N'Esa tarea no es de sus clases.', 1;
    IF @Items IS NULL OR ISJSON(@Items) = 0 THROW 50119, N'Los datos enviados no son válidos.', 1;

    DECLARE @Anio int, @Sec int, @Cur int, @Cun int;
    SELECT @Anio = Hor_Año, @Sec = Sec_Id, @Cur = Cur_Id, @Cun = Cun_Id FROM app.tbHorarios WHERE Hor_Id = @Hor;

    DECLARE @I TABLE (Alu_Id int PRIMARY KEY, Estado varchar(10), Fecha date, Nota decimal(5,2), Obs nvarchar(500));
    BEGIN TRY
        INSERT INTO @I
        SELECT Alu_Id, LOWER(LTRIM(RTRIM(Estado))), Fecha, Nota, NULLIF(LTRIM(RTRIM(Obs)), N'')
        FROM OPENJSON(@Items) WITH (Alu_Id int '$.Alu_Id', Estado varchar(10) '$.Estado', Fecha date '$.Fecha', Nota decimal(5,2) '$.Nota', Obs nvarchar(500) '$.Obs');
    END TRY
    BEGIN CATCH
        THROW 50119, N'Revise las fechas y las notas: alguna no es válida.', 1;
    END CATCH
    IF NOT EXISTS (SELECT 1 FROM @I) THROW 50119, N'No hay cambios para guardar.', 1;
    IF EXISTS (SELECT 1 FROM @I WHERE Estado NOT IN ('entregada', 'tarde', 'sin') OR Estado IS NULL)
        THROW 50119, N'Hay un estado de entrega que no existe.', 1;
    IF EXISTS (SELECT 1 FROM @I WHERE Nota IS NOT NULL AND (Nota < 0 OR Nota > @Punteo))
        THROW 50119, N'Una nota está fuera del rango: debe ir de 0 al punteo máximo de la tarea.', 1;
    IF EXISTS (SELECT 1 FROM @I WHERE Fecha IS NOT NULL AND YEAR(Fecha) NOT BETWEEN 2000 AND 2100)
        THROW 50119, N'Revise el año de una fecha de entrega.', 1;
    IF EXISTS (SELECT 1 FROM @I i WHERE NOT EXISTS (SELECT 1 FROM app.FN_Evaluacion_Alumnos(@Anio, @Sec, @Cur, @Cun) a WHERE a.Alu_Id = i.Alu_Id))
        THROW 50119, N'Hay un alumno que no es de esta sección.', 1;

    UPDATE @I SET Fecha = CASE Estado
            WHEN 'sin' THEN NULL
            WHEN 'tarde' THEN CASE WHEN Fecha > @Limite THEN Fecha ELSE DATEADD(DAY, 1, @Limite) END
            ELSE ISNULL(Fecha, @Limite) END;

    BEGIN TRANSACTION;
    UPDATE e
    SET Ent_Entregado = CASE WHEN i.Estado = 'sin' THEN 0 ELSE 1 END,
        Ent_FechaEntrega = CAST(i.Fecha AS datetime), Ent_Nota = i.Nota, Ent_Observacion = i.Obs,
        Ent_UsuarioModifica = @Usuario, Ent_FechaModifica = GETDATE()
    FROM app.tbEntregasTarea e JOIN @I i ON i.Alu_Id = e.Alu_Id
    WHERE e.Tar_Id = @Tar_Id AND e.Ent_EsEliminado = 0;

    INSERT INTO app.tbEntregasTarea (Tar_Id, Alu_Id, Ent_Entregado, Ent_FechaEntrega, Ent_Nota, Ent_Observacion, Ent_UsuarioRegistra, Ent_FechaRegistra)
    SELECT @Tar_Id, i.Alu_Id, CASE WHEN i.Estado = 'sin' THEN 0 ELSE 1 END, CAST(i.Fecha AS datetime), i.Nota, i.Obs, @Usuario, GETDATE()
    FROM @I i
    WHERE NOT EXISTS (SELECT 1 FROM app.tbEntregasTarea e WHERE e.Tar_Id = @Tar_Id AND e.Alu_Id = i.Alu_Id AND e.Ent_EsEliminado = 0);
    COMMIT TRANSACTION;

    SELECT CAST(1 AS bit) AS Ok, (SELECT COUNT(*) FROM @I) AS Guardadas FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

/* ───────────── Permiso nuevo ───────────── */

IF NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Ver todas las tareas')
    INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
    VALUES (N'Ver todas las tareas', 1, 0, 'Academico');
GO

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
CROSS JOIN (VALUES (1)) r(Rol_Id)
WHERE p.Pan_Descripcion = N'Ver todas las tareas'
  AND NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = r.Rol_Id AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 119 completado.';
GO
