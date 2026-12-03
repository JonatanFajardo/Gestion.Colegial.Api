/* =============================================================================
   104 · Encuestas para las familias (portal de padres)

   Copiado de RosarioSIS (PortalPolls): una encuesta tiene preguntas de opción única o múltiple,
   se dirige a un público, tiene fechas, y se decide si la familia ve los resultados.
   Aquí se engancha al Centro de anuncios: mismo público (todas las familias / nivel / grado /
   sección) y mismo tipo de aviso (script 099), así que si la familia silenció ese tipo, la
   encuesta no se le recuerda en el Inicio del portal (sigue en la pestaña "Encuestas").

   Reglas decididas:
   - Se responde UNA vez por encargado (cada cuenta del portal). Si la encuesta es "por hijo"
     (ej. "¿Autoriza el paseo?") se responde una vez por encargado y por cada hijo.
   - Se puede cambiar la respuesta mientras la encuesta siga abierta.
   - La familia ve los resultados solo si la encuesta lo permite y ya respondió o ya cerró.
   - Estado: programada (aún no empieza) · abierta · cerrada (pasó la fecha o se cerró antes).
   - Una encuesta se edita o elimina solo mientras no tenga respuestas.

   Qué crea:
   - app.tbEncuestas, tbEncuestasPreguntas, tbEncuestasOpciones, tbEncuestasRespuestas,
     tbEncuestasRespuestasOpciones.
   - app.FN_Encuesta_Estado y app.FN_Encuesta_Cobertura (a qué alumnos alcanza y quién respondió).
   - Procedimientos PR_Encuestas_* (Secretaría/Dirección) y PR_Portal_Encuesta* (familia).
   - Pantalla "Encuestas" (admin, director, secretaria) en seguridad.tbPantallas.
   - Los errores de validación son THROW 50000 con el mensaje en español.
   Idempotente: se puede correr varias veces.
   ============================================================================= */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- ── Tablas ──
IF OBJECT_ID('app.tbEncuestas', 'U') IS NULL
CREATE TABLE app.tbEncuestas (
    Enq_Id               INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEncuestas PRIMARY KEY,
    Enq_Titulo           NVARCHAR(150)  NOT NULL,
    Enq_Descripcion      NVARCHAR(1000) NULL,
    Enq_Tipo             VARCHAR(15)    NOT NULL CONSTRAINT DF_tbEncuestas_Tipo DEFAULT ('general')
                         CONSTRAINT FK_tbEncuestas_Tipo REFERENCES app.tbTiposAviso (Tav_Codigo),
    Enq_NivId            INT NULL,
    Enq_CunId            INT NULL,
    Enq_SecId            INT NULL,
    Enq_FechaInicio      DATE NOT NULL,
    Enq_FechaCierre      DATE NOT NULL,
    Enq_PorHijo          BIT NOT NULL CONSTRAINT DF_tbEncuestas_PorHijo DEFAULT (0),
    Enq_MostrarResultados BIT NOT NULL CONSTRAINT DF_tbEncuestas_Mostrar DEFAULT (0),
    Enq_CerradaManual    BIT NOT NULL CONSTRAINT DF_tbEncuestas_Cerrada DEFAULT (0),
    Enq_FechaCerrada     DATETIME NULL,
    Enq_EsEliminado      BIT NOT NULL CONSTRAINT DF_tbEncuestas_Elim DEFAULT (0),
    Enq_UsuarioRegistra  INT NULL,
    Enq_FechaRegistra    DATETIME NOT NULL CONSTRAINT DF_tbEncuestas_FReg DEFAULT (GETDATE()),
    Enq_UsuarioModifica  INT NULL,
    Enq_FechaModifica    DATETIME NULL
);
GO

IF OBJECT_ID('app.tbEncuestasPreguntas', 'U') IS NULL
CREATE TABLE app.tbEncuestasPreguntas (
    Eqp_Id       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEncuestasPreguntas PRIMARY KEY,
    Enq_Id       INT NOT NULL CONSTRAINT FK_tbEncuestasPreguntas_Enq REFERENCES app.tbEncuestas (Enq_Id),
    Eqp_Texto    NVARCHAR(300) NOT NULL,
    Eqp_Multiple BIT NOT NULL CONSTRAINT DF_tbEncuestasPreguntas_Mult DEFAULT (0),
    Eqp_Orden    INT NOT NULL CONSTRAINT DF_tbEncuestasPreguntas_Ord DEFAULT (0)
);
GO

IF OBJECT_ID('app.tbEncuestasOpciones', 'U') IS NULL
CREATE TABLE app.tbEncuestasOpciones (
    Eqo_Id    INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEncuestasOpciones PRIMARY KEY,
    Eqp_Id    INT NOT NULL CONSTRAINT FK_tbEncuestasOpciones_Eqp REFERENCES app.tbEncuestasPreguntas (Eqp_Id),
    Eqo_Texto NVARCHAR(200) NOT NULL,
    Eqo_Orden INT NOT NULL CONSTRAINT DF_tbEncuestasOpciones_Ord DEFAULT (0)
);
GO

