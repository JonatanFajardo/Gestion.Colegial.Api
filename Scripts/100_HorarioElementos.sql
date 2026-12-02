/* =============================================================================
   100 · Elementos fijos del horario  (espejo de Skuul: custom_timetable_items)

   - Un elemento fijo es algo que el horario tiene y que no es una clase: recreo, almuerzo,
     formación, acto cívico. Tiene nombre, tipo, días de la semana, hora de inicio y fin, color e
     ícono, y se define por año lectivo.
   - A quién aplica: todo el colegio · un nivel · una sección del año lectivo. Opcional: un turno
     (modalidad) cuando aplica a todo el colegio o a un nivel (la sección ya trae el suyo).
   - Se pinta en "Consultar horarios", en la impresión y en el portal de padres, como bloque
     distinto de las clases.
   - Choque: una clase no puede quedar encima de un elemento fijo de su sección (en Skuul una
     celda del horario tiene una clase o un elemento, nunca las dos). PR_tbHorarios_Insert y
     PR_tbHorarios_Update lo rechazan (devuelven CodeResult 0, como ante cualquier otro error) y
     PR_tbHorarioElementos_Choque da el mensaje para que el ADM lo muestre antes de guardar.
   - Horas: el elemento guarda la hora real (24 h). Las clases guardan ids de app.tbHoras;
     FN_Sustitucion_Horas (script 073) los pasa a minutos del día.
   - Portal de padres: PR_Portal_Horario = clases de la sección del hijo (año y semestre vigentes)
     más los elementos que le aplican; solo para el encargado ligado al alumno.
   - Prefijo: Hel_ (horario elemento).

   Solo agrega objetos nuevos y cambia PR_tbHorarios_Insert / PR_tbHorarios_Update (misma firma y
   mismo resultado; agregan el rechazo por choque). Se puede ejecutar varias veces.
   Crear SIEMPRE con QUOTED_IDENTIFIER ON.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Tabla */
IF OBJECT_ID('app.tbHorarioElementos') IS NULL
BEGIN
    CREATE TABLE app.tbHorarioElementos
    (
        Hel_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbHorarioElementos PRIMARY KEY,
        Ani_Id              int           NOT NULL CONSTRAINT FK_tbHorarioElementos_tbAnioLectivo REFERENCES app.tbAnioLectivo (Ani_Id),
        Hel_Nombre          nvarchar(80)  NOT NULL,
        Hel_Tipo            varchar(15)   NOT NULL,
        Hel_Dias            varchar(13)   NOT NULL,
        Hel_HoraInicio      time(0)       NOT NULL,
        Hel_HoraFin         time(0)       NOT NULL,
        Hel_Alcance         varchar(10)   NOT NULL,
        Niv_Id              int           NULL CONSTRAINT FK_tbHorarioElementos_tbNiveles REFERENCES app.tbNivelesEducativos (Niv_Id),
        Sea_Id              int           NULL CONSTRAINT FK_tbHorarioElementos_tbSeccionesAnio REFERENCES app.tbSeccionesAnio (Sea_Id),
        Mda_Id              int           NULL CONSTRAINT FK_tbHorarioElementos_tbModalidades REFERENCES app.tbModalidades (Mda_Id),
        Hel_Color           varchar(12)   NOT NULL CONSTRAINT DF_tbHorarioElementos_Color DEFAULT ('info'),
        Hel_Icono           varchar(30)   NOT NULL CONSTRAINT DF_tbHorarioElementos_Icono DEFAULT ('bi-cup-hot'),
        Hel_Activo          bit           NOT NULL CONSTRAINT DF_tbHorarioElementos_Activo DEFAULT (1),
        Hel_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbHorarioElementos_EsEliminado DEFAULT (0),
        Hel_UsuarioRegistra int           NULL,
        Hel_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbHorarioElementos_FechaRegistra DEFAULT (SYSDATETIME()),
        Hel_UsuarioModifica int           NULL,
        Hel_FechaModifica   datetime2(0)  NULL,
        Hel_MinInicio AS (DATEDIFF(MINUTE, CAST('00:00' AS time(0)), Hel_HoraInicio)),
        Hel_MinFin    AS (DATEDIFF(MINUTE, CAST('00:00' AS time(0)), Hel_HoraFin)),
        CONSTRAINT CK_tbHorarioElementos_Horas   CHECK (Hel_HoraFin > Hel_HoraInicio),
        CONSTRAINT CK_tbHorarioElementos_Tipo    CHECK (Hel_Tipo IN ('recreo','almuerzo','formacion','acto','otro')),
        CONSTRAINT CK_tbHorarioElementos_Alcance CHECK (Hel_Alcance IN ('colegio','nivel','seccion')),
        CONSTRAINT CK_tbHorarioElementos_Destino CHECK (
              (Hel_Alcance = 'colegio' AND Niv_Id IS NULL AND Sea_Id IS NULL)
           OR (Hel_Alcance = 'nivel'   AND Niv_Id IS NOT NULL AND Sea_Id IS NULL)
           OR (Hel_Alcance = 'seccion' AND Sea_Id IS NOT NULL AND Niv_Id IS NULL AND Mda_Id IS NULL))
    );
    CREATE INDEX IX_tbHorarioElementos_Anio ON app.tbHorarioElementos (Ani_Id, Hel_EsEliminado, Hel_Activo);
