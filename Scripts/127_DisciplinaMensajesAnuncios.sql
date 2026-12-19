/* =============================================================================
   127 · Disciplina (desgloses y aviso al encargado), Mensajes con hilo y
         adjuntos de anuncios y mensajes para el portal de padres

   - Disciplina: reportes de desglose por tipo, estado, mes, sección y alumnos con más casos
     (RosarioSIS: Discipline/CategoryBreakdown.php, CategoryBreakdownTime.php, StudentFieldBreakdown).
     Respetan los casos reservados: quien no puede verlos no los cuenta.
   - Aviso al encargado: solo casos de conducta NO reservados; los de protección del menor
     nunca se avisan por correo. Cada aviso queda en app.tbCasosDisciplinaAvisos.
   - Mensajes: un mensaje raíz y sus respuestas (Msg_HiloId). Msg_Origen dice si lo escribió
     el colegio o la familia; Msg_Estado 'Leido' = ya lo abrió quien lo recibe.
   - Portal: la familia ve los hilos de sus hijos y responde; descarga los adjuntos de los
     anuncios y mensajes que le corresponden (el permiso se calcula aquí, no en el navegador).

   Solo agrega objetos nuevos; se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Tablas y columnas */
IF OBJECT_ID('app.tbCasosDisciplinaAvisos') IS NULL
BEGIN
    CREATE TABLE app.tbCasosDisciplinaAvisos
    (
        Cav_Id      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCasosDisciplinaAvisos PRIMARY KEY,
        Cas_Id      int           NOT NULL CONSTRAINT FK_tbCasosDisciplinaAvisos_Caso REFERENCES app.tbCasosDisciplina (Cas_Id) ON DELETE CASCADE,
        Alu_Id      int           NOT NULL,
        Enc_Id      int           NULL,
        Cav_Correo  nvarchar(200) NOT NULL,
        Cav_Estado  varchar(20)   NOT NULL,
        Cav_Usuario int           NULL,
        Cav_Fecha   datetime2(0)  NOT NULL CONSTRAINT DF_tbCasosDisciplinaAvisos_Fecha DEFAULT (SYSDATETIME())
    );
    CREATE INDEX IX_tbCasosDisciplinaAvisos_Caso ON app.tbCasosDisciplinaAvisos (Cas_Id, Cav_Id);
END
GO

IF COL_LENGTH('app.tbMensajes', 'Msg_HiloId') IS NULL
    ALTER TABLE app.tbMensajes ADD Msg_HiloId int NULL;
GO
IF COL_LENGTH('app.tbMensajes', 'Msg_Origen') IS NULL
    ALTER TABLE app.tbMensajes ADD Msg_Origen varchar(10) NOT NULL CONSTRAINT DF_tbMensajes_Origen DEFAULT ('colegio');
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbMensajes_Hilo' AND object_id = OBJECT_ID('app.tbMensajes'))
    CREATE INDEX IX_tbMensajes_Hilo ON app.tbMensajes (Msg_HiloId, Msg_Id);
GO

