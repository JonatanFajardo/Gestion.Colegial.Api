/* =============================================================================
   102 · Comentarios del docente en el boletín   (requiere los scripts 055, 058, 064, 075, 076, 082 y 093)

   Espejo de RosarioSIS (Grades › Report Card Comments / Comment Codes / Input Final Grades):
     - Banco de comentarios codificados (código + texto) agrupados por categoría (conducta,
       desempeño, recomendación…). Lo administra Dirección; los docentes lo consultan.
     - Comentario por alumno × materia × parcial: hasta N códigos del banco + texto libre corto.
       Solo el docente del horario (app.tbHorarios) de esa materia y sección; admin y director, todos.
     - Comentario general por alumno × parcial (Mat_Id NULL): el docente guía de la sección del año
       (app.tbSeccionesAnio.Emp_Id); admin y director, todos.
     - Un parcial cerrado en Cierre de parciales (075) es solo lectura (THROW 50070).
     - Salen en el boletín (pantalla, ficha del alumno, portal de padres solo parciales publicados) y en
       el boletín emitido: app.PR_tbDocumentosEmitidos_Calcular (misma firma y códigos que en 093)
       agrega "comentarios" al contenido congelado SOLO del boletín. Los documentos ya emitidos no cambian.

   Tablas : app.tbComentariosCategorias, app.tbComentariosBanco, app.tbComentariosBoletin,
            app.tbComentariosBoletinCodigos. Configuración: comentarios_boletin_max_codigos (3).
   Permisos: "Editar banco de comentarios" (admin, director). Capturar usa "Cuaderno de notas";
            ver usa "Boletín de calificaciones" / "Constancias y expediente" / "Portal de padres".
   Errores de validación 50080-50089 (se muestran tal cual al usuario). Idempotente.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ───────────────────────────── Tablas ───────────────────────────── */

IF OBJECT_ID('app.tbComentariosCategorias') IS NULL
BEGIN
    CREATE TABLE app.tbComentariosCategorias
    (
        Cca_Id              int           IDENTITY(1,1) NOT NULL,
        Cca_Nombre          nvarchar(60)  NOT NULL,
        Cca_Orden           int           NOT NULL CONSTRAINT DF_tbComentariosCategorias_Orden DEFAULT (0),
        Cca_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbComentariosCategorias_EsEliminado DEFAULT (0),
        Cca_UsuarioRegistra int           NULL,
        Cca_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbComentariosCategorias_Fecha DEFAULT (GETDATE()),
        Cca_UsuarioModifica int           NULL,
        Cca_FechaModifica   datetime      NULL,
        CONSTRAINT PK_tbComentariosCategorias PRIMARY KEY CLUSTERED (Cca_Id)
    );
    CREATE UNIQUE NONCLUSTERED INDEX UQ_tbComentariosCategorias_Nombre
        ON app.tbComentariosCategorias (Cca_Nombre) WHERE Cca_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbComentariosBanco') IS NULL
BEGIN
    CREATE TABLE app.tbComentariosBanco
    (
        Cbo_Id              int           IDENTITY(1,1) NOT NULL,
        Cca_Id              int           NOT NULL,
        Cbo_Codigo          varchar(10)   NOT NULL,
        Cbo_Texto           nvarchar(200) NOT NULL,
        Cbo_EsActivo        bit           NOT NULL CONSTRAINT DF_tbComentariosBanco_EsActivo DEFAULT (1),
        Cbo_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbComentariosBanco_EsEliminado DEFAULT (0),
        Cbo_UsuarioRegistra int           NULL,
        Cbo_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbComentariosBanco_Fecha DEFAULT (GETDATE()),
        Cbo_UsuarioModifica int           NULL,
        Cbo_FechaModifica   datetime      NULL,
        CONSTRAINT PK_tbComentariosBanco PRIMARY KEY CLUSTERED (Cbo_Id),
        CONSTRAINT FK_tbComentariosBanco_Categoria FOREIGN KEY (Cca_Id) REFERENCES app.tbComentariosCategorias (Cca_Id)
    );
    CREATE UNIQUE NONCLUSTERED INDEX UQ_tbComentariosBanco_Codigo
        ON app.tbComentariosBanco (Cbo_Codigo) WHERE Cbo_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbComentariosBoletin') IS NULL
BEGIN
    CREATE TABLE app.tbComentariosBoletin
    (
        Cbl_Id              int           IDENTITY(1,1) NOT NULL,
        Alu_Id              int           NOT NULL,
        Cbl_Anio            int           NOT NULL,
        Sem_Id              int           NOT NULL,
        Pac_Id              int           NOT NULL,
        Mat_Id              int           NULL,          -- NULL = comentario general del docente guía
        Cbl_Texto           nvarchar(250) NULL,
        Emp_Id              int           NULL,          -- quien lo escribió (último cambio)
        Cbl_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbComentariosBoletin_EsEliminado DEFAULT (0),
        Cbl_UsuarioRegistra int           NULL,
        Cbl_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbComentariosBoletin_Fecha DEFAULT (GETDATE()),
        Cbl_UsuarioModifica int           NULL,
        Cbl_FechaModifica   datetime      NULL,
        Cbl_MatKey AS (ISNULL(Mat_Id, 0)) PERSISTED,
        CONSTRAINT PK_tbComentariosBoletin PRIMARY KEY CLUSTERED (Cbl_Id),
        CONSTRAINT FK_tbComentariosBoletin_Alumno   FOREIGN KEY (Alu_Id) REFERENCES app.tbAlumnos (Alu_Id),
        CONSTRAINT FK_tbComentariosBoletin_Materia  FOREIGN KEY (Mat_Id) REFERENCES app.tbMaterias (Mat_Id),
        CONSTRAINT FK_tbComentariosBoletin_Empleado FOREIGN KEY (Emp_Id) REFERENCES app.tbEmpleados (Emp_Id)
    );
    CREATE UNIQUE NONCLUSTERED INDEX UQ_tbComentariosBoletin_Periodo
        ON app.tbComentariosBoletin (Alu_Id, Cbl_Anio, Sem_Id, Pac_Id, Cbl_MatKey) WHERE Cbl_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbComentariosBoletinCodigos') IS NULL
BEGIN
    CREATE TABLE app.tbComentariosBoletinCodigos
    (
        Cbl_Id     int     NOT NULL,
        Cbo_Id     int     NOT NULL,
        Cbc_Orden  tinyint NOT NULL CONSTRAINT DF_tbComentariosBoletinCodigos_Orden DEFAULT (1),
        CONSTRAINT PK_tbComentariosBoletinCodigos PRIMARY KEY CLUSTERED (Cbl_Id, Cbo_Id),
        CONSTRAINT FK_tbComentariosBoletinCodigos_Comentario FOREIGN KEY (Cbl_Id) REFERENCES app.tbComentariosBoletin (Cbl_Id),
        CONSTRAINT FK_tbComentariosBoletinCodigos_Banco      FOREIGN KEY (Cbo_Id) REFERENCES app.tbComentariosBanco (Cbo_Id)
    );
END
GO

/* ───────────────────── Configuración y banco inicial ───────────────────── */

IF NOT EXISTS (SELECT 1 FROM app.tbConfiguracion WHERE Con_Clave = 'comentarios_boletin_max_codigos')
    INSERT INTO app.tbConfiguracion (Con_Clave, Con_Valor, Con_Descripcion, Con_Grupo, Con_Tipo)
    VALUES ('comentarios_boletin_max_codigos', '3',
            N'Cuántos comentarios del banco puede elegir el docente por alumno, materia y parcial', N'Académico', 'numero');
GO

-- Banco inicial (solo si está vacío): Dirección lo cambia desde la pantalla.
IF NOT EXISTS (SELECT 1 FROM app.tbComentariosCategorias)
BEGIN
    INSERT INTO app.tbComentariosCategorias (Cca_Nombre, Cca_Orden, Cca_UsuarioRegistra)
    VALUES (N'Desempeño', 1, 1), (N'Conducta', 2, 1), (N'Recomendación', 3, 1);

    DECLARE @Des int = (SELECT Cca_Id FROM app.tbComentariosCategorias WHERE Cca_Nombre = N'Desempeño');
    DECLARE @Con int = (SELECT Cca_Id FROM app.tbComentariosCategorias WHERE Cca_Nombre = N'Conducta');
    DECLARE @Rec int = (SELECT Cca_Id FROM app.tbComentariosCategorias WHERE Cca_Nombre = N'Recomendación');

    INSERT INTO app.tbComentariosBanco (Cca_Id, Cbo_Codigo, Cbo_Texto, Cbo_UsuarioRegistra) VALUES
        (@Des, 'D1', N'Excelente desempeño en la asignatura.', 1),
        (@Des, 'D2', N'Participa activamente en clase.', 1),
        (@Des, 'D3', N'Cumple con sus tareas a tiempo.', 1),
        (@Des, 'D4', N'Ha mejorado respecto al parcial anterior.', 1),
        (@Des, 'D5', N'Presenta dificultades en los temas del parcial.', 1),
        (@Des, 'D6', N'No entregó tareas o trabajos importantes.', 1),
        (@Con, 'C1', N'Muestra respeto hacia compañeros y docentes.', 1),
        (@Con, 'C2', N'Trabaja bien en equipo.', 1),
        (@Con, 'C3', N'Se distrae con facilidad en clase.', 1),
        (@Con, 'C4', N'Debe mejorar su puntualidad.', 1),
        (@Rec, 'R1', N'Repasar en casa los temas vistos en clase.', 1),
        (@Rec, 'R2', N'Asistir a las tutorías de refuerzo.', 1),
        (@Rec, 'R3', N'Se recomienda acompañamiento de los padres en las tareas.', 1),
        (@Rec, 'R4', N'Mantener el buen trabajo.', 1);
END
GO

/* ───────────────────────────── Permisos ─────────────────────────────
   Editar banco de comentarios = crear, editar, desactivar y borrar códigos y categorías del banco y
                                 cambiar cuántos códigos se pueden elegir (admin, director).
   Ver el banco y capturar comentarios usa "Cuaderno de notas" (admin, director, Docente): el docente
   solo en sus materias y secciones, y el comentario general solo como docente guía. */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES (N'Editar banco de comentarios', N'|admin|director|');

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

/* ───────────────────────────── Funciones ───────────────────────────── */

-- Códigos del banco de un comentario, en el orden en que se eligieron: [{"Id":1,"Codigo":"D1","Texto":"…"}].
CREATE OR ALTER FUNCTION app.FN_ComentariosBoletin_Codigos (@Cbl_Id int)
RETURNS nvarchar(max)
AS
BEGIN
    RETURN (SELECT b.Cbo_Id AS Id, b.Cbo_Codigo AS Codigo, b.Cbo_Texto AS Texto
            FROM app.tbComentariosBoletinCodigos c
            JOIN app.tbComentariosBanco b ON b.Cbo_Id = c.Cbo_Id
            WHERE c.Cbl_Id = @Cbl_Id
            ORDER BY c.Cbc_Orden, b.Cbo_Codigo
            FOR JSON PATH);
END
GO

CREATE OR ALTER FUNCTION app.FN_ComentariosBoletin_MaxCodigos ()
RETURNS int
AS
BEGIN
    DECLARE @n int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'comentarios_boletin_max_codigos');
    RETURN CASE WHEN @n BETWEEN 0 AND 6 THEN @n ELSE 3 END;
END
GO

/* ───────────────────────────── Banco ───────────────────────────── */

CREATE OR ALTER PROCEDURE app.PR_ComentariosBanco_List
    @SoloActivos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.Cbo_Id, b.Cca_Id, c.Cca_Nombre, c.Cca_Orden, b.Cbo_Codigo, b.Cbo_Texto, b.Cbo_EsActivo,
           (SELECT COUNT(*) FROM app.tbComentariosBoletinCodigos x
            JOIN app.tbComentariosBoletin k ON k.Cbl_Id = x.Cbl_Id AND k.Cbl_EsEliminado = 0
            WHERE x.Cbo_Id = b.Cbo_Id) AS Usos
    FROM app.tbComentariosBanco b
    JOIN app.tbComentariosCategorias c ON c.Cca_Id = b.Cca_Id AND c.Cca_EsEliminado = 0
    WHERE b.Cbo_EsEliminado = 0 AND (@SoloActivos = 0 OR b.Cbo_EsActivo = 1)
    ORDER BY c.Cca_Orden, c.Cca_Nombre, b.Cbo_Codigo;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosCategorias_List
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Cca_Id, c.Cca_Nombre, c.Cca_Orden,
           (SELECT COUNT(*) FROM app.tbComentariosBanco b WHERE b.Cca_Id = c.Cca_Id AND b.Cbo_EsEliminado = 0) AS Codigos
    FROM app.tbComentariosCategorias c
    WHERE c.Cca_EsEliminado = 0
    ORDER BY c.Cca_Orden, c.Cca_Nombre;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosCategorias_Guardar
    @Cca_Id  int = NULL,
    @Nombre  nvarchar(100),
    @Orden   int = 0,
    @Usu_Id  int