-- Una fila por encargado (y por hijo si la encuesta es "por hijo"; Alu_Id = 0 = toda la familia)
IF OBJECT_ID('app.tbEncuestasRespuestas', 'U') IS NULL
CREATE TABLE app.tbEncuestasRespuestas (
    Rsp_Id            INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbEncuestasRespuestas PRIMARY KEY,
    Enq_Id            INT NOT NULL CONSTRAINT FK_tbEncuestasRespuestas_Enq REFERENCES app.tbEncuestas (Enq_Id),
    Enc_Id            INT NOT NULL,
    Alu_Id            INT NOT NULL CONSTRAINT DF_tbEncuestasRespuestas_Alu DEFAULT (0),
    Usu_Id            INT NOT NULL,
    Rsp_FechaRegistra DATETIME NOT NULL CONSTRAINT DF_tbEncuestasRespuestas_FReg DEFAULT (GETDATE()),
    Rsp_FechaModifica DATETIME NULL,
    CONSTRAINT UQ_tbEncuestasRespuestas UNIQUE (Enq_Id, Enc_Id, Alu_Id)
);
GO

IF OBJECT_ID('app.tbEncuestasRespuestasOpciones', 'U') IS NULL
CREATE TABLE app.tbEncuestasRespuestasOpciones (
    Rsp_Id INT NOT NULL CONSTRAINT FK_tbEncuestasRespOpc_Rsp REFERENCES app.tbEncuestasRespuestas (Rsp_Id),
    Eqp_Id INT NOT NULL CONSTRAINT FK_tbEncuestasRespOpc_Eqp REFERENCES app.tbEncuestasPreguntas (Eqp_Id),
    Eqo_Id INT NOT NULL CONSTRAINT FK_tbEncuestasRespOpc_Eqo REFERENCES app.tbEncuestasOpciones (Eqo_Id),
    CONSTRAINT PK_tbEncuestasRespuestasOpciones PRIMARY KEY (Rsp_Id, Eqp_Id, Eqo_Id)
);
GO

-- ── Funciones ──
CREATE OR ALTER FUNCTION app.FN_Encuesta_Estado (@Inicio DATE, @Cierre DATE, @CerradaManual BIT)
RETURNS VARCHAR(10)
AS
BEGIN
    DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);
    RETURN CASE WHEN @CerradaManual = 1 OR @Hoy > @Cierre THEN 'cerrada'
                WHEN @Hoy < @Inicio THEN 'programada'
                ELSE 'abierta' END;
END
GO

-- Alumnos a los que llega la encuesta (no graduados, según su nivel/grado/sección) y si ya hubo respuesta
-- por su familia (encuesta por familia) o por él (encuesta por hijo).
CREATE OR ALTER FUNCTION app.FN_Encuesta_Cobertura (@Enq_Id INT)
RETURNS TABLE
AS RETURN
(
    SELECT a.Alu_Id, a.Per_Id, a.Niv_Id, a.Cun_Id, a.Sec_Id,
           x.Fecha AS FechaRespuesta,
           CAST(CASE WHEN x.Fecha IS NULL THEN 0 ELSE 1 END AS BIT) AS Respondio
    FROM app.tbEncuestas q
    INNER JOIN app.tbAlumnos a
            ON a.Est_Id <> 3
           AND (q.Enq_NivId IS NULL OR a.Niv_Id = q.Enq_NivId)
           AND (q.Enq_CunId IS NULL OR a.Cun_Id = q.Enq_CunId)
           AND (q.Enq_SecId IS NULL OR a.Sec_Id = q.Enq_SecId)
    OUTER APPLY (
        SELECT MAX(ISNULL(r.Rsp_FechaModifica, r.Rsp_FechaRegistra)) AS Fecha
        FROM app.tbEncuestasRespuestas r
        WHERE r.Enq_Id = q.Enq_Id
          AND ( (q.Enq_PorHijo = 1 AND r.Alu_Id = a.Alu_Id)
             OR (q.Enq_PorHijo = 0 AND EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos ea
                                                WHERE ea.Alu_Id = a.Alu_Id AND ea.Enc_Id = r.Enc_Id)) )
    ) x
    WHERE q.Enq_Id = @Enq_Id
);
GO

-- ── Opciones de los desplegables (nivel > grado > sección y tipo de aviso) ──
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Opciones
    @Tipo  VARCHAR(10),
    @Padre INT = NULL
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
    ELSE IF @Tipo = 'tipo'
        SELECT Tav_Codigo AS Codigo, Tav_Nombre AS Texto FROM app.tbTiposAviso
        WHERE Tav_Familias = 1 ORDER BY Tav_Orden;
    ELSE
        SELECT CAST(NULL AS INT) AS Id, CAST(NULL AS NVARCHAR(100)) AS Texto WHERE 1 = 0;
END
GO