/* ---------------------------------------------------------------- Disciplina: desglose */
-- @Por: 'tipo' | 'estado' | 'mes' | 'seccion' | 'alumno'. Respeta los casos reservados.
CREATE OR ALTER PROCEDURE app.PR_Disciplina_Desglose
    @Por           varchar(10),
    @Desde         date = NULL,
    @Hasta         date = NULL,
    @Tipo          varchar(20) = NULL,
    @VerReservados bit = 0,
    @Usu_Id        int = NULL,
    @Emp_Id        int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Por = LOWER(LTRIM(RTRIM(ISNULL(@Por, 'tipo'))));
    SET @Tipo = NULLIF(LTRIM(RTRIM(@Tipo)), '');

    CREATE TABLE #C (Cas_Id int PRIMARY KEY, Tipo varchar(20), Estado varchar(20), Fecha date, Abierto bit);
    INSERT INTO #C (Cas_Id, Tipo, Estado, Fecha, Abierto)
    SELECT c.Cas_Id, c.Cas_Tipo, c.Cas_Estado, CAST(c.Cas_FechaOcurrio AS date),
           CASE WHEN c.Cas_Estado IN ('reportado','en_revision','derivado','con_medidas') THEN 1 ELSE 0 END
    FROM app.tbCasosDisciplina c
    WHERE (   c.Cas_EsReservado = 0
           OR @VerReservados = 1
           OR (@Emp_Id IS NOT NULL AND c.Emp_IdAtiende = @Emp_Id)
           OR (@Usu_Id IS NOT NULL AND c.Cas_UsuarioReporta = @Usu_Id))
      AND (@Desde IS NULL OR CAST(c.Cas_FechaOcurrio AS date) >= @Desde)
      AND (@Hasta IS NULL OR CAST(c.Cas_FechaOcurrio AS date) <= @Hasta)
      AND (@Tipo IS NULL OR c.Cas_Tipo = @Tipo);

    IF @Por = 'estado'
        SELECT x.Estado AS Clave,
               CASE x.Estado WHEN 'reportado' THEN N'Reportado' WHEN 'en_revision' THEN N'En revisión' WHEN 'derivado' THEN N'Derivado'
                             WHEN 'con_medidas' THEN N'Con medidas' WHEN 'resuelto' THEN N'Resuelto' WHEN 'cerrado' THEN N'Cerrado' ELSE x.Estado END AS Etiqueta,
               CAST(NULL AS nvarchar(200)) AS Detalle, COUNT(*) AS Total, SUM(CAST(x.Abierto AS int)) AS Abiertos
        FROM #C x GROUP BY x.Estado
        ORDER BY CASE x.Estado WHEN 'reportado' THEN 1 WHEN 'en_revision' THEN 2 WHEN 'derivado' THEN 3 WHEN 'con_medidas' THEN 4 WHEN 'resuelto' THEN 5 ELSE 6 END;
    ELSE IF @Por = 'mes'
        SELECT CONVERT(varchar(7), x.Fecha, 120) AS Clave,
               CONCAT(app.FN_NombreMes(MONTH(x.Fecha)), N' ', YEAR(x.Fecha)) AS Etiqueta,
               CAST(NULL AS nvarchar(200)) AS Detalle, COUNT(*) AS Total, SUM(CAST(x.Abierto AS int)) AS Abiertos
        FROM #C x GROUP BY CONVERT(varchar(7), x.Fecha, 120), YEAR(x.Fecha), MONTH(x.Fecha)
        ORDER BY Clave;
    ELSE IF @Por = 'seccion'
        -- Un caso cuenta una vez por sección, aunque tenga varios alumnos de ella (implicados o afectados).
        SELECT CONCAT(RIGHT('0000' + CAST(ISNULL(cn.Cun_Orden, 999) AS varchar(4)), 4), '-', ISNULL(sc.Sec_Descripcion, '')) AS Clave,
               CONCAT(ISNULL(cn.Cun_Descripcion, N'Sin grado'), N' · ', ISNULL(sc.Sec_Descripcion, N'sin sección')) AS Etiqueta,
               CAST(NULL AS nvarchar(200)) AS Detalle, COUNT(*) AS Total, SUM(CAST(z.Abierto AS int)) AS Abiertos
        FROM (SELECT DISTINCT x.Cas_Id, x.Abierto, a.Cun_Id, a.Sec_Id
              FROM #C x
              JOIN app.tbCasosDisciplinaPersonas p ON p.Cas_Id = x.Cas_Id AND p.Alu_Id IS NOT NULL AND p.Cpe_Papel IN ('implicado','afectado')
              JOIN app.tbAlumnos a ON a.Alu_Id = p.Alu_Id) z
        LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = z.Cun_Id
        LEFT JOIN app.tbSecciones sc ON sc.Sec_Id = z.Sec_Id
        GROUP BY cn.Cun_Descripcion, cn.Cun_Orden, sc.Sec_Descripcion
        ORDER BY Clave;
    ELSE IF @Por = 'alumno'
        SELECT TOP (20) CAST(a.Alu_Id AS varchar(12)) AS Clave,
               app.FN_Portal_NombrePersona(a.Per_Id) AS Etiqueta,
               CONCAT(ISNULL(cn.Cun_Descripcion, N''), N' · ', ISNULL(sc.Sec_Descripcion, N'')) AS Detalle,
               COUNT(DISTINCT x.Cas_Id) AS Total,
               COUNT(DISTINCT CASE WHEN x.Abierto = 1 THEN x.Cas_Id END) AS Abiertos
        FROM #C x
        JOIN app.tbCasosDisciplinaPersonas p ON p.Cas_Id = x.Cas_Id AND p.Alu_Id IS NOT NULL AND p.Cpe_Papel = 'implicado'
        JOIN app.tbAlumnos a ON a.Alu_Id = p.Alu_Id
        LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
        LEFT JOIN app.tbSecciones sc ON sc.Sec_Id = a.Sec_Id
        GROUP BY a.Alu_Id, a.Per_Id, cn.Cun_Descripcion, sc.Sec_Descripcion
        ORDER BY COUNT(DISTINCT x.Cas_Id) DESC, Etiqueta;
    ELSE
        SELECT x.Tipo AS Clave,
               CASE x.Tipo WHEN 'conducta' THEN N'Conducta' WHEN 'proteccion' THEN N'Protección del menor' ELSE x.Tipo END AS Etiqueta,
               CAST(NULL AS nvarchar(200)) AS Detalle, COUNT(*) AS Total, SUM(CAST(x.Abierto AS int)) AS Abiertos
        FROM #C x GROUP BY x.Tipo ORDER BY COUNT(*) DESC;