AS
BEGIN
    SET NOCOUNT ON;
    SET @Nombre = LTRIM(RTRIM(@Nombre));
    IF @Nombre IS NULL OR LEN(@Nombre) < 3 OR LEN(@Nombre) > 60
        THROW 50080, N'El nombre de la categoría debe tener entre 3 y 60 letras.', 1;
    IF @Cca_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbComentariosCategorias WHERE Cca_Id = @Cca_Id AND Cca_EsEliminado = 0)
        THROW 50080, N'La categoría ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbComentariosCategorias
               WHERE Cca_Nombre = @Nombre AND Cca_EsEliminado = 0 AND Cca_Id <> ISNULL(@Cca_Id, 0))
        THROW 50080, N'Ya hay una categoría con ese nombre.', 1;

    IF @Cca_Id IS NULL
    BEGIN
        INSERT INTO app.tbComentariosCategorias (Cca_Nombre, Cca_Orden, Cca_UsuarioRegistra)
        VALUES (@Nombre, ISNULL(@Orden, 0), @Usu_Id);
        SET @Cca_Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE app.tbComentariosCategorias
        SET Cca_Nombre = @Nombre, Cca_Orden = ISNULL(@Orden, 0), Cca_UsuarioModifica = @Usu_Id, Cca_FechaModifica = GETDATE()
        WHERE Cca_Id = @Cca_Id;

    SELECT @Cca_Id AS Id, 'guardado' AS Estado;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosCategorias_Eliminar
    @Cca_Id int,
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.tbComentariosCategorias WHERE Cca_Id = @Cca_Id AND Cca_EsEliminado = 0)
        THROW 50080, N'La categoría ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbComentariosBanco WHERE Cca_Id = @Cca_Id AND Cbo_EsEliminado = 0)
        THROW 50080, N'La categoría todavía tiene comentarios. Muévalos o bórrelos primero.', 1;
    UPDATE app.tbComentariosCategorias
    SET Cca_EsEliminado = 1, Cca_UsuarioModifica = @Usu_Id, Cca_FechaModifica = GETDATE()
    WHERE Cca_Id = @Cca_Id;
    SELECT @Cca_Id AS Id, 'quitado' AS Estado;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosBanco_Guardar
    @Cbo_Id   int = NULL,
    @Cca_Id   int,
    @Codigo   varchar(20),
    @Texto    nvarchar(400),
    @EsActivo bit = 1,
    @Usu_Id   int
AS
BEGIN
    SET NOCOUNT ON;
    SET @Codigo = UPPER(LTRIM(RTRIM(@Codigo)));
    SET @Texto = LTRIM(RTRIM(@Texto));
    IF @Codigo IS NULL OR LEN(@Codigo) = 0 OR LEN(@Codigo) > 10 OR @Codigo LIKE '%[^A-Z0-9]%'
        THROW 50081, N'El código debe tener de 1 a 10 letras o números, sin espacios (ej. D1).', 1;
    IF @Texto IS NULL OR LEN(@Texto) < 3 OR LEN(@Texto) > 200
        THROW 50081, N'El texto del comentario debe tener entre 3 y 200 letras.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbComentariosCategorias WHERE Cca_Id = @Cca_Id AND Cca_EsEliminado = 0)
        THROW 50081, N'Elija la categoría del comentario.', 1;
    IF @Cbo_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbComentariosBanco WHERE Cbo_Id = @Cbo_Id AND Cbo_EsEliminado = 0)
        THROW 50081, N'El comentario ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbComentariosBanco WHERE Cbo_Codigo = @Codigo AND Cbo_EsEliminado = 0 AND Cbo_Id <> ISNULL(@Cbo_Id, 0))
        THROW 50081, N'Ya hay un comentario con ese código.', 1;

    IF @Cbo_Id IS NULL
    BEGIN
        INSERT INTO app.tbComentariosBanco (Cca_Id, Cbo_Codigo, Cbo_Texto, Cbo_EsActivo, Cbo_UsuarioRegistra)
        VALUES (@Cca_Id, @Codigo, @Texto, ISNULL(@EsActivo, 1), @Usu_Id);
        SET @Cbo_Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE app.tbComentariosBanco
        SET Cca_Id = @Cca_Id, Cbo_Codigo = @Codigo, Cbo_Texto = @Texto, Cbo_EsActivo = ISNULL(@EsActivo, 1),
            Cbo_UsuarioModifica = @Usu_Id, Cbo_FechaModifica = GETDATE()
        WHERE Cbo_Id = @Cbo_Id;

    SELECT @Cbo_Id AS Id, 'guardado' AS Estado;
END
GO

-- Un código que ya se usó en algún boletín no se borra (los boletines lo siguen mostrando): se desactiva.
CREATE OR ALTER PROCEDURE app.PR_ComentariosBanco_Eliminar
    @Cbo_Id int,
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.tbComentariosBanco WHERE Cbo_Id = @Cbo_Id AND Cbo_EsEliminado = 0)
        THROW 50081, N'El comentario ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbComentariosBoletinCodigos x
               JOIN app.tbComentariosBoletin k ON k.Cbl_Id = x.Cbl_Id AND k.Cbl_EsEliminado = 0
               WHERE x.Cbo_Id = @Cbo_Id)
        THROW 50081, N'Ese comentario ya se usó en boletines: no se puede borrar. Desactívelo para que no se pueda elegir más.', 1;
    UPDATE app.tbComentariosBanco
    SET Cbo_EsEliminado = 1, Cbo_UsuarioModifica = @Usu_Id, Cbo_FechaModifica = GETDATE()
    WHERE Cbo_Id = @Cbo_Id;
    SELECT @Cbo_Id AS Id, 'quitado' AS Estado;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_Config
AS
BEGIN
    SET NOCOUNT ON;
    SELECT app.FN_ComentariosBoletin_MaxCodigos() AS MaxCodigos, 250 AS MaxTexto;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_ConfigGuardar
    @MaxCodigos int,
    @Usu_Id     int