END
GO

/* ---------------------------------------------------------------- Funciones */

-- Elementos activos de un año que le aplican a una sección (grado + sección + turno de la clase o del alumno).
--   @Mda_Id null = cualquier turno.
CREATE OR ALTER FUNCTION app.FN_HorarioElementos_Aplicables (@Anio int, @Cun_Id int, @Sec_Id int, @Mda_Id int)
RETURNS TABLE
AS
RETURN
    SELECT e.Hel_Id, e.Hel_Nombre, e.Hel_Tipo, e.Hel_Dias, e.Hel_MinInicio, e.Hel_MinFin,
           e.Hel_Color, e.Hel_Icono, e.Hel_Alcance
    FROM app.tbHorarioElementos e
    JOIN app.tbAnioLectivo al ON al.Ani_Id = e.Ani_Id AND al.Ani_Anio = @Anio
    WHERE e.Hel_EsEliminado = 0 AND e.Hel_Activo = 1
      AND (e.Mda_Id IS NULL OR @Mda_Id IS NULL OR e.Mda_Id = @Mda_Id)
      AND (   e.Hel_Alcance = 'colegio'
           OR (e.Hel_Alcance = 'nivel' AND EXISTS (SELECT 1 FROM app.tbCursosNiveles cn
                                                   WHERE cn.Cun_Id = @Cun_Id AND cn.Niv_Id = e.Niv_Id))
           OR (e.Hel_Alcance = 'seccion' AND EXISTS (SELECT 1 FROM app.tbSeccionesAnio s
                                                     WHERE s.Sea_Id = e.Sea_Id AND s.Sea_EsEliminado = 0
                                                       AND s.Cun_Id = @Cun_Id AND s.Sec_Id = @Sec_Id
                                                       AND (@Mda_Id IS NULL OR s.Mda_Id = @Mda_Id))));
GO

-- Elementos que chocan con una clase (día y horas del catálogo app.tbHoras).
CREATE OR ALTER FUNCTION app.FN_HorarioElementos_Choques
    (@Cun_Id int, @Sec_Id int, @Mda_Id int, @Anio int, @Dia_Id int, @HoraInicio int, @HoraFin int)
RETURNS TABLE
AS
RETURN
    SELECT a.Hel_Id, a.Hel_Nombre, a.Hel_MinInicio, a.Hel_MinFin
    FROM app.FN_HorarioElementos_Aplicables(@Anio, @Cun_Id, @Sec_Id, @Mda_Id) a
    CROSS APPLY (SELECT (SELECT Minuto FROM app.FN_Sustitucion_Horas() WHERE Hor_Id = @HoraInicio) AS Mi,
                        (SELECT Minuto FROM app.FN_Sustitucion_Horas() WHERE Hor_Id = @HoraFin)    AS Mf) c
    WHERE EXISTS (SELECT 1 FROM STRING_SPLIT(a.Hel_Dias, ',') d WHERE TRY_CAST(d.value AS int) = @Dia_Id)
      AND c.Mi < a.Hel_MinFin AND c.Mf > a.Hel_MinInicio;