-- ── Lista (Secretaría / Dirección) ──
CREATE OR ALTER PROCEDURE app.PR_Encuestas_List
AS
BEGIN
    SET NOCOUNT ON;
    SELECT q.Enq_Id, q.Enq_Titulo, q.Enq_Tipo, t.Tav_Nombre AS TipoNombre,
           q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_PorHijo, q.Enq_MostrarResultados,
           app.FN_Encuesta_Estado(q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_CerradaManual) AS Estado,
           CASE WHEN q.Enq_SecId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'') + N' sección ' + ISNULL(s.Sec_Descripcion, N'')
                WHEN q.Enq_CunId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'')
                WHEN q.Enq_NivId IS NOT NULL THEN ISNULL(niv.Niv_Descripcion, N'')
                ELSE N'Todas las familias' END AS PublicoTexto,
           (SELECT COUNT(*) FROM app.tbEncuestasPreguntas p WHERE p.Enq_Id = q.Enq_Id) AS Preguntas,
           (SELECT COUNT(*) FROM app.tbEncuestasRespuestas r WHERE r.Enq_Id = q.Enq_Id) AS Respuestas,
           (SELECT COUNT(*) FROM app.FN_Encuesta_Cobertura(q.Enq_Id)) AS Alumnos,
           (SELECT COUNT(*) FROM app.FN_Encuesta_Cobertura(q.Enq_Id) c WHERE c.Respondio = 1) AS AlumnosRespondidos
    FROM app.tbEncuestas q
    INNER JOIN app.tbTiposAviso t ON t.Tav_Codigo = q.Enq_Tipo
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = q.Enq_NivId
    LEFT JOIN app.tbCursosNiveles cun     ON cun.Cun_Id = q.Enq_CunId
    LEFT JOIN app.tbSecciones s           ON s.Sec_Id = q.Enq_SecId
    WHERE q.Enq_EsEliminado = 0
    ORDER BY CASE app.FN_Encuesta_Estado(q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_CerradaManual)
                  WHEN 'abierta' THEN 0 WHEN 'programada' THEN 1 ELSE 2 END,
             q.Enq_FechaCierre DESC, q.Enq_Id DESC;
END
GO

-- Una encuesta (para editar y para el encabezado de resultados)
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Find
    @Enq_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT q.Enq_Id, q.Enq_Titulo, q.Enq_Descripcion, q.Enq_Tipo, t.Tav_Nombre AS TipoNombre,
           q.Enq_NivId, q.Enq_CunId, q.Enq_SecId,
           q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_PorHijo, q.Enq_MostrarResultados, q.Enq_CerradaManual,
           app.FN_Encuesta_Estado(q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_CerradaManual) AS Estado,
           CASE WHEN q.Enq_SecId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'') + N' sección ' + ISNULL(s.Sec_Descripcion, N'')
                WHEN q.Enq_CunId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'')
                WHEN q.Enq_NivId IS NOT NULL THEN ISNULL(niv.Niv_Descripcion, N'')
                ELSE N'Todas las familias' END AS PublicoTexto,
           (SELECT COUNT(*) FROM app.tbEncuestasRespuestas r WHERE r.Enq_Id = q.Enq_Id) AS Respuestas
    FROM app.tbEncuestas q
    INNER JOIN app.tbTiposAviso t ON t.Tav_Codigo = q.Enq_Tipo
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = q.Enq_NivId
    LEFT JOIN app.tbCursosNiveles cun     ON cun.Cun_Id = q.Enq_CunId
    LEFT JOIN app.tbSecciones s           ON s.Sec_Id = q.Enq_SecId
    WHERE q.Enq_Id = @Enq_Id AND q.Enq_EsEliminado = 0;
END
GO

-- Preguntas con sus opciones (una fila por opción)
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Preguntas
    @Enq_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT p.Eqp_Id, p.Eqp_Texto, p.Eqp_Multiple, p.Eqp_Orden, o.Eqo_Id, o.Eqo_Texto, o.Eqo_Orden
    FROM app.tbEncuestasPreguntas p
    INNER JOIN app.tbEncuestasOpciones o ON o.Eqp_Id = p.Eqp_Id
    WHERE p.Enq_Id = @Enq_Id
    ORDER BY p.Eqp_Orden, p.Eqp_Id, o.Eqo_Orden, o.Eqo_Id;
END
GO