AS
BEGIN
    SET NOCOUNT ON;
    IF @MaxCodigos IS NULL OR @MaxCodigos < 0 OR @MaxCodigos > 6
        THROW 50082, N'La cantidad de comentarios del banco por alumno debe estar entre 0 y 6.', 1;
    UPDATE app.tbConfiguracion
    SET Con_Valor = CAST(@MaxCodigos AS varchar(10)), FechaModifica = GETDATE(), UsuarioModifica = @Usu_Id
    WHERE Con_Clave = 'comentarios_boletin_max_codigos';
    SELECT 0 AS Id, 'guardado' AS Estado;
END
GO

/* ───────────────────────────── Captura ───────────────────────────── */

-- Alumnos activos de la sección del horario con su comentario de la materia en el parcial.
-- Mismo alcance que la lista de notas (076): un docente solo sus horarios.
CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_Materia
    @Hor_Id int,
    @Pac_Id int,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Sec_Id int, @Mat_Id int, @Sem_Id int, @Anio int, @Cur_Id int, @Cun_Id int, @EmpH int;
    SELECT @Sec_Id = Sec_Id, @Mat_Id = Mat_Id, @Sem_Id = Sem_Id, @Anio = Hor_Año,
           @Cur_Id = Cur_Id, @Cun_Id = Cun_Id, @EmpH = Emp_Id
    FROM app.tbHorarios WHERE Hor_Id = @Hor_Id AND Hor_EsEliminado = 0;
    IF @Sec_Id IS NULL
        THROW 50083, N'El horario seleccionado no existe.', 1;

    DECLARE @Emp int = app.FN_Cuaderno_EmpDocente(@Usu_Id);
    IF @Emp IS NOT NULL AND @Emp <> ISNULL(@EmpH, 0)
        THROW 50083, N'Ese horario no está asignado a su usuario.', 1;

    SELECT a.Alu_Id,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', ISNULL(p.Per_SegundoNombre + ' ', ''),
                              p.Per_ApellidoPaterno, ' ', ISNULL(p.Per_ApellidoMaterno, '')))) AS Alu_NombreCompleto,
           k.Cbl_Id, k.Cbl_Texto,
           CASE WHEN k.Cbl_Id IS NULL THEN NULL ELSE app.FN_ComentariosBoletin_Codigos(k.Cbl_Id) END AS Codigos,
           @Mat_Id AS Mat_Id, @Sem_Id AS Sem_Id, @Anio AS Anio
    FROM app.tbAlumnos a
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbComentariosBoletin k
           ON k.Alu_Id = a.Alu_Id AND k.Cbl_Anio = @Anio AND k.Sem_Id = @Sem_Id AND k.Pac_Id = @Pac_Id
          AND k.Mat_Id = @Mat_Id AND k.Cbl_EsEliminado = 0
    WHERE a.Sec_Id = @Sec_Id AND a.Cur_Id = @Cur_Id AND a.Cun_Id = @Cun_Id
      AND a.AnioCursado = @Anio AND a.Est_Id = 1 AND p.Per_EsEliminado = 0
    ORDER BY p.Per_ApellidoPaterno, p.Per_PrimerNombre;
END
GO

-- Secciones del año activo en las que el usuario escribe el comentario general: el docente, las
-- secciones de las que es guía; los demás roles con el cuaderno (admin, director), todas.
CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_Secciones
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ani_Id int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'anio_lectivo_activo_id');
    DECLARE @Emp int = app.FN_Cuaderno_EmpDocente(@Usu_Id);

    SELECT sa.Sea_Id,
           COALESCE(NULLIF(LTRIM(RTRIM(sa.Sea_Nombre)), ''),
                    CONCAT(LTRIM(RTRIM(cn.Cun_Descripcion)), ' ', LTRIM(RTRIM(s.Sec_Descripcion)))) AS Seccion,
           an.Ani_Anio AS Anio,
           CASE WHEN sa.Emp_Id IS NULL THEN NULL ELSE app.FN_Portal_NombrePersona(e.Per_Id) END AS Guia,
           (SELECT COUNT(*) FROM app.tbMatriculaAnio m
            WHERE m.Sea_Id = sa.Sea_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4) AS Alumnos
    FROM app.tbSeccionesAnio sa
    JOIN app.tbAnioLectivo an       ON an.Ani_Id = sa.Ani_Id
    JOIN app.tbCursosNiveles cn     ON cn.Cun_Id = sa.Cun_Id
    JOIN app.tbSecciones s          ON s.Sec_Id = sa.Sec_Id
    LEFT JOIN app.tbEmpleados e     ON e.Emp_Id = sa.Emp_Id
    WHERE sa.Ani_Id = @Ani_Id AND sa.Sea_EsEliminado = 0
      AND (@Emp IS NULL OR sa.Emp_Id = @Emp)
    ORDER BY sa.Niv_Id, sa.Cun_Id, s.Sec_Descripcion, sa.Sea_Id;
END
GO

-- Alumnos matriculados en la sección del año con su comentario general del parcial.
CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_General
    @Sea_Id int,
    @Sem_Id int,
    @Pac_Id int,
    @Usu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Anio int, @Guia int;
    SELECT @Anio = an.Ani_Anio, @Guia = sa.Emp_Id
    FROM app.tbSeccionesAnio sa
    JOIN app.tbAnioLectivo an ON an.Ani_Id = sa.Ani_Id
    WHERE sa.Sea_Id = @Sea_Id AND sa.Sea_EsEliminado = 0;
    IF @Anio IS NULL
        THROW 50084, N'La sección seleccionada no existe.', 1;

    DECLARE @Emp int = app.FN_Cuaderno_EmpDocente(@Usu_Id);
    IF @Emp IS NOT NULL AND @Emp <> ISNULL(@Guia, 0)
        THROW 50084, N'Usted no es el docente guía de esa sección.', 1;

    SELECT a.Alu_Id,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', ISNULL(p.Per_SegundoNombre + ' ', ''),
                              p.Per_ApellidoPaterno, ' ', ISNULL(p.Per_ApellidoMaterno, '')))) AS Alu_NombreCompleto,
           k.Cbl_Id, k.Cbl_Texto,
           CASE WHEN k.Cbl_Id IS NULL THEN NULL ELSE app.FN_ComentariosBoletin_Codigos(k.Cbl_Id) END AS Codigos,
           CAST(NULL AS int) AS Mat_Id, @Sem_Id AS Sem_Id, @Anio AS Anio
    FROM app.tbMatriculaAnio m
    JOIN app.tbAlumnos a  ON a.Alu_Id = m.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbComentariosBoletin k
           ON k.Alu_Id = a.Alu_Id AND k.Cbl_Anio = @Anio AND k.Sem_Id = @Sem_Id AND k.Pac_Id = @Pac_Id
          AND k.Mat_Id IS NULL AND k.Cbl_EsEliminado = 0
    WHERE m.Sea_Id = @Sea_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4 AND p.Per_EsEliminado = 0
    ORDER BY p.Per_ApellidoPaterno, p.Per_PrimerNombre;