END
GO

/* ---------------------------------------------------------------- Disciplina: aviso al encargado */
-- Encargados con correo de los alumnos implicados o afectados. Vacío si el caso es reservado o de protección.
CREATE OR ALTER PROCEDURE app.PR_Disciplina_EncargadosAviso
    @Cas_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT DISTINCT a.Alu_Id,
           app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           ea.Enc_Id,
           app.FN_Portal_NombrePersona(e.Per_Id) AS Encargado,
           LTRIM(RTRIM(pe.Per_CorreoElectronico)) AS Correo
    FROM app.tbCasosDisciplina c
    JOIN app.tbCasosDisciplinaPersonas p ON p.Cas_Id = c.Cas_Id AND p.Alu_Id IS NOT NULL AND p.Cpe_Papel IN ('implicado','afectado')
    JOIN app.tbAlumnos a ON a.Alu_Id = p.Alu_Id
    JOIN app.tbEncargados_tbAlumnos ea ON ea.Alu_Id = a.Alu_Id
    JOIN app.tbEncargados e ON e.Enc_Id = ea.Enc_Id
    JOIN app.tbPersonas pe ON pe.Per_Id = e.Per_Id AND pe.Per_EsEliminado = 0
    WHERE c.Cas_Id = @Cas_Id
      AND c.Cas_Tipo = 'conducta' AND c.Cas_EsReservado = 0
      AND pe.Per_CorreoElectronico LIKE '%_@_%._%'
      AND NOT EXISTS (SELECT 1 FROM app.tbCasosDisciplinaAvisos v
                      WHERE v.Cas_Id = c.Cas_Id AND v.Alu_Id = a.Alu_Id AND v.Enc_Id = ea.Enc_Id AND v.Cav_Estado <> 'Error');
END
GO