GO

-- Clases vivas del año que quedan encima de un elemento (para avisar al guardarlo).
CREATE OR ALTER FUNCTION app.FN_HorarioElementos_ClasesEnChoque (@Hel_Id int)
RETURNS TABLE
AS
RETURN
    SELECT h.Hor_Id
    FROM app.tbHorarioElementos e
    JOIN app.tbAnioLectivo al ON al.Ani_Id = e.Ani_Id
    JOIN app.tbHorarios h ON h.Hor_Año = al.Ani_Anio AND h.Hor_EsEliminado = 0
    JOIN app.FN_Sustitucion_Horas() hi ON hi.Hor_Id = h.Hor_HoraInicio
    JOIN app.FN_Sustitucion_Horas() hf ON hf.Hor_Id = h.Hor_HoraFinaliza
    WHERE e.Hel_Id = @Hel_Id
      AND EXISTS (SELECT 1 FROM STRING_SPLIT(e.Hel_Dias, ',') d WHERE TRY_CAST(d.value AS int) = h.Dia_Id)
      AND hi.Minuto < e.Hel_MinFin AND hf.Minuto > e.Hel_MinInicio
      AND (e.Mda_Id IS NULL OR e.Mda_Id = h.Mda_Id)
      AND (   e.Hel_Alcance = 'colegio'
           OR (e.Hel_Alcance = 'nivel' AND EXISTS (SELECT 1 FROM app.tbCursosNiveles cn
                                                   WHERE cn.Cun_Id = h.Cun_Id AND cn.Niv_Id = e.Niv_Id))
           OR (e.Hel_Alcance = 'seccion' AND EXISTS (SELECT 1 FROM app.tbSeccionesAnio s
                                                     WHERE s.Sea_Id = e.Sea_Id AND s.Cun_Id = h.Cun_Id
                                                       AND s.Sec_Id = h.Sec_Id AND s.Mda_Id = h.Mda_Id)));
GO

-- Un elemento con sus textos (sin conteo de choques: lo agregan List y Find).
CREATE OR ALTER FUNCTION app.FN_HorarioElementos_Detalle ()
RETURNS TABLE
AS
RETURN
    SELECT e.Hel_Id, e.Ani_Id, al.Ani_Anio AS Anio, e.Hel_Nombre, e.Hel_Tipo, e.Hel_Dias,
           CAST(CASE WHEN e.Hel_Dias = '1,2,3,4,5' THEN N'Lunes a viernes'
                     ELSE (SELECT STRING_AGG(CAST(CASE x.v WHEN 1 THEN N'Lun' WHEN 2 THEN N'Mar' WHEN 3 THEN N'Mié'
                                                       WHEN 4 THEN N'Jue' WHEN 5 THEN N'Vie' WHEN 6 THEN N'Sáb' ELSE N'Dom' END AS nvarchar(5)), N', ')
                                  WITHIN GROUP (ORDER BY x.v)
                           FROM (SELECT TRY_CAST(d.value AS int) AS v FROM STRING_SPLIT(e.Hel_Dias, ',') d) x) END AS nvarchar(60)) AS DiasTexto,
           CONVERT(varchar(5), e.Hel_HoraInicio, 108) AS Hel_HoraInicio,
           CONVERT(varchar(5), e.Hel_HoraFin, 108)    AS Hel_HoraFin,
           e.Hel_MinInicio AS MinInicio, e.Hel_MinFin AS MinFin,
           e.Hel_Alcance, e.Niv_Id, e.Sea_Id, e.Mda_Id, e.Hel_Color, e.Hel_Icono, e.Hel_Activo,
           CAST(CASE e.Hel_Alcance
                    WHEN 'colegio' THEN N'Todo el colegio'
                    WHEN 'nivel'   THEN CONCAT(N'Nivel: ', niv.Niv_Descripcion)
                    ELSE CONCAT(N'Sección: ', s.Sea_Nombre) END AS nvarchar(200)) AS AlcanceTexto,
           CAST(CASE WHEN e.Hel_Alcance = 'seccion' THEN md2.Mda_Descripcion
                     ELSE ISNULL(md.Mda_Descripcion, N'Todos los turnos') END AS nvarchar(100)) AS TurnoTexto
    FROM app.tbHorarioElementos e
    JOIN app.tbAnioLectivo al ON al.Ani_Id = e.Ani_Id
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = e.Niv_Id
    LEFT JOIN app.tbSeccionesAnio s       ON s.Sea_Id = e.Sea_Id
    LEFT JOIN app.tbModalidades md        ON md.Mda_Id = e.Mda_Id
    LEFT JOIN app.tbModalidades md2       ON md2.Mda_Id = s.Mda_Id
    WHERE e.Hel_EsEliminado = 0;