END
GO

-- Guarda (crea, cambia o quita) el comentario de un alumno en un parcial.
--   Con @Hor_Id: comentario de la materia del horario (solo su docente; admin y director, todos).
--   Con @Sea_Id: comentario general (solo el docente guía de la sección; admin y director, todos).
-- Sin códigos ni texto, el comentario se quita. Parcial cerrado = no se cambia (THROW 50070).
CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_Guardar
    @Alu_Id  int,
    @Hor_Id  int = NULL,
    @Sea_Id  int = NULL,
    @Sem_Id  int = NULL,
    @Pac_Id  int,
    @Codigos varchar(200) = NULL,     -- Cbo_Id separados por coma, en el orden elegido
    @Texto   nvarchar(400) = NULL,
    @Usu_Id  int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Anio int, @Mat_Id int, @Emp int = app.FN_Cuaderno_EmpDocente(@Usu_Id);

    IF (@Hor_Id IS NULL AND @Sea_Id IS NULL) OR (@Hor_Id IS NOT NULL AND @Sea_Id IS NOT NULL)
        THROW 50085, N'Falta indicar la materia o la sección del comentario.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbParciales WHERE Pac_Id = @Pac_Id)
        THROW 50085, N'Elija el parcial.', 1;

    IF @Hor_Id IS NOT NULL
    BEGIN
        DECLARE @Sec_Id int, @Cur_Id int, @Cun_Id int, @EmpH int;
        SELECT @Sec_Id = Sec_Id, @Mat_Id = Mat_Id, @Sem_Id = Sem_Id, @Anio = Hor_Año,
               @Cur_Id = Cur_Id, @Cun_Id = Cun_Id, @EmpH = Emp_Id
        FROM app.tbHorarios WHERE Hor_Id = @Hor_Id AND Hor_EsEliminado = 0;
        IF @Sec_Id IS NULL
            THROW 50085, N'El horario seleccionado no existe.', 1;
        IF @Emp IS NOT NULL AND @Emp <> ISNULL(@EmpH, 0)
            THROW 50085, N'Ese horario no está asignado a su usuario.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos a
                       WHERE a.Alu_Id = @Alu_Id AND a.Sec_Id = @Sec_Id AND a.Cur_Id = @Cur_Id
                         AND a.Cun_Id = @Cun_Id AND a.AnioCursado = @Anio AND a.Est_Id = 1)
            THROW 50085, N'El alumno no es un alumno activo de esa sección.', 1;
    END
    ELSE
    BEGIN
        DECLARE @Guia int;
        SELECT @Anio = an.Ani_Anio, @Guia = sa.Emp_Id
        FROM app.tbSeccionesAnio sa
        JOIN app.tbAnioLectivo an ON an.Ani_Id = sa.Ani_Id
        WHERE sa.Sea_Id = @Sea_Id AND sa.Sea_EsEliminado = 0;
        IF @Anio IS NULL
            THROW 50085, N'La sección seleccionada no existe.', 1;
        IF @Emp IS NOT NULL AND @Emp <> ISNULL(@Guia, 0)
            THROW 50085, N'Solo el docente guía de la sección escribe el comentario general.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbSemestres WHERE Sem_Id = @Sem_Id)
            THROW 50085, N'Elija el semestre.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbMatriculaAnio m
                       WHERE m.Sea_Id = @Sea_Id AND m.Alu_Id = @Alu_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4)
            THROW 50085, N'El alumno no está matriculado en esa sección.', 1;
        SET @Mat_Id = NULL;
    END

    -- Códigos elegidos: sin repetir, existentes y activos (o que el comentario ya tenía).
    SET @Texto = NULLIF(LTRIM(RTRIM(@Texto)), N'');
    IF LEN(@Texto) > 250
        THROW 50086, N'El texto libre del comentario admite hasta 250 letras.', 1;

    DECLARE @Elegidos TABLE (Cbo_Id int PRIMARY KEY, Orden int);
    INSERT INTO @Elegidos (Cbo_Id, Orden)
    SELECT v.Id, MIN(v.Orden)
    FROM (SELECT TRY_CAST(NULLIF(LTRIM(RTRIM(s.value)), '') AS int) AS Id, s.ordinal AS Orden
          FROM STRING_SPLIT(ISNULL(@Codigos, ''), ',', 1) s) v
    WHERE v.Id > 0
    GROUP BY v.Id;

    DECLARE @Max int = app.FN_ComentariosBoletin_MaxCodigos();
    IF (SELECT COUNT(*) FROM @Elegidos) > @Max
    BEGIN
        DECLARE @MsgMax nvarchar(200) = CONCAT(N'Puede elegir hasta ', @Max, N' comentario(s) del banco por alumno.');
        THROW 50086, @MsgMax, 1;
    END

    DECLARE @Actual int = (SELECT Cbl_Id FROM app.tbComentariosBoletin
                           WHERE Alu_Id = @Alu_Id AND Cbl_Anio = @Anio AND Sem_Id = @Sem_Id AND Pac_Id = @Pac_Id
                             AND Cbl_MatKey = ISNULL(@Mat_Id, 0) AND Cbl_EsEliminado = 0);

    IF EXISTS (SELECT 1 FROM @Elegidos e
               LEFT JOIN app.tbComentariosBanco b ON b.Cbo_Id = e.Cbo_Id AND b.Cbo_EsEliminado = 0
               WHERE b.Cbo_Id IS NULL
                  OR (b.Cbo_EsActivo = 0 AND NOT EXISTS (SELECT 1 FROM app.tbComentariosBoletinCodigos x
                                                         WHERE x.Cbl_Id = @Actual AND x.Cbo_Id = e.Cbo_Id)))
        THROW 50086, N'Uno de los comentarios elegidos ya no está disponible en el banco. Recargue la lista.', 1;

    DECLARE @Quitar bit = CASE WHEN @Texto IS NULL AND NOT EXISTS (SELECT 1 FROM @Elegidos) THEN 1 ELSE 0 END;
    DECLARE @EmpAutor int = (SELECT NULLIF(Emp_Id, 0) FROM seguridad.tbUsuarios WHERE Usu_Id = @Usu_Id);
    IF @EmpAutor IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbEmpleados WHERE Emp_Id = @EmpAutor) SET @EmpAutor = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;
        -- 075: parcial cerrado = solo lectura (THROW 50070), dentro de la transacción.
        EXEC app.PR_CierresParcial_ValidarAbierto @Anio, @Sem_Id, @Pac_Id;

        IF @Quitar = 1
        BEGIN
            IF @Actual IS NOT NULL
            BEGIN
                DELETE FROM app.tbComentariosBoletinCodigos WHERE Cbl_Id = @Actual;
                UPDATE app.tbComentariosBoletin
                SET Cbl_EsEliminado = 1, Cbl_UsuarioModifica = @Usu_Id, Cbl_FechaModifica = GETDATE()
                WHERE Cbl_Id = @Actual;
            END
            COMMIT TRANSACTION;
            SELECT ISNULL(@Actual, 0) AS Id, 'quitado' AS Estado;
            RETURN;
        END

        IF @Actual IS NULL
        BEGIN
            INSERT INTO app.tbComentariosBoletin (Alu_Id, Cbl_Anio, Sem_Id, Pac_Id, Mat_Id, Cbl_Texto, Emp_Id, Cbl_UsuarioRegistra)
            VALUES (@Alu_Id, @Anio, @Sem_Id, @Pac_Id, @Mat_Id, @Texto, @EmpAutor, @Usu_Id);
            SET @Actual = SCOPE_IDENTITY();
        END
        ELSE
            UPDATE app.tbComentariosBoletin
            SET Cbl_Texto = @Texto, Emp_Id = @EmpAutor, Cbl_UsuarioModifica = @Usu_Id, Cbl_FechaModifica = GETDATE()
            WHERE Cbl_Id = @Actual;

        DELETE FROM app.tbComentariosBoletinCodigos WHERE Cbl_Id = @Actual;
        INSERT INTO app.tbComentariosBoletinCodigos (Cbl_Id, Cbo_Id, Cbc_Orden)
        SELECT @Actual, Cbo_Id, ROW_NUMBER() OVER (ORDER BY Orden) FROM @Elegidos;

        COMMIT TRANSACTION;
        SELECT @Actual AS Id, 'guardado' AS Estado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* ───────────────────────────── Consulta ───────────────────────────── */