CREATE OR ALTER PROCEDURE app.PR_Disciplina_AvisoRegistrar
    @Cas_Id  int,
    @Alu_Id  int,
    @Enc_Id  int = NULL,
    @Correo  nvarchar(200),
    @Estado  varchar(20),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO app.tbCasosDisciplinaAvisos (Cas_Id, Alu_Id, Enc_Id, Cav_Correo, Cav_Estado, Cav_Usuario)
    VALUES (@Cas_Id, @Alu_Id, @Enc_Id, @Correo, @Estado, @Usuario);
    SELECT CAST(1 AS bit) AS Ok, SCOPE_IDENTITY() AS Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Disciplina_AvisosList
    @Cas_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT v.Cav_Id, v.Alu_Id, app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           app.FN_Portal_NombrePersona(e.Per_Id) AS Encargado, v.Cav_Correo, v.Cav_Estado, v.Cav_Fecha
    FROM app.tbCasosDisciplinaAvisos v
    JOIN app.tbAlumnos a ON a.Alu_Id = v.Alu_Id
    LEFT JOIN app.tbEncargados e ON e.Enc_Id = v.Enc_Id
    WHERE v.Cas_Id = @Cas_Id
    ORDER BY v.Cav_Id;
END
GO

/* ---------------------------------------------------------------- Mensajes: hilos */
-- Encargados del alumno con su correo y si ya tienen cuenta del portal.
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Mensaje_Destinatarios
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.Enc_Id, app.FN_Portal_NombrePersona(e.Per_Id) AS Encargado,
           (SELECT app.FN_Portal_NombrePersona(a.Per_Id) FROM app.tbAlumnos a WHERE a.Alu_Id = @Alu_Id) AS Alumno,
           CASE WHEN LTRIM(RTRIM(pe.Per_CorreoElectronico)) LIKE '%_@_%._%' THEN LTRIM(RTRIM(pe.Per_CorreoElectronico)) END AS Correo,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM seguridad.tbUsuariosEncargados ue WHERE ue.Enc_Id = e.Enc_Id) THEN 1 ELSE 0 END AS bit) AS TienePortal
    FROM app.tbEncargados_tbAlumnos ea
    JOIN app.tbEncargados e ON e.Enc_Id = ea.Enc_Id
    JOIN app.tbPersonas pe ON pe.Per_Id = e.Per_Id
    WHERE ea.Alu_Id = @Alu_Id
    ORDER BY e.Enc_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Mensaje_Nuevo
    @Alu_Id    int,
    @Asunto    nvarchar(200),
    @Contenido nvarchar(max),
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Asunto = LTRIM(RTRIM(ISNULL(@Asunto, N'')));
    SET @Contenido = LTRIM(RTRIM(ISNULL(@Contenido, N'')));
    IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        THROW 50261, N'Elija el alumno.', 1;
    IF @Asunto = N'' THROW 50262, N'Escriba el asunto.', 1;
    IF LEN(@Asunto) > 200 THROW 50263, N'El asunto admite hasta 200 caracteres.', 1;
    IF @Contenido = N'' THROW 50264, N'Escriba el mensaje.', 1;
    IF LEN(@Contenido) > 4000 THROW 50265, N'El mensaje admite hasta 4000 caracteres.', 1;

    INSERT INTO app.tbMensajes (Msg_Asunto, Msg_Contenido, Msg_FechaEnvio, Msg_Estado, Alu_Id, UsuarioEnvia, EsEliminado, Msg_Origen)
    VALUES (@Asunto, @Contenido, app.FN_AhoraHonduras(), 'Enviado', @Alu_Id, ISNULL(@Usuario, 0), 0, 'colegio');
    SELECT CAST(1 AS bit) AS Ok, SCOPE_IDENTITY() AS Msg_Id;
END
GO