GO

/* ---------------------------------------------------------------- Lecturas */

CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_List
    @Ani_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.*, (SELECT COUNT(*) FROM app.FN_HorarioElementos_ClasesEnChoque(d.Hel_Id)) AS ClasesEnChoque
    FROM app.FN_HorarioElementos_Detalle() d
    WHERE d.Ani_Id = @Ani_Id
    ORDER BY d.Hel_Activo DESC, d.MinInicio, d.Hel_Nombre;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Find
    @Hel_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.*, (SELECT COUNT(*) FROM app.FN_HorarioElementos_ClasesEnChoque(d.Hel_Id)) AS ClasesEnChoque
    FROM app.FN_HorarioElementos_Detalle() d
    WHERE d.Hel_Id = @Hel_Id;
END
GO

-- Para pintar en "Consultar horarios": los elementos activos de un año calendario.
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Visor
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.*, CAST(0 AS int) AS ClasesEnChoque
    FROM app.FN_HorarioElementos_Detalle() d
    WHERE d.Anio = @Anio AND d.Hel_Activo = 1
    ORDER BY d.MinInicio, d.Hel_Nombre;
END
GO

-- Secciones del año (para saber a cuáles les toca cada elemento).
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_SeccionesVisor
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.Sea_Id, s.Niv_Id, s.Cun_Id, s.Sec_Id, s.Mda_Id
    FROM app.tbSeccionesAnio s
    JOIN app.tbAnioLectivo al ON al.Ani_Id = s.Ani_Id
    WHERE al.Ani_Anio = @Anio AND s.Sea_EsEliminado = 0;
END
GO

-- Opciones de los desplegables en cascada Nivel > Grado > Modalidad > Sección (siempre filtradas por el padre)
-- y el desplegable de años. Marca = año activo.
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Opciones
    @Ani_Id int = NULL,
    @Nivel  varchar(10),
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Mda_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Activo int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'anio_lectivo_activo_id');

    IF @Nivel = 'anio'
        SELECT al.Ani_Id AS Id,
               CAST(CONCAT(al.Ani_Anio, CASE WHEN al.Ani_Estado >= 5 THEN N' (cerrado)' ELSE N'' END) AS nvarchar(100)) AS Texto,
               CAST(CASE WHEN al.Ani_Id = @Activo THEN 1 ELSE 0 END AS bit) AS Marca
        FROM app.tbAnioLectivo al
        WHERE al.Ani_EsEliminado = 0 AND al.Ani_Estado < 6
        ORDER BY al.Ani_Anio;
    ELSE IF @Nivel = 'nivel'
        SELECT DISTINCT s.Niv_Id AS Id, CAST(n.Niv_Descripcion AS nvarchar(100)) AS Texto, CAST(0 AS bit) AS Marca
        FROM app.tbSeccionesAnio s
        JOIN app.tbNivelesEducativos n ON n.Niv_Id = s.Niv_Id
        WHERE s.Ani_Id = @Ani_Id AND s.Sea_EsEliminado = 0
        ORDER BY 1;
    ELSE IF @Nivel = 'grado'
        SELECT DISTINCT s.Cun_Id AS Id, CAST(c.Cun_Descripcion AS nvarchar(100)) AS Texto, CAST(0 AS bit) AS Marca
        FROM app.tbSeccionesAnio s
        JOIN app.tbCursosNiveles c ON c.Cun_Id = s.Cun_Id
        WHERE s.Ani_Id = @Ani_Id AND s.Sea_EsEliminado = 0 AND s.Niv_Id = @Niv_Id
        ORDER BY 1;
    ELSE IF @Nivel = 'modalidad'
        SELECT DISTINCT s.Mda_Id AS Id, CAST(m.Mda_Descripcion AS nvarchar(100)) AS Texto, CAST(0 AS bit) AS Marca
        FROM app.tbSeccionesAnio s
        JOIN app.tbModalidades m ON m.Mda_Id = s.Mda_Id
        WHERE s.Ani_Id = @Ani_Id AND s.Sea_EsEliminado = 0 AND s.Niv_Id = @Niv_Id AND s.Cun_Id = @Cun_Id
        ORDER BY 1;
    ELSE IF @Nivel = 'seccion'
        SELECT s.Sea_Id AS Id, CAST(CONCAT(N'Sección ', sc.Sec_Descripcion) AS nvarchar(100)) AS Texto, CAST(0 AS bit) AS Marca
        FROM app.tbSeccionesAnio s
        JOIN app.tbSecciones sc ON sc.Sec_Id = s.Sec_Id
        WHERE s.Ani_Id = @Ani_Id AND s.Sea_EsEliminado = 0 AND s.Niv_Id = @Niv_Id AND s.Cun_Id = @Cun_Id AND s.Mda_Id = @Mda_Id
        ORDER BY sc.Sec_Descripcion;
    ELSE IF @Nivel = 'turno'
        SELECT m.Mda_Id AS Id, CAST(m.Mda_Descripcion AS nvarchar(100)) AS Texto, CAST(0 AS bit) AS Marca
        FROM app.tbModalidades m
        WHERE m.Mda_EsEliminado = 0
        ORDER BY m.Mda_Id;