-- ── Crear / editar (solo sin respuestas). @Preguntas = [{"texto":"..","multiple":0,"opciones":["a","b"]}] ──
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Guardar
    @Enq_Id            INT = NULL,
    @Titulo            NVARCHAR(150),
    @Descripcion       NVARCHAR(1000) = NULL,
    @Tipo              VARCHAR(15),
    @NivId             INT = NULL,
    @CunId             INT = NULL,
    @SecId             INT = NULL,
    @FechaInicio       DATE,
    @FechaCierre       DATE,
    @PorHijo           BIT,
    @MostrarResultados BIT,
    @Preguntas         NVARCHAR(MAX),
    @Usuario           INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @Titulo = LTRIM(RTRIM(ISNULL(@Titulo, N'')));
    IF @Titulo = N'' THROW 50000, N'Escriba el título de la encuesta.', 1;
    IF @FechaInicio IS NULL OR @FechaCierre IS NULL THROW 50000, N'Elija la fecha de inicio y la de cierre.', 1;
    IF @FechaCierre < @FechaInicio THROW 50000, N'La fecha de cierre no puede ser antes de la de inicio.', 1;
    IF @Enq_Id IS NULL AND @FechaCierre < CAST(GETDATE() AS DATE) THROW 50000, N'La fecha de cierre ya pasó.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbTiposAviso WHERE Tav_Codigo = @Tipo AND Tav_Familias = 1)
        THROW 50000, N'El tipo de aviso no es válido.', 1;

    -- Cascada nivel > grado > sección
    IF @CunId IS NOT NULL AND @NivId IS NULL THROW 50000, N'Elija el nivel antes del grado.', 1;
    IF @SecId IS NOT NULL AND @CunId IS NULL THROW 50000, N'Elija el grado antes de la sección.', 1;
    IF @NivId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbNivelesEducativos WHERE Niv_Id = @NivId AND Niv_EsEliminado = 0)
        THROW 50000, N'El nivel elegido no existe.', 1;
    IF @CunId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbCursosNiveles WHERE Cun_Id = @CunId AND Cun_EsEliminado = 0 AND Niv_Id = @NivId)
        THROW 50000, N'El grado elegido no pertenece a ese nivel.', 1;
    IF @SecId IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbSecciones WHERE Sec_Id = @SecId AND Sec_EsEliminado = 0)
        THROW 50000, N'La sección elegida no existe.', 1;

    -- Preguntas
    IF ISJSON(@Preguntas) <> 1 THROW 50000, N'Agregue al menos una pregunta.', 1;
    CREATE TABLE #Preg (Orden INT NOT NULL, Texto NVARCHAR(300) NOT NULL, Multiple BIT NOT NULL, Opciones NVARCHAR(MAX) NOT NULL);
    INSERT INTO #Preg (Orden, Texto, Multiple, Opciones)
    SELECT CAST(j.[key] AS INT) + 1, LTRIM(RTRIM(ISNULL(p.Texto, N''))), ISNULL(p.Multiple, 0), ISNULL(p.Opciones, N'[]')
    FROM OPENJSON(@Preguntas) j
    CROSS APPLY OPENJSON(j.value) WITH (Texto NVARCHAR(300) '$.texto', Multiple BIT '$.multiple', Opciones NVARCHAR(MAX) '$.opciones' AS JSON) p;

    IF NOT EXISTS (SELECT 1 FROM #Preg) THROW 50000, N'Agregue al menos una pregunta.', 1;
    IF (SELECT COUNT(*) FROM #Preg) > 10 THROW 50000, N'Una encuesta puede tener hasta 10 preguntas.', 1;
    IF EXISTS (SELECT 1 FROM #Preg WHERE Texto = N'') THROW 50000, N'Todas las preguntas necesitan su texto.', 1;

    CREATE TABLE #Opc (PregOrden INT NOT NULL, Orden INT NOT NULL, Texto NVARCHAR(200) NOT NULL);
    INSERT INTO #Opc (PregOrden, Orden, Texto)
    SELECT p.Orden, CAST(o.[key] AS INT) + 1, LTRIM(RTRIM(ISNULL(o.value, N'')))
    FROM #Preg p CROSS APPLY OPENJSON(p.Opciones) o;

    IF EXISTS (SELECT 1 FROM #Opc WHERE Texto = N'') THROW 50000, N'Hay una opción vacía. Escriba su texto o quítela.', 1;
    IF EXISTS (SELECT 1 FROM #Preg p WHERE (SELECT COUNT(*) FROM #Opc o WHERE o.PregOrden = p.Orden) < 2)
        THROW 50000, N'Cada pregunta necesita al menos 2 opciones.', 1;
    IF EXISTS (SELECT 1 FROM #Preg p WHERE (SELECT COUNT(*) FROM #Opc o WHERE o.PregOrden = p.Orden) > 10)
        THROW 50000, N'Cada pregunta puede tener hasta 10 opciones.', 1;
    IF EXISTS (SELECT 1 FROM #Opc GROUP BY PregOrden, Texto HAVING COUNT(*) > 1)
        THROW 50000, N'Hay opciones repetidas en una pregunta.', 1;

    -- Al editar: debe existir y no tener respuestas (se revisa antes de abrir la transacción)
    IF @Enq_Id IS NOT NULL
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0)
            THROW 50000, N'La encuesta no existe.', 1;
        IF EXISTS (SELECT 1 FROM app.tbEncuestasRespuestas WHERE Enq_Id = @Enq_Id)
            THROW 50000, N'Esta encuesta ya tiene respuestas y no se puede editar. Ciérrela y cree otra si necesita cambios.', 1;
    END

    BEGIN TRAN;

    IF @Enq_Id IS NULL
    BEGIN
        INSERT INTO app.tbEncuestas (Enq_Titulo, Enq_Descripcion, Enq_Tipo, Enq_NivId, Enq_CunId, Enq_SecId,
               Enq_FechaInicio, Enq_FechaCierre, Enq_PorHijo, Enq_MostrarResultados, Enq_UsuarioRegistra)
        VALUES (@Titulo, NULLIF(LTRIM(RTRIM(@Descripcion)), N''), @Tipo, @NivId, @CunId, @SecId,
                @FechaInicio, @FechaCierre, @PorHijo, @MostrarResultados, @Usuario);
        SET @Enq_Id = CAST(SCOPE_IDENTITY() AS INT);
    END
    ELSE
    BEGIN
        UPDATE app.tbEncuestas
        SET Enq_Titulo = @Titulo, Enq_Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N''), Enq_Tipo = @Tipo,
            Enq_NivId = @NivId, Enq_CunId = @CunId, Enq_SecId = @SecId,
            Enq_FechaInicio = @FechaInicio, Enq_FechaCierre = @FechaCierre,
            Enq_PorHijo = @PorHijo, Enq_MostrarResultados = @MostrarResultados,
            Enq_UsuarioModifica = @Usuario, Enq_FechaModifica = GETDATE()
        WHERE Enq_Id = @Enq_Id;

        DELETE o FROM app.tbEncuestasOpciones o INNER JOIN app.tbEncuestasPreguntas p ON p.Eqp_Id = o.Eqp_Id WHERE p.Enq_Id = @Enq_Id;
        DELETE FROM app.tbEncuestasPreguntas WHERE Enq_Id = @Enq_Id;
    END

    -- Preguntas y opciones en orden
    DECLARE @Orden INT, @EqpId INT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT Orden FROM #Preg ORDER BY Orden;
    OPEN c; FETCH NEXT FROM c INTO @Orden;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        INSERT INTO app.tbEncuestasPreguntas (Enq_Id, Eqp_Texto, Eqp_Multiple, Eqp_Orden)
        SELECT @Enq_Id, Texto, Multiple, Orden FROM #Preg WHERE Orden = @Orden;
        SET @EqpId = CAST(SCOPE_IDENTITY() AS INT);
        INSERT INTO app.tbEncuestasOpciones (Eqp_Id, Eqo_Texto, Eqo_Orden)
        SELECT @EqpId, Texto, Orden FROM #Opc WHERE PregOrden = @Orden ORDER BY Orden;
        FETCH NEXT FROM c INTO @Orden;
    END
    CLOSE c; DEALLOCATE c;

    COMMIT;

    SELECT Enq_Id AS Id, app.FN_Encuesta_Estado(Enq_FechaInicio, Enq_FechaCierre, Enq_CerradaManual) AS Estado
    FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id;
END
GO

-- Cerrar antes de tiempo
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Cerrar
    @Enq_Id  INT,
    @Usuario INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Estado VARCHAR(10);
    SELECT @Estado = app.FN_Encuesta_Estado(Enq_FechaInicio, Enq_FechaCierre, Enq_CerradaManual)
    FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0;
    IF @Estado IS NULL THROW 50000, N'La encuesta no existe.', 1;
    IF @Estado = 'cerrada' THROW 50000, N'La encuesta ya está cerrada.', 1;

    UPDATE app.tbEncuestas
    SET Enq_CerradaManual = 1, Enq_FechaCerrada = GETDATE(), Enq_UsuarioModifica = @Usuario, Enq_FechaModifica = GETDATE()
    WHERE Enq_Id = @Enq_Id;

    SELECT @Enq_Id AS Id, CAST('cerrada' AS VARCHAR(10)) AS Estado;
END
GO

-- Volver a abrir una encuesta cerrada antes de tiempo (si su fecha de cierre todavía no pasó)
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Reabrir
    @Enq_Id  INT,
    @Usuario INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Cierre DATE, @Manual BIT;
    SELECT @Cierre = Enq_FechaCierre, @Manual = Enq_CerradaManual FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0;
    IF @Cierre IS NULL THROW 50000, N'La encuesta no existe.', 1;
    IF @Manual = 0 THROW 50000, N'La encuesta no se cerró antes de tiempo. Si ya pasó su fecha, cree otra encuesta.', 1;
    IF @Cierre < CAST(GETDATE() AS DATE) THROW 50000, N'La fecha de cierre ya pasó. Cree otra encuesta.', 1;

    UPDATE app.tbEncuestas
    SET Enq_CerradaManual = 0, Enq_FechaCerrada = NULL, Enq_UsuarioModifica = @Usuario, Enq_FechaModifica = GETDATE()
    WHERE Enq_Id = @Enq_Id;

    SELECT @Enq_Id AS Id, app.FN_Encuesta_Estado(Enq_FechaInicio, Enq_FechaCierre, 0) AS Estado FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id;
END
GO

-- Eliminar (solo sin respuestas)
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Eliminar
    @Enq_Id  INT,
    @Usuario INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0)
        THROW 50000, N'La encuesta no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbEncuestasRespuestas WHERE Enq_Id = @Enq_Id)
        THROW 50000, N'Esta encuesta ya tiene respuestas y no se puede eliminar. Ciérrela para que no reciba más.', 1;

    UPDATE app.tbEncuestas SET Enq_EsEliminado = 1, Enq_UsuarioModifica = @Usuario, Enq_FechaModifica = GETDATE()
    WHERE Enq_Id = @Enq_Id;

    SELECT @Enq_Id AS Id, CAST('eliminada' AS VARCHAR(10)) AS Estado;
END
GO

-- ── Resultados: votos por opción ──
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Resultados
    @Enq_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Total INT = (SELECT COUNT(*) FROM app.tbEncuestasRespuestas WHERE Enq_Id = @Enq_Id);
    SELECT p.Eqp_Id, p.Eqp_Texto, p.Eqp_Multiple, p.Eqp_Orden, o.Eqo_Id, o.Eqo_Texto, o.Eqo_Orden,
           (SELECT COUNT(*) FROM app.tbEncuestasRespuestasOpciones ro WHERE ro.Eqo_Id = o.Eqo_Id) AS Votos,
           @Total AS Respondieron
    FROM app.tbEncuestasPreguntas p
    INNER JOIN app.tbEncuestasOpciones o ON o.Eqp_Id = p.Eqp_Id
    WHERE p.Enq_Id = @Enq_Id
    ORDER BY p.Eqp_Orden, p.Eqp_Id, o.Eqo_Orden, o.Eqo_Id;
END
GO

-- ── Seguimiento: una fila por alumno al que llega la encuesta (quién respondió y quién falta) ──
CREATE OR ALTER PROCEDURE app.PR_Encuestas_Seguimiento
    @Enq_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Alu_Id,
           app.FN_Portal_NombrePersona(c.Per_Id) AS Alumno,
           niv.Niv_Descripcion AS Nivel,
           cun.Cun_Descripcion AS Grado,
           ISNULL(s.Sec_Descripcion, N'') AS Seccion,
           ISNULL((SELECT STRING_AGG(app.FN_Portal_NombrePersona(e.Per_Id), N', ')
                   FROM app.tbEncargados_tbAlumnos ea
                   INNER JOIN app.tbEncargados e ON e.Enc_Id = ea.Enc_Id
                   WHERE ea.Alu_Id = c.Alu_Id), N'Sin encargado') AS Encargados,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos ea
                                  INNER JOIN seguridad.tbUsuariosEncargados ue ON ue.Enc_Id = ea.Enc_Id
                                  INNER JOIN seguridad.tbUsuarios u ON u.Usu_Id = ue.Usu_Id
                                  WHERE ea.Alu_Id = c.Alu_Id AND u.Usu_EsActivo = 1
                                    AND ISNULL(u.Usu_Suspendido, 0) = 0 AND ISNULL(u.Usu_EsEliminado, 0) = 0)
                     THEN 1 ELSE 0 END AS BIT) AS TienePortal,
           c.Respondio,
           c.FechaRespuesta
    FROM app.FN_Encuesta_Cobertura(@Enq_Id) c
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = c.Niv_Id
    LEFT JOIN app.tbCursosNiveles cun     ON cun.Cun_Id = c.Cun_Id
    LEFT JOIN app.tbSecciones s           ON s.Sec_Id = c.Sec_Id
    ORDER BY c.Niv_Id, cun.Cun_Orden, s.Sec_Descripcion, Alumno;
END
GO

-- ── Portal: encuestas que le tocan a esta familia ──
-- @Alu_Id: hijo elegido en el portal (NULL = todos, para el Inicio).
-- Pendientes: cuántas respuestas faltan (encuesta por familia: 0 o 1; por hijo: hijos sin responder).
-- @IncluirSilenciados = 0 oculta las encuestas cuyo tipo de aviso la familia silenció (para el Inicio).
CREATE OR ALTER PROCEDURE app.PR_Portal_Encuestas
    @Usu_Id INT,
    @Alu_Id INT = NULL,
    @IncluirSilenciados BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Enc_Id INT = app.FN_Portal_Encargado(@Usu_Id);
    DECLARE @Hoy DATE = CAST(GETDATE() AS DATE);

    SELECT * FROM (
        SELECT q.Enq_Id, q.Enq_Titulo, q.Enq_Descripcion, q.Enq_Tipo, t.Tav_Nombre AS TipoNombre,
               q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_PorHijo, q.Enq_MostrarResultados,
               app.FN_Encuesta_Estado(q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_CerradaManual) AS Estado,
               CASE WHEN q.Enq_PorHijo = 1 THEN
                        (SELECT COUNT(*) FROM app.tbEncargados_tbAlumnos ea
                         INNER JOIN app.FN_Encuesta_Cobertura(q.Enq_Id) c ON c.Alu_Id = ea.Alu_Id
                         WHERE ea.Enc_Id = @Enc_Id AND (@Alu_Id IS NULL OR ea.Alu_Id = @Alu_Id)
                           AND NOT EXISTS (SELECT 1 FROM app.tbEncuestasRespuestas r
                                           WHERE r.Enq_Id = q.Enq_Id AND r.Enc_Id = @Enc_Id AND r.Alu_Id = ea.Alu_Id))
                    ELSE CASE WHEN EXISTS (SELECT 1 FROM app.tbEncuestasRespuestas r
                                           WHERE r.Enq_Id = q.Enq_Id AND r.Enc_Id = @Enc_Id AND r.Alu_Id = 0) THEN 0 ELSE 1 END
               END AS Pendientes,
               (SELECT MAX(ISNULL(r.Rsp_FechaModifica, r.Rsp_FechaRegistra)) FROM app.tbEncuestasRespuestas r
                WHERE r.Enq_Id = q.Enq_Id AND r.Enc_Id = @Enc_Id
                  AND (q.Enq_PorHijo = 0 OR @Alu_Id IS NULL OR r.Alu_Id = @Alu_Id)) AS FechaRespuesta,
               CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbPreferenciasAviso p
                                      WHERE p.Usu_Id = @Usu_Id AND p.Tav_Codigo = q.Enq_Tipo AND p.Pre_EnApp = 0)
                         THEN 1 ELSE 0 END AS BIT) AS Silenciado
        FROM app.tbEncuestas q
        INNER JOIN app.tbTiposAviso t ON t.Tav_Codigo = q.Enq_Tipo
        WHERE @Enc_Id IS NOT NULL
          AND q.Enq_EsEliminado = 0
          AND q.Enq_FechaInicio <= @Hoy
          -- abiertas, o cerradas hace menos de 30 días
          AND (app.FN_Encuesta_Estado(q.Enq_FechaInicio, q.Enq_FechaCierre, q.Enq_CerradaManual) = 'abierta'
               OR ISNULL(q.Enq_FechaCerrada, CAST(q.Enq_FechaCierre AS DATETIME)) >= DATEADD(DAY, -30, GETDATE()))
          -- alcanza al hijo elegido o a algún hijo del encargado
          AND EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos ea
                      INNER JOIN app.FN_Encuesta_Cobertura(q.Enq_Id) c ON c.Alu_Id = ea.Alu_Id
                      WHERE ea.Enc_Id = @Enc_Id AND (@Alu_Id IS NULL OR ea.Alu_Id = @Alu_Id))
    ) z
    WHERE @IncluirSilenciados = 1 OR z.Silenciado = 0
    ORDER BY CASE z.Estado WHEN 'abierta' THEN 0 ELSE 1 END, z.Enq_FechaCierre, z.Enq_Id DESC;