-- El colegio responde dentro del hilo (@Msg_Id puede ser cualquier mensaje del hilo).
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Mensaje_Responder
    @Msg_Id    int,
    @Contenido nvarchar(max),
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Contenido = LTRIM(RTRIM(ISNULL(@Contenido, N'')));
    DECLARE @Raiz int = (SELECT COALESCE(Msg_HiloId, Msg_Id) FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0);
    IF @Raiz IS NULL THROW 50266, N'La conversación ya no existe.', 1;
    IF @Contenido = N'' THROW 50264, N'Escriba el mensaje.', 1;
    IF LEN(@Contenido) > 4000 THROW 50265, N'El mensaje admite hasta 4000 caracteres.', 1;

    INSERT INTO app.tbMensajes (Msg_Asunto, Msg_Contenido, Msg_FechaEnvio, Msg_Estado, Alu_Id, UsuarioEnvia, EsEliminado, Msg_HiloId, Msg_Origen)
    SELECT m.Msg_Asunto, @Contenido, app.FN_AhoraHonduras(), 'Enviado', m.Alu_Id, ISNULL(@Usuario, 0), 0, @Raiz, 'colegio'
    FROM app.tbMensajes m WHERE m.Msg_Id = @Raiz;
    SELECT CAST(1 AS bit) AS Ok, SCOPE_IDENTITY() AS Msg_Id, @Raiz AS Raiz;
END
GO

-- Hilos del colegio (un renglón por conversación). @SoloSinLeer: solo con respuestas de la familia sin abrir.
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Hilos_List
    @Alu_Id      int = NULL,
    @SoloSinLeer bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.Msg_Id, r.Msg_Asunto, r.Alu_Id,
           app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           CONCAT(ISNULL(cn.Cun_Descripcion, N''), N' · ', ISNULL(sc.Sec_Descripcion, N'')) AS Seccion,
           LEFT(r.Msg_Contenido, 120) AS Resumen,
           r.Msg_FechaEnvio AS FechaInicio,
           (SELECT COUNT(*) FROM app.tbMensajes x WHERE x.Msg_HiloId = r.Msg_Id AND x.EsEliminado = 0) AS Respuestas,
           ISNULL((SELECT MAX(x.Msg_FechaEnvio) FROM app.tbMensajes x WHERE (x.Msg_Id = r.Msg_Id OR x.Msg_HiloId = r.Msg_Id) AND x.EsEliminado = 0), r.Msg_FechaEnvio) AS UltimaFecha,
           (SELECT COUNT(*) FROM app.tbMensajes x WHERE x.Msg_HiloId = r.Msg_Id AND x.EsEliminado = 0 AND x.Msg_Origen = 'familia' AND x.Msg_Estado <> 'Leido') AS SinLeer,
           CASE WHEN EXISTS (SELECT 1 FROM app.tbMensajes x WHERE (x.Msg_Id = r.Msg_Id OR x.Msg_HiloId = r.Msg_Id) AND x.EsEliminado = 0 AND x.Msg_Origen = 'colegio' AND x.Msg_Estado = 'Leido')
                THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END AS LeidoPorFamilia,
           app.FN_NombreUsuario(NULLIF(r.UsuarioEnvia, 0)) AS Escribio
    FROM app.tbMensajes r
    JOIN app.tbAlumnos a ON a.Alu_Id = r.Alu_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
    LEFT JOIN app.tbSecciones sc ON sc.Sec_Id = a.Sec_Id
    WHERE r.Msg_HiloId IS NULL AND r.EsEliminado = 0
      AND (@Alu_Id IS NULL OR r.Alu_Id = @Alu_Id)
      AND (@SoloSinLeer = 0 OR EXISTS (SELECT 1 FROM app.tbMensajes x WHERE x.Msg_HiloId = r.Msg_Id AND x.EsEliminado = 0 AND x.Msg_Origen = 'familia' AND x.Msg_Estado <> 'Leido'))
    ORDER BY UltimaFecha DESC, r.Msg_Id DESC;
END
GO