-- Comentarios de un alumno en un año (boletín en pantalla y ficha del alumno). @SoloPublicados = 1:
-- solo los parciales publicados en Cierre de parciales (portal de padres).
CREATE OR ALTER PROCEDURE app.PR_ComentariosBoletin_Alumno
    @Alu_Id         int,
    @Anio           int,
    @SoloPublicados bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT k.Cbl_Id, k.Sem_Id, LTRIM(RTRIM(se.Sem_Descripcion)) AS Sem_Descripcion,
           k.Pac_Id, LTRIM(RTRIM(pa.Pac_Descripcion)) AS Pac_Descripcion,
           k.Mat_Id, LTRIM(RTRIM(ma.Mat_Nombre)) AS Mat_Nombre,
           k.Cbl_Texto, app.FN_ComentariosBoletin_Codigos(k.Cbl_Id) AS Codigos,
           CASE WHEN e.Per_Id IS NULL THEN NULL ELSE app.FN_Portal_NombrePersona(e.Per_Id) END AS Autor,
           CAST(CASE WHEN cp.Cpa_Publicado = 1 THEN 1 ELSE 0 END AS bit) AS Publicado,
           ISNULL(k.Cbl_FechaModifica, k.Cbl_FechaRegistra) AS Fecha
    FROM app.tbComentariosBoletin k
    LEFT JOIN app.tbSemestres se   ON se.Sem_Id = k.Sem_Id
    LEFT JOIN app.tbParciales pa   ON pa.Pac_Id = k.Pac_Id
    LEFT JOIN app.tbMaterias ma    ON ma.Mat_Id = k.Mat_Id
    LEFT JOIN app.tbEmpleados e    ON e.Emp_Id = k.Emp_Id
    LEFT JOIN app.tbCierresParcial cp ON cp.Cpa_Anio = k.Cbl_Anio AND cp.Sem_Id = k.Sem_Id AND cp.Pac_Id = k.Pac_Id
    WHERE k.Alu_Id = @Alu_Id AND k.Cbl_Anio = @Anio AND k.Cbl_EsEliminado = 0
      AND (@SoloPublicados = 0 OR cp.Cpa_Publicado = 1)
    ORDER BY k.Sem_Id, k.Pac_Id, CASE WHEN k.Mat_Id IS NULL THEN 0 ELSE 1 END, ma.Mat_Nombre;
END
GO

-- Portal de padres: solo el encargado del alumno y solo parciales publicados.
CREATE OR ALTER PROCEDURE app.PR_Portal_ComentariosBoletin
    @Usu_Id int,
    @Alu_Id int,
    @Anio   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 RETURN;
    IF @Anio IS NULL SELECT @Anio = AnioCursado FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id;
    EXEC app.PR_ComentariosBoletin_Alumno @Alu_Id, @Anio, 1;
END
GO

/* ─────────── Boletín emitido: comentarios en el contenido congelado (misma firma que 093) ─────────── */