END
GO

-- Mensaje de choque de una clase con elementos fijos (vacío si no choca).
CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Choque
    @Cun_Id      int,
    @Sec_Id      int,
    @Mda_Id      int = NULL,
    @Anio        int,
    @Dia_Id      int,
    @HoraInicio  int,
    @HoraFin     int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Hel_Id, CAST(c.Hel_Nombre AS nvarchar(80)) AS Hel_Nombre,
           CONVERT(varchar(5), DATEADD(MINUTE, c.Hel_MinInicio, CAST('00:00' AS time(0))), 108) AS Hel_HoraInicio,
           CONVERT(varchar(5), DATEADD(MINUTE, c.Hel_MinFin,    CAST('00:00' AS time(0))), 108) AS Hel_HoraFin
    FROM app.FN_HorarioElementos_Choques(@Cun_Id, @Sec_Id, @Mda_Id, @Anio, @Dia_Id, @HoraInicio, @HoraFin) c
    ORDER BY c.Hel_MinInicio;
END
GO

/* ---------------------------------------------------------------- Escrituras */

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
    @Usuario        int = NULL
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

CREATE OR ALTER PROCEDURE app.PR_tbHorarioElementos_Eliminar
    @Hel_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Estado int = (SELECT al.Ani_Estado FROM app.tbHorarioElementos e
                           JOIN app.tbAnioLectivo al ON al.Ani_Id = e.Ani_Id
                           WHERE e.Hel_Id = @Hel_Id AND e.Hel_EsEliminado = 0);
    IF @Estado IS NULL THROW 50091, N'Ese elemento ya no existe.', 1;
    IF @Estado >= 5 THROW 50091, N'Ese año lectivo ya está cerrado: su horario no se cambia.', 1;

    UPDATE app.tbHorarioElementos
    SET Hel_EsEliminado = 1, Hel_UsuarioModifica = @Usuario, Hel_FechaModifica = SYSDATETIME()
    WHERE Hel_Id = @Hel_Id;

    SELECT @Hel_Id AS Id, CAST(0 AS int) AS ClasesEnChoque;
END
GO

/* ---------------------------------------------------------------- Clases: rechazar el choque */
-- Misma firma y mismo resultado (CodeResult 1 = guardó, 0 = no guardó). Se agrega solo la revisión del choque.
CREATE OR ALTER PROCEDURE [app].[PR_tbHorarios_Insert]
    @Cur_Id              INT,
    @Cun_Id              INT,
    @Mat_Id              INT,
    @Emp_Id              INT,
    @Sec_Id              INT,
    @Aul_Id              INT,
    @Dia_Id              INT,

    @Hor_HoraInicio      INT,
    @Hor_HoraFinaliza    INT,
    @Sem_Id              INT,
    @Mda_Id              INT = NULL,
    @Hor_Año             INT,
    @Hor_UsuarioRegistra INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION
;
        IF EXISTS (SELECT 1 FROM app.FN_HorarioElementos_Choques(@Cun_Id, @Sec_Id, @Mda_Id, @Hor_Año, @Dia_Id, @Hor_HoraInicio, @Hor_HoraFinaliza))
            THROW 50092, N'La clase se cruza con un elemento fijo del horario (recreo, almuerzo, formación...).', 1;

        INSERT INTO [app].[tbHorarios]
            ([Cur_Id],[Cun_Id],[Mat_Id],[Emp_Id],[Sec_Id],[Aul_Id],[Dia_Id],
             [Hor_HoraInicio],[Hor_HoraFinaliza],[Sem_Id],[Mda_Id],[Hor_Año],
             [Hor_EsEliminado],[Hor_UsuarioRegistra],[Hor_FechaRegistra])
        VALUES
            (@Cur_Id,@Cun_Id,@Mat_Id,@Emp_Id,@Sec_Id,@Aul_Id,@Dia_Id,
             @Hor_HoraInicio,@Hor_HoraFinaliza,@Sem_Id,@Mda_Id,@Hor_Año,
             0,@Hor_UsuarioRegistra,GETDATE());
        COMMIT TRANSACTION;
        SELECT 1 AS CodeResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SELECT 0 AS CodeResult;
    END CATCH
END
GO

-- Solo revisa el choque si cambió el día, las horas, la sección o el año (así se puede corregir el aula o el
-- docente de una clase que ya existía aunque hoy quede junto a un elemento fijo).
CREATE OR ALTER PROCEDURE [app].[PR_tbHorarios_Update]
    @Hor_Id              INT,
    @Cur_Id              INT,
    @Cun_Id              INT,
    @Mat_Id              INT,
    @Emp_Id              INT,
    @Sec_Id              INT,
    @Aul_Id              INT,

    @Dia_Id              INT,
    @Hor_HoraInicio      INT,
    @Hor_HoraFinaliza    INT,
    @Sem_Id              INT,
    @Mda_Id              INT = NULL,
    @Hor_Año             INT,
    @Hor_UsuarioModifica INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM app.tbHorarios o
                       WHERE o.Hor_Id = @Hor_Id AND o.Hor_EsEliminado = 0
                         AND o.Cun_Id = @Cun_Id AND o.Sec_Id = @Sec_Id AND ISNULL(o.Mda_Id, 0) = ISNULL(@Mda_Id, 0)
                         AND o.Hor_Año = @Hor_Año AND o.Dia_Id = @Dia_Id
                         AND o.Hor_HoraInicio = @Hor_HoraInicio AND o.Hor_HoraFinaliza = @Hor_HoraFinaliza)
           AND EXISTS (SELECT 1 FROM app.FN_HorarioElementos_Choques(@Cun_Id, @Sec_Id, @Mda_Id, @Hor_Año, @Dia_Id, @Hor_HoraInicio, @Hor_HoraFinaliza))
            THROW 50092, N'La clase se cruza con un elemento fijo del horario (recreo, almuerzo, formación...).', 1;

        UPDATE [app].[tbHorarios]
        SET [Cur_Id]              = @Cur_Id,
            [Cun_Id]              = @Cun_Id,
            [Mat_Id]              = @Mat_Id,
            [Emp_Id]              = @Emp_Id,
            [Sec_Id]              = @Sec_Id,
            [Aul_Id]              = @Aul_Id,
            [Dia_Id]              = @Dia_Id,
            [Hor_HoraInicio]      = @Hor_HoraInicio,
            [Hor_HoraFinaliza]    = @Hor_HoraFinaliza,
            [Sem_Id]              = @Sem_Id,
            [Mda_Id]              = @Mda_Id,
            [Hor_Año]             = @Hor_Año,
            [Hor_UsuarioModifica] = @Hor_UsuarioModifica,
            [Hor_FechaModifica]   = GETDATE()
        WHERE [Hor_Id] = @Hor_Id AND
 [Hor_EsEliminado] = 0;
        COMMIT TRANSACTION;
        SELECT 1 AS CodeResult;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SELECT 0 AS CodeResult;
    END CATCH