-- Todos los mensajes de un hilo, en orden. @Marcar = 1: las respuestas de la familia quedan leídas.
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Hilo_Find
    @Msg_Id int,
    @Marcar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Raiz int = (SELECT COALESCE(Msg_HiloId, Msg_Id) FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0);
    IF @Raiz IS NULL RETURN;

    IF @Marcar = 1
        UPDATE app.tbMensajes SET Msg_Estado = 'Leido'
        WHERE Msg_HiloId = @Raiz AND Msg_Origen = 'familia' AND Msg_Estado <> 'Leido' AND EsEliminado = 0;

    SELECT m.Msg_Id, @Raiz AS Raiz, m.Msg_Asunto, m.Msg_Contenido, m.Msg_FechaEnvio, m.Msg_Estado, m.Msg_Origen, m.Alu_Id,
           app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           CASE WHEN m.Msg_Origen = 'familia' THEN ISNULL(app.FN_Portal_NombrePersona(e.Per_Id), N'Familia')
                ELSE ISNULL(app.FN_NombreUsuario(NULLIF(m.UsuarioEnvia, 0)), N'Colegio') END AS Autor,
           (SELECT COUNT(*) FROM app.tbAdjuntos d WHERE d.Adj_Entidad = 'Mensaje' AND d.Adj_EntidadId = m.Msg_Id AND d.Adj_EsActivo = 1) AS Adjuntos
    FROM app.tbMensajes m
    JOIN app.tbAlumnos a ON a.Alu_Id = m.Alu_Id
    LEFT JOIN app.tbEncargados e ON e.Enc_Id = m.Enc_Id
    WHERE (m.Msg_Id = @Raiz OR m.Msg_HiloId = @Raiz) AND m.EsEliminado = 0
    ORDER BY m.Msg_FechaEnvio, m.Msg_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Estudiantes_Hilo_Quitar
    @Msg_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Raiz int = (SELECT COALESCE(Msg_HiloId, Msg_Id) FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0);
    IF @Raiz IS NULL THROW 50266, N'La conversación ya no existe.', 1;
    UPDATE app.tbMensajes SET EsEliminado = 1 WHERE Msg_Id = @Raiz OR Msg_HiloId = @Raiz;
    SELECT CAST(1 AS bit) AS Ok;
END
GO

/* ---------------------------------------------------------------- Portal: mensajes */
CREATE OR ALTER PROCEDURE app.PR_Portal_Mensajes_List
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 RETURN;
    SELECT r.Msg_Id, r.Msg_Asunto, LEFT(r.Msg_Contenido, 140) AS Resumen,
           (SELECT COUNT(*) FROM app.tbMensajes x WHERE x.Msg_HiloId = r.Msg_Id AND x.EsEliminado = 0) AS Respuestas,
           ISNULL((SELECT MAX(x.Msg_FechaEnvio) FROM app.tbMensajes x WHERE (x.Msg_Id = r.Msg_Id OR x.Msg_HiloId = r.Msg_Id) AND x.EsEliminado = 0), r.Msg_FechaEnvio) AS UltimaFecha,
           (SELECT COUNT(*) FROM app.tbMensajes x WHERE (x.Msg_Id = r.Msg_Id OR x.Msg_HiloId = r.Msg_Id) AND x.EsEliminado = 0
                  AND x.Msg_Origen = 'colegio' AND x.Msg_Estado <> 'Leido') AS SinLeer
    FROM app.tbMensajes r
    WHERE r.Msg_HiloId IS NULL AND r.EsEliminado = 0 AND r.Alu_Id = @Alu_Id
    ORDER BY UltimaFecha DESC, r.Msg_Id DESC;
END
GO