END
GO

-- ── Portal: una encuesta con lo que marcó esta familia (y los resultados si se permiten) ──
CREATE OR ALTER PROCEDURE app.PR_Portal_EncuestaDetalle
    @Usu_Id INT,
    @Enq_Id INT,
    @Alu_Id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Enc_Id INT = app.FN_Portal_Encargado(@Usu_Id);
    DECLARE @PorHijo BIT, @Mostrar BIT, @Estado VARCHAR(10);
    SELECT @PorHijo = Enq_PorHijo, @Mostrar = Enq_MostrarResultados,
           @Estado = app.FN_Encuesta_Estado(Enq_FechaInicio, Enq_FechaCierre, Enq_CerradaManual)
    FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0 AND Enq_FechaInicio <= CAST(GETDATE() AS DATE);

    -- Solo si la encuesta le toca (algún hijo suyo está en su público)
    IF @Enc_Id IS NULL OR @Estado IS NULL OR NOT EXISTS (
            SELECT 1 FROM app.tbEncargados_tbAlumnos ea
            INNER JOIN app.FN_Encuesta_Cobertura(@Enq_Id) c ON c.Alu_Id = ea.Alu_Id
            WHERE ea.Enc_Id = @Enc_Id AND (@PorHijo = 0 OR @Alu_Id IS NULL OR ea.Alu_Id = @Alu_Id))
        RETURN;

    DECLARE @AluRsp INT = CASE WHEN @PorHijo = 1 THEN ISNULL(@Alu_Id, 0) ELSE 0 END;
    DECLARE @RspId INT = (SELECT Rsp_Id FROM app.tbEncuestasRespuestas WHERE Enq_Id = @Enq_Id AND Enc_Id = @Enc_Id AND Alu_Id = @AluRsp);
    DECLARE @Ver BIT = CASE WHEN @Mostrar = 1 AND (@RspId IS NOT NULL OR @Estado = 'cerrada') THEN 1 ELSE 0 END;
    DECLARE @Total INT = (SELECT COUNT(*) FROM app.tbEncuestasRespuestas WHERE Enq_Id = @Enq_Id);

    SELECT p.Eqp_Id, p.Eqp_Texto, p.Eqp_Multiple, o.Eqo_Id, o.Eqo_Texto,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbEncuestasRespuestasOpciones ro WHERE ro.Rsp_Id = @RspId AND ro.Eqo_Id = o.Eqo_Id)
                     THEN 1 ELSE 0 END AS BIT) AS Elegida,
           CASE WHEN @Ver = 1 THEN (SELECT COUNT(*) FROM app.tbEncuestasRespuestasOpciones ro WHERE ro.Eqo_Id = o.Eqo_Id) END AS Votos,
           CASE WHEN @Ver = 1 THEN @Total END AS Respondieron
    FROM app.tbEncuestasPreguntas p
    INNER JOIN app.tbEncuestasOpciones o ON o.Eqp_Id = p.Eqp_Id
    WHERE p.Enq_Id = @Enq_Id
    ORDER BY p.Eqp_Orden, p.Eqp_Id, o.Eqo_Orden, o.Eqo_Id;