END
GO

/* ---------------------------------------------------------------- Portal de padres */
-- Horario semanal del hijo: clases de su grupo (año y semestre vigentes) + elementos fijos que le aplican.
-- Solo si el alumno está ligado al encargado del usuario. Tipo = clase | elemento.
CREATE OR ALTER PROCEDURE app.PR_Portal_Horario
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 RETURN;

    DECLARE @Cun_Id int, @Sec_Id int, @Mda_Id int, @Cur_Id int;
    SELECT @Cun_Id = a.Cun_Id, @Sec_Id = a.Sec_Id, @Mda_Id = a.Mda_Id, @Cur_Id = a.Cur_Id
    FROM app.tbAlumnos a WHERE a.Alu_Id = @Alu_Id;

    DECLARE @Anio int, @Sem int;
    SELECT TOP (1) @Anio = c.Anio, @Sem = c.Sem_Id FROM app.FN_Sustitucion_Ciclo(CAST(GETDATE() AS date)) c;

    SELECT CAST('clase' AS varchar(10)) AS Tipo, h.Dia_Id, hi.Minuto AS MinInicio, hf.Minuto AS MinFin,
           CAST(LTRIM(RTRIM(REPLACE(REPLACE(m.Mat_Nombre, CHAR(13), N''), CHAR(10), N''))) AS nvarchar(150)) AS Titulo,
           CAST(ISNULL(app.FN_Portal_NombrePersona(e.Per_Id), N'') AS nvarchar(250)) AS Detalle,
           CAST(LTRIM(RTRIM(REPLACE(REPLACE(ISNULL(au.Aul_Descripcion, N''), CHAR(13), N''), CHAR(10), N''))) AS nvarchar(100)) AS Aula,
           CAST('primary' AS varchar(12)) AS Color, CAST('bi-book' AS varchar(30)) AS Icono, CAST(NULL AS varchar(15)) AS Subtipo
    FROM app.tbHorarios h
    JOIN app.FN_Sustitucion_Horas() hi ON hi.Hor_Id = h.Hor_HoraInicio
    JOIN app.FN_Sustitucion_Horas() hf ON hf.Hor_Id = h.Hor_HoraFinaliza
    JOIN app.tbMaterias m ON m.Mat_Id = h.Mat_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = h.Emp_Id
    LEFT JOIN app.tbAulas au ON au.Aul_Id = h.Aul_Id
    WHERE h.Hor_EsEliminado = 0 AND h.Hor_Año = @Anio AND (@Sem IS NULL OR h.Sem_Id = @Sem)
      AND h.Cun_Id = @Cun_Id AND h.Sec_Id = @Sec_Id
      AND (@Mda_Id IS NULL OR h.Mda_Id = @Mda_Id)
      AND (@Cur_Id IS NULL OR h.Cur_Id = @Cur_Id)
    UNION ALL
    SELECT 'elemento', TRY_CAST(d.value AS int), a.Hel_MinInicio, a.Hel_MinFin,
           a.Hel_Nombre, CAST(N'' AS nvarchar(250)), CAST(N'' AS nvarchar(100)), a.Hel_Color, a.Hel_Icono, a.Hel_Tipo
    FROM app.FN_HorarioElementos_Aplicables(@Anio, @Cun_Id, @Sec_Id, @Mda_Id) a
    CROSS APPLY STRING_SPLIT(a.Hel_Dias, ',') d
    ORDER BY Dia_Id, MinInicio;
END
GO

/* ---------------------------------------------------------------- Pantallas y permisos */
--   Horario semanal / Visor de horarios          = ver (ya existen: admin, director, Docente)
--   Editar elementos del horario                 = crear, cambiar, desactivar y quitar elementos fijos (admin, director)
--   Portal de padres                             = el encargado ve el horario de su hijo (ya existe)
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Editar elementos del horario', N'|admin|director|');

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, 'Academico'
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