-- Hilo completo para la familia; deja leídos los mensajes del colegio.
CREATE OR ALTER PROCEDURE app.PR_Portal_Mensaje_Hilo
    @Usu_Id int,
    @Msg_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Raiz int, @Alu int;
    SELECT @Raiz = COALESCE(Msg_HiloId, Msg_Id), @Alu = Alu_Id FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0;
    IF @Raiz IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu) = 0 RETURN;

    UPDATE app.tbMensajes SET Msg_Estado = 'Leido'
    WHERE (Msg_Id = @Raiz OR Msg_HiloId = @Raiz) AND Msg_Origen = 'colegio' AND Msg_Estado <> 'Leido' AND EsEliminado = 0;

    SELECT m.Msg_Id, @Raiz AS Raiz, m.Msg_Asunto, m.Msg_Contenido, m.Msg_FechaEnvio, m.Msg_Origen, m.Alu_Id,
           app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno,
           CASE WHEN m.Msg_Origen = 'familia' THEN ISNULL(app.FN_Portal_NombrePersona(e.Per_Id), N'Familia')
                ELSE N'Colegio' END AS Autor,
           CAST(CASE WHEN m.Msg_Origen = 'familia' AND m.Enc_Id = app.FN_Portal_Encargado(@Usu_Id) THEN 1 ELSE 0 END AS bit) AS EsMio
    FROM app.tbMensajes m
    JOIN app.tbAlumnos a ON a.Alu_Id = m.Alu_Id
    LEFT JOIN app.tbEncargados e ON e.Enc_Id = m.Enc_Id
    WHERE (m.Msg_Id = @Raiz OR m.Msg_HiloId = @Raiz) AND m.EsEliminado = 0
    ORDER BY m.Msg_FechaEnvio, m.Msg_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Portal_Mensaje_Responder
    @Usu_Id    int,
    @Msg_Id    int,
    @Contenido nvarchar(max)
AS
BEGIN
    SET NOCOUNT ON;
    SET @Contenido = LTRIM(RTRIM(ISNULL(@Contenido, N'')));
    DECLARE @Raiz int, @Alu int, @Enc int = app.FN_Portal_Encargado(@Usu_Id);
    SELECT @Raiz = COALESCE(Msg_HiloId, Msg_Id), @Alu = Alu_Id FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0;
    IF @Raiz IS NULL OR @Enc IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu) = 0
        THROW 50267, N'No encontramos esa conversación entre las de sus hijos.', 1;
    IF @Contenido = N'' THROW 50264, N'Escriba su respuesta.', 1;
    IF LEN(@Contenido) > 2000 THROW 50265, N'La respuesta admite hasta 2000 caracteres.', 1;
    -- Freno básico contra mensajes en ráfaga.
    IF (SELECT COUNT(*) FROM app.tbMensajes WHERE Enc_Id = @Enc AND Msg_Origen = 'familia' AND Msg_FechaEnvio > DATEADD(MINUTE, -10, app.FN_AhoraHonduras())) >= 10
        THROW 50268, N'Envió muchas respuestas seguidas. Espere unos minutos.', 1;

    INSERT INTO app.tbMensajes (Msg_Asunto, Msg_Contenido, Msg_FechaEnvio, Msg_Estado, Alu_Id, Enc_Id, UsuarioEnvia, EsEliminado, Msg_HiloId, Msg_Origen)
    SELECT m.Msg_Asunto, @Contenido, app.FN_AhoraHonduras(), 'Enviado', m.Alu_Id, @Enc, @Usu_Id, 0, @Raiz, 'familia'
    FROM app.tbMensajes m WHERE m.Msg_Id = @Raiz;
    SELECT CAST(1 AS bit) AS Ok, SCOPE_IDENTITY() AS Msg_Id;
END
GO

/* ---------------------------------------------------------------- Portal: adjuntos */
-- Adjuntos de los anuncios que la familia puede ver.
CREATE OR ALTER PROCEDURE app.PR_Portal_AnunciosAdjuntos
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #A (Anu_Id int, Anu_Titulo nvarchar(max), Anu_Contenido nvarchar(max), Anu_FechaPublicacion date, Anu_FechaExpiracion date,
                     Anu_Activo bit, EsVigente int, Anu_FechaRegistra datetime, PublicadoPor nvarchar(100), Anu_Tipo varchar(15),
                     TipoNombre nvarchar(100), Anu_EsUrgente bit, Silenciado bit);
    INSERT INTO #A EXEC app.PR_Portal_Anuncios @Usu_Id = @Usu_Id, @IncluirSilenciados = 1;

    SELECT d.Adj_Id, d.Adj_EntidadId AS Anu_Id, d.Adj_Nombre, d.Adj_Tamano, d.Adj_Tipo
    FROM app.tbAdjuntos d
    JOIN #A a ON a.Anu_Id = d.Adj_EntidadId
    WHERE d.Adj_Entidad = 'Anuncio' AND d.Adj_EsActivo = 1
    ORDER BY d.Adj_Id;