CREATE OR ALTER PROCEDURE app.PR_tbDocumentosEmitidos_Calcular
    @Doc_Tipo   varchar(12),
    @Alu_Id     int,
    @Ani_Id     int = NULL,
    @Pac_Id     int = NULL,
    @Codigo     int            OUTPUT,
    @Contenido  nvarchar(max)  OUTPUT,
    @Promedio   decimal(5,2)   OUTPUT,
    @Revision   int            OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT @Codigo = 0, @Contenido = NULL, @Promedio = NULL, @Revision = NULL;
    SET @Doc_Tipo = UPPER(LTRIM(RTRIM(@Doc_Tipo)));

    -- El expediente abarca todos los años: no lleva año.
    IF @Doc_Tipo = 'EXPEDIENTE' SET @Ani_Id = NULL;

    IF @Doc_Tipo IS NULL OR @Doc_Tipo NOT IN ('ESTUDIO', 'BOLETIN', 'EXPEDIENTE')
       OR NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
       OR (@Doc_Tipo IN ('ESTUDIO', 'BOLETIN') AND @Ani_Id IS NULL)
       OR (@Ani_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Id AND Ani_EsEliminado = 0))
       OR (@Pac_Id IS NOT NULL AND @Doc_Tipo <> 'BOLETIN')
       OR (@Pac_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbParciales WHERE Pac_Id = @Pac_Id AND Pac_EsEliminado = 0))
    BEGIN
        SET @Codigo = -3;
        RETURN;
    END

    -- Matrícula del año (ESTUDIO exige que no esté retirado).
    DECLARE @Sea_Id int, @Matriculado bit = 0;
    IF @Ani_Id IS NOT NULL
        SELECT TOP (1) @Sea_Id = m.Sea_Id, @Matriculado = 1
        FROM app.tbMatriculaAnio m
        WHERE m.Alu_Id = @Alu_Id AND m.Ani_Id = @Ani_Id AND m.Mta_EsEliminado = 0
          AND (@Doc_Tipo <> 'ESTUDIO' OR m.Mta_Estado <> 4);

    IF @Doc_Tipo IN ('ESTUDIO', 'BOLETIN') AND @Matriculado = 0
    BEGIN
        SET @Codigo = -2;
        RETURN;
    END

    DECLARE @Anio int = (SELECT Ani_Anio FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Id);
    DECLARE @Parcial nvarchar(100) = (SELECT Pac_Descripcion FROM app.tbParciales WHERE Pac_Id = @Pac_Id);

    -- Notas incluidas.
    DECLARE @Notas TABLE (Anio int, Grado nvarchar(200), Seccion nvarchar(200), Materia nvarchar(200),
                          Mat_Id int, Sem_Id int, Semestre nvarchar(100), Pac_Id int, Parcial nvarchar(100), Nota int);
    IF @Doc_Tipo IN ('BOLETIN', 'EXPEDIENTE')
        INSERT INTO @Notas
        SELECT YEAR(n.Not_Año), TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM cn.Cun_Descripcion),
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM COALESCE(s1.Sec_Descripcion, s2.Sec_Descripcion)),
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM ma.Mat_Nombre), n.Mat_Id, n.Sem_Id, se.Sem_Descripcion, n.Pac_Id, pa.Pac_Descripcion, n.Not_Nota
        FROM app.tbNotas n
        LEFT JOIN app.tbMaterias ma        ON ma.Mat_Id = n.Mat_Id
        LEFT JOIN app.tbParciales pa       ON pa.Pac_Id = n.Pac_Id
        LEFT JOIN app.tbSemestres se       ON se.Sem_Id = n.Sem_Id
        LEFT JOIN app.tbAnioLectivo an     ON an.Ani_Anio = YEAR(n.Not_Año) AND an.Ani_EsEliminado = 0
        LEFT JOIN app.tbMatriculaAnio m    ON m.Alu_Id = n.Alu_Id AND m.Ani_Id = an.Ani_Id AND m.Mta_EsEliminado = 0
        LEFT JOIN app.tbSeccionesAnio sa   ON sa.Sea_Id = m.Sea_Id
        LEFT JOIN app.tbCursosNiveles cn   ON cn.Cun_Id = sa.Cun_Id
        LEFT JOIN app.tbSecciones s1       ON s1.Sec_Id = sa.Sec_Id
        LEFT JOIN app.tbSecciones s2       ON s2.Sec_Id = n.Sec_Id
        WHERE n.Alu_Id = @Alu_Id
          AND n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
          AND (@Anio IS NULL OR YEAR(n.Not_Año) = @Anio)
          AND (@Pac_Id IS NULL OR n.Pac_Id = @Pac_Id);

    IF @Doc_Tipo IN ('BOLETIN', 'EXPEDIENTE') AND NOT EXISTS (SELECT 1 FROM @Notas)
    BEGIN
        SET @Codigo = -1;
        RETURN;
    END

    -- Notas finales y resultado del año del cierre (script 090): solo de los años en que la decisión
    -- del alumno ya se confirmó (esos resultados quedan congelados). No aplica al boletín de un parcial.
    DECLARE @Finales TABLE (Anio int, Materia nvarchar(200), NotaFinal decimal(5,2), Resultado varchar(20),
                            NotaRecuperacion decimal(5,2), AproboRecuperacion bit);
    DECLARE @Resultados TABLE (Anio int, Promedio decimal(5,2), Decision varchar(12), TerminaNivel bit, Nivel nvarchar(200));
    IF @Pac_Id IS NULL
    BEGIN
        INSERT INTO @Resultados
        SELECT an.Ani_Anio, pr.Pra_Promedio, ISNULL(pr.Pra_Decision, pr.Pra_Propuesta), pr.Pra_TerminaNivel,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM ne.Niv_Descripcion)
        FROM app.tbPromocionesAnio pr
        JOIN app.tbAnioLectivo an            ON an.Ani_Id = pr.Ani_Id AND an.Ani_EsEliminado = 0
        LEFT JOIN app.tbNivelesEducativos ne ON ne.Niv_Id = pr.Niv_Id
        WHERE pr.Alu_Id = @Alu_Id AND pr.Pra_Confirmada = 1 AND pr.Pra_EsEliminado = 0
          AND (@Ani_Id IS NULL OR pr.Ani_Id = @Ani_Id);

        IF @Doc_Tipo IN ('BOLETIN', 'EXPEDIENTE')
            INSERT INTO @Finales
            SELECT an.Ani_Anio, TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM COALESCE(ma.Mat_Nombre, r.Rea_Materia)), r.Rea_NotaFinal, r.Rea_Resultado,
                   r.Rea_NotaRecuperacion, r.Rea_AproboRecuperacion
            FROM app.tbResultadosAnio r
            JOIN app.tbAnioLectivo an     ON an.Ani_Id = r.Ani_Id
            JOIN app.tbPromocionesAnio pr ON pr.Ani_Id = r.Ani_Id AND pr.Alu_Id = r.Alu_Id
                                         AND pr.Pra_Confirmada = 1 AND pr.Pra_EsEliminado = 0
            LEFT JOIN app.tbMaterias ma   ON ma.Mat_Id = r.Mat_Id
            WHERE r.Alu_Id = @Alu_Id AND r.Rea_EsEliminado = 0
              AND (@Ani_Id IS NULL OR r.Ani_Id = @Ani_Id);
    END

    IF @Doc_Tipo <> 'ESTUDIO' AND NOT EXISTS (SELECT 1 FROM @Finales)
        SET @Promedio = (SELECT CAST(ROUND(AVG(CAST(Nota AS decimal(9,4))), 2) AS decimal(5,2)) FROM @Notas);
    ELSE IF @Doc_Tipo <> 'ESTUDIO'
        -- Con notas finales: promedio de las materias, con la nota final donde la hay (incluye la
        -- recuperación) y el promedio de sus notas donde no (años sin cierre confirmado).
        SET @Promedio = (
            SELECT CAST(ROUND(AVG(COALESCE(f.NotaFinal, x.Prom)), 2) AS decimal(5,2))
            FROM (SELECT Anio, Materia, AVG(CAST(Nota AS decimal(9,4))) AS Prom FROM @Notas GROUP BY Anio, Materia) x
            FULL JOIN @Finales f ON f.Anio = x.Anio AND f.Materia = x.Materia);

    -- Ubicación: la del año pedido; sin año (expediente), la actual del alumno.
    DECLARE @Alumno nvarchar(max) = (
        SELECT al.Alu_Id,
               CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                         NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS Nombre,
               p.Per_Identidad      AS Identidad,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM ne.Niv_Descripcion) AS Nivel,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM cn.Cun_Descripcion) AS Grado,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM cu.Cur_Nombre) AS Curso,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM s.Sec_Descripcion) AS Seccion,
               TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM md.Mda_Descripcion) AS Modalidad
        FROM app.tbAlumnos al
        JOIN app.tbPersonas p              ON p.Per_Id = al.Per_Id
        LEFT JOIN app.tbSeccionesAnio sa   ON sa.Sea_Id = @Sea_Id
        LEFT JOIN app.tbNivelesEducativos ne ON ne.Niv_Id = CASE WHEN @Ani_Id IS NULL THEN al.Niv_Id ELSE sa.Niv_Id END
        LEFT JOIN app.tbCursosNiveles cn   ON cn.Cun_Id = CASE WHEN @Ani_Id IS NULL THEN al.Cun_Id ELSE sa.Cun_Id END
        LEFT JOIN app.tbSecciones s        ON s.Sec_Id  = CASE WHEN @Ani_Id IS NULL THEN al.Sec_Id ELSE sa.Sec_Id END
        LEFT JOIN app.tbModalidades md     ON md.Mda_Id = CASE WHEN @Ani_Id IS NULL THEN al.Mda_Id ELSE sa.Mda_Id END
        LEFT JOIN app.tbCursos cu          ON cu.Cur_Id = al.Cur_Id   -- la sección del año no guarda la carrera
        WHERE al.Alu_Id = @Alu_Id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES);

    DECLARE @ListaNotas nvarchar(max) = (
        SELECT Anio, Grado, Seccion, Materia, Pac_Id, Parcial, Nota, Sem_Id, Semestre
        FROM @Notas
        ORDER BY Anio, Materia, Pac_Id, Sem_Id
        FOR JSON PATH, INCLUDE_NULL_VALUES);

    DECLARE @ListaFinales nvarchar(max) = (
        SELECT Anio, Materia, NotaFinal, Resultado, NotaRecuperacion, AproboRecuperacion
        FROM @Finales
        ORDER BY Anio, Materia
        FOR JSON PATH, INCLUDE_NULL_VALUES);

    DECLARE @ListaResultados nvarchar(max) = (
        SELECT Anio, Promedio, Decision, TerminaNivel, Nivel
        FROM @Resultados
        ORDER BY Anio
        FOR JSON PATH, INCLUDE_NULL_VALUES);

    SET @Contenido = (
        SELECT JSON_QUERY(@Alumno) AS alumno,
               @Anio AS anio,
               @Parcial AS parcial,
               JSON_QUERY(ISNULL(@ListaNotas, N'[]')) AS notas,
               JSON_QUERY(ISNULL(@ListaFinales, N'[]')) AS finales,
               JSON_QUERY(ISNULL(@ListaResultados, N'[]')) AS resultados
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER, INCLUDE_NULL_VALUES);

    -- 102: comentarios de los docentes (por materia y el general del docente guía), solo en el boletín.
    IF @Doc_Tipo = 'BOLETIN'
    BEGIN
        DECLARE @ListaComentarios nvarchar(max) = (
            SELECT k.Sem_Id, LTRIM(RTRIM(se.Sem_Descripcion)) AS Semestre,
                   k.Pac_Id, LTRIM(RTRIM(pa.Pac_Descripcion)) AS Parcial,
                   TRIM(NCHAR(13) + NCHAR(10) + NCHAR(9) + N' ' FROM ma.Mat_Nombre) AS Materia,
                   k.Cbl_Texto AS Texto,
                   JSON_QUERY(ISNULL(app.FN_ComentariosBoletin_Codigos(k.Cbl_Id), N'[]')) AS Codigos
            FROM app.tbComentariosBoletin k
            LEFT JOIN app.tbSemestres se ON se.Sem_Id = k.Sem_Id
            LEFT JOIN app.tbParciales pa ON pa.Pac_Id = k.Pac_Id
            LEFT JOIN app.tbMaterias ma  ON ma.Mat_Id = k.Mat_Id
            WHERE k.Alu_Id = @Alu_Id AND k.Cbl_Anio = @Anio AND k.Cbl_EsEliminado = 0
              AND (@Pac_Id IS NULL OR k.Pac_Id = @Pac_Id)
            ORDER BY k.Sem_Id, k.Pac_Id, CASE WHEN k.Mat_Id IS NULL THEN 0 ELSE 1 END, ma.Mat_Nombre
            FOR JSON PATH, INCLUDE_NULL_VALUES);
        SET @Contenido = JSON_MODIFY(@Contenido, '$.comentarios', JSON_QUERY(ISNULL(@ListaComentarios, N'[]')));
    END

    SET @Revision = 1 + ISNULL((
        SELECT MAX(d.Doc_Revision) FROM app.tbDocumentosEmitidos d
        WHERE d.Alu_Id = @Alu_Id AND d.Doc_Tipo = @Doc_Tipo
          AND ISNULL(d.Ani_Id, 0) = ISNULL(@Ani_Id, 0)
          AND ISNULL(d.Pac_Id, 0) = ISNULL(@Pac_Id, 0)), 0);
END
GO

PRINT '102 Comentarios del boletín OK';
GO