END
GO

-- ── Portal: responder (o cambiar la respuesta). @Respuestas = [{"p":<pregunta>,"o":<opción>}, ...] ──
CREATE OR ALTER PROCEDURE app.PR_Portal_EncuestaResponder
    @Usu_Id     INT,
    @Enq_Id     INT,
    @Alu_Id     INT = NULL,
    @Respuestas NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Enc_Id INT = app.FN_Portal_Encargado(@Usu_Id);
    IF @Enc_Id IS NULL THROW 50000, N'Su cuenta no está ligada a un encargado.', 1;

    DECLARE @PorHijo BIT, @Estado VARCHAR(10);
    SELECT @PorHijo = Enq_PorHijo, @Estado = app.FN_Encuesta_Estado(Enq_FechaInicio, Enq_FechaCierre, Enq_CerradaManual)
    FROM app.tbEncuestas WHERE Enq_Id = @Enq_Id AND Enq_EsEliminado = 0;
    IF @Estado IS NULL OR @Estado = 'programada' THROW 50000, N'Esa encuesta no está disponible.', 1;
    IF @Estado = 'cerrada' THROW 50000, N'Esta encuesta ya cerró. Ya no se puede responder ni cambiar la respuesta.', 1;

    -- Debe tocarle: el hijo (si es por hijo) o algún hijo suyo dentro del público
    IF @PorHijo = 1
    BEGIN
        IF @Alu_Id IS NULL OR @Alu_Id <= 0 THROW 50000, N'Elija el hijo para esta encuesta.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos ea
                       INNER JOIN app.FN_Encuesta_Cobertura(@Enq_Id) c ON c.Alu_Id = ea.Alu_Id
                       WHERE ea.Enc_Id = @Enc_Id AND ea.Alu_Id = @Alu_Id)
            THROW 50000, N'Esta encuesta no es para ese alumno.', 1;
    END
    ELSE
    BEGIN
        SET @Alu_Id = 0;
        IF NOT EXISTS (SELECT 1 FROM app.tbEncargados_tbAlumnos ea
                       INNER JOIN app.FN_Encuesta_Cobertura(@Enq_Id) c ON c.Alu_Id = ea.Alu_Id
                       WHERE ea.Enc_Id = @Enc_Id)
            THROW 50000, N'Esta encuesta no es para su familia.', 1;
    END

    IF ISJSON(@Respuestas) <> 1 THROW 50000, N'Conteste las preguntas.', 1;
    CREATE TABLE #R (Eqp_Id INT NOT NULL, Eqo_Id INT NOT NULL, PRIMARY KEY (Eqp_Id, Eqo_Id));
    INSERT INTO #R (Eqp_Id, Eqo_Id)
    SELECT DISTINCT p, o FROM OPENJSON(@Respuestas) WITH (p INT '$.p', o INT '$.o') WHERE p IS NOT NULL AND o IS NOT NULL;

    -- Cada opción debe ser de su pregunta y la pregunta de esta encuesta
    IF EXISTS (SELECT 1 FROM #R r
               WHERE NOT EXISTS (SELECT 1 FROM app.tbEncuestasOpciones o
                                 INNER JOIN app.tbEncuestasPreguntas p ON p.Eqp_Id = o.Eqp_Id
                                 WHERE o.Eqo_Id = r.Eqo_Id AND o.Eqp_Id = r.Eqp_Id AND p.Enq_Id = @Enq_Id))
        THROW 50000, N'Una de las respuestas no es válida. Actualice la página e intente de nuevo.', 1;
    -- Todas las preguntas se contestan; las de opción única llevan exactamente una
    IF EXISTS (SELECT 1 FROM app.tbEncuestasPreguntas p WHERE p.Enq_Id = @Enq_Id
               AND NOT EXISTS (SELECT 1 FROM #R r WHERE r.Eqp_Id = p.Eqp_Id))
        THROW 50000, N'Falta contestar una pregunta. Todas son obligatorias.', 1;
    IF EXISTS (SELECT 1 FROM app.tbEncuestasPreguntas p WHERE p.Enq_Id = @Enq_Id AND p.Eqp_Multiple = 0
               AND (SELECT COUNT(*) FROM #R r WHERE r.Eqp_Id = p.Eqp_Id) <> 1)
        THROW 50000, N'En las preguntas de una sola opción elija solo una.', 1;

    DECLARE @RspId INT;
    BEGIN TRAN;
    SELECT @RspId = Rsp_Id FROM app.tbEncuestasRespuestas WITH (UPDLOCK, HOLDLOCK)
    WHERE Enq_Id = @Enq_Id AND Enc_Id = @Enc_Id AND Alu_Id = @Alu_Id;
    IF @RspId IS NULL
    BEGIN
        INSERT INTO app.tbEncuestasRespuestas (Enq_Id, Enc_Id, Alu_Id, Usu_Id) VALUES (@Enq_Id, @Enc_Id, @Alu_Id, @Usu_Id);
        SET @RspId = CAST(SCOPE_IDENTITY() AS INT);
    END
    ELSE
    BEGIN
        DELETE FROM app.tbEncuestasRespuestasOpciones WHERE Rsp_Id = @RspId;
        UPDATE app.tbEncuestasRespuestas SET Rsp_FechaModifica = GETDATE(), Usu_Id = @Usu_Id WHERE Rsp_Id = @RspId;
    END
    INSERT INTO app.tbEncuestasRespuestasOpciones (Rsp_Id, Eqp_Id, Eqo_Id) SELECT @RspId, Eqp_Id, Eqo_Id FROM #R;
    COMMIT;

    SELECT @RspId AS Id, CAST('respondida' AS VARCHAR(10)) AS Estado;
END
GO

-- ── Permiso de la pantalla "Encuestas" ──
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES (N'Encuestas', N'|admin|director|secretaria|');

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