END
GO

-- Un adjunto de anuncio o de mensaje, solo si la familia tiene derecho a verlo.
CREATE OR ALTER PROCEDURE app.PR_Portal_AdjuntoFamilia
    @Usu_Id int,
    @Adj_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ent varchar(30), @EntId int;
    SELECT @Ent = Adj_Entidad, @EntId = Adj_EntidadId FROM app.tbAdjuntos WHERE Adj_Id = @Adj_Id AND Adj_EsActivo = 1;
    IF @Ent IS NULL RETURN;

    DECLARE @Puede bit = 0;
    IF @Ent = 'Anuncio'
    BEGIN
        CREATE TABLE #A (Anu_Id int, Anu_Titulo nvarchar(max), Anu_Contenido nvarchar(max), Anu_FechaPublicacion date, Anu_FechaExpiracion date,
                         Anu_Activo bit, EsVigente int, Anu_FechaRegistra datetime, PublicadoPor nvarchar(100), Anu_Tipo varchar(15),
                         TipoNombre nvarchar(100), Anu_EsUrgente bit, Silenciado bit);
        INSERT INTO #A EXEC app.PR_Portal_Anuncios @Usu_Id = @Usu_Id, @IncluirSilenciados = 1;
        IF EXISTS (SELECT 1 FROM #A WHERE Anu_Id = @EntId) SET @Puede = 1;
    END
    ELSE IF @Ent = 'Mensaje'
    BEGIN
        -- Solo adjuntos puestos por el colegio, en una conversación de un hijo de la cuenta.
        IF EXISTS (SELECT 1 FROM app.tbMensajes m
                   WHERE m.Msg_Id = @EntId AND m.EsEliminado = 0 AND m.Msg_Origen = 'colegio'
                     AND app.FN_Portal_PuedeVer(@Usu_Id, m.Alu_Id) = 1)
            SET @Puede = 1;
    END

    IF @Puede = 1
        SELECT Adj_Id, Adj_Nombre, Adj_Ruta, Adj_Tipo FROM app.tbAdjuntos WHERE Adj_Id = @Adj_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Portal_MensajeAdjuntos
    @Usu_Id int,
    @Msg_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Raiz int, @Alu int;
    SELECT @Raiz = COALESCE(Msg_HiloId, Msg_Id), @Alu = Alu_Id FROM app.tbMensajes WHERE Msg_Id = @Msg_Id AND EsEliminado = 0;
    IF @Raiz IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu) = 0 RETURN;

    SELECT d.Adj_Id, d.Adj_EntidadId AS Msg_Id, d.Adj_Nombre, d.Adj_Tamano, d.Adj_Tipo
    FROM app.tbAdjuntos d
    JOIN app.tbMensajes m ON m.Msg_Id = d.Adj_EntidadId AND m.EsEliminado = 0 AND m.Msg_Origen = 'colegio'
                         AND (m.Msg_Id = @Raiz OR m.Msg_HiloId = @Raiz)
    WHERE d.Adj_Entidad = 'Mensaje' AND d.Adj_EsActivo = 1
    ORDER BY d.Adj_Id;
END
GO

/* ---------------------------------------------------------------- Permisos */
-- Disciplina: el desglose se ve con "Casos de disciplina" (ya existe). La pantalla de mensajes
-- ya tiene su permiso ("Mensajes a Encargados"); se asegura que lo tengan admin, director y secretaria.
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES (N'Mensajes a Encargados', N'|admin|director|secretaria|');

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
