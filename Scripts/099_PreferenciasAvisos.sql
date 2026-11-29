/* =============================================================================
   099 · Preferencias de avisos (qué avisos le llegan a cada persona)

   Copiado de Skuul (preferencias de avisos), pero adaptado a como llegan los avisos aquí:
   el sistema NO envía correos, los avisos se ven dentro del sistema:
     - Familias: "Inicio" y "Anuncios" del portal de padres.
     - Personal: bandeja de Notificaciones.
   Cada persona elige QUÉ TIPOS de aviso quiere ver. Lo urgente llega siempre:
     - Anuncios marcados "Urgente" por el colegio.
     - Notificaciones de tipo Alerta (A) o Error (E).

   Qué crea:
   - app.tbTiposAviso: catálogo de tipos (general, académico, cobros, actividades, horarios) y a quién aplica.
   - app.tbAnuncios.Anu_Tipo (por defecto 'general') y Anu_EsUrgente (por defecto 0).
   - app.tbPreferenciasAviso: una fila por persona y tipo que cambió. Sin fila = lo recibe.
     Pre_Correo queda listo para cuando el colegio active el envío de correos (hoy siempre 0, sin efecto).
   - app.FN_Aviso_CategoriaNotificacion: tipo de una notificación según a dónde lleva (no hay que tocar
     los SP que las crean).
   - Procedimientos nuevos: PR_PreferenciasAviso_List / _Guardar / _Resumen.
   - Procedimientos que cambian (misma firma + parámetro opcional al final, mismo comportamiento si no se usa):
     PR_Portal_Anuncios, PR_tbNotificaciones_ListByUsuario, PR_CentroAnuncios_List, PR_CentroAnuncios_Insert.
   - Error 50099: tipo de aviso no válido.
   Sin pantallas nuevas: se usan "Mi perfil" (personal), "Portal de padres" (familias) y
   "Centro de anuncios" (resumen: admin y director).
   Idempotente: se puede correr varias veces.
   ============================================================================= */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- ── Tipos de aviso ──
IF OBJECT_ID('app.tbTiposAviso', 'U') IS NULL
CREATE TABLE app.tbTiposAviso (
    Tav_Codigo      VARCHAR(15)   NOT NULL CONSTRAINT PK_tbTiposAviso PRIMARY KEY,
    Tav_Nombre      NVARCHAR(60)  NOT NULL,
    Tav_Descripcion NVARCHAR(200) NOT NULL,
    Tav_Familias    BIT           NOT NULL CONSTRAINT DF_tbTiposAviso_Fam DEFAULT (1),
    Tav_Personal    BIT           NOT NULL CONSTRAINT DF_tbTiposAviso_Per DEFAULT (1),
    Tav_Orden       INT           NOT NULL CONSTRAINT DF_tbTiposAviso_Ord DEFAULT (0)
);
GO

MERGE app.tbTiposAviso AS t
USING (VALUES
    ('general',    N'Avisos generales',      N'Comunicados del colegio que no son de otro tipo.',                         1, 1, 1),
    ('academico',  N'Académico',             N'Notas, tareas, boletines, planes de apoyo y todo lo de clases.',           1, 1, 2),
    ('cobros',     N'Cobros y pagos',        N'Fechas de pago, mensualidades, recibos y cuentas pendientes.',            1, 0, 3),
    ('actividades',N'Actividades y eventos', N'Reuniones, fiestas, paseos y actos del calendario escolar.',               1, 0, 4),
    ('horarios',   N'Horarios y clases',     N'Cambios de horario y clases que le toca cubrir.',                          0, 1, 5)
) AS s (Codigo, Nombre, Descripcion, Familias, Personal, Orden)
ON t.Tav_Codigo = s.Codigo
WHEN NOT MATCHED THEN
    INSERT (Tav_Codigo, Tav_Nombre, Tav_Descripcion, Tav_Familias, Tav_Personal, Tav_Orden)
    VALUES (s.Codigo, s.Nombre, s.Descripcion, s.Familias, s.Personal, s.Orden);
GO

-- ── Anuncios: tipo y urgente (los que ya existían quedan como "general", no urgentes) ──
IF COL_LENGTH('app.tbAnuncios', 'Anu_Tipo') IS NULL
    EXEC('ALTER TABLE app.tbAnuncios ADD
            Anu_Tipo      VARCHAR(15) NOT NULL CONSTRAINT DF_tbAnuncios_Tipo DEFAULT (''general''),
            Anu_EsUrgente BIT         NOT NULL CONSTRAINT DF_tbAnuncios_Urgente DEFAULT (0)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_tbAnuncios_TipoAviso')
    EXEC('ALTER TABLE app.tbAnuncios ADD CONSTRAINT FK_tbAnuncios_TipoAviso FOREIGN KEY (Anu_Tipo) REFERENCES app.tbTiposAviso (Tav_Codigo)');
GO

-- ── Preferencias por persona ──
IF OBJECT_ID('app.tbPreferenciasAviso', 'U') IS NULL
CREATE TABLE app.tbPreferenciasAviso (
    Pre_Id            INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPreferenciasAviso PRIMARY KEY,
    Usu_Id            INT         NOT NULL CONSTRAINT FK_tbPreferenciasAviso_Usu REFERENCES seguridad.tbUsuarios (Usu_Id),
    Tav_Codigo        VARCHAR(15) NOT NULL CONSTRAINT FK_tbPreferenciasAviso_Tav REFERENCES app.tbTiposAviso (Tav_Codigo),
    Pre_EnApp         BIT         NOT NULL CONSTRAINT DF_tbPreferenciasAviso_App DEFAULT (1),
    Pre_Correo        BIT         NOT NULL CONSTRAINT DF_tbPreferenciasAviso_Cor DEFAULT (0),
    Pre_FechaModifica DATETIME    NOT NULL CONSTRAINT DF_tbPreferenciasAviso_Fec DEFAULT (GETDATE()),
    CONSTRAINT UQ_tbPreferenciasAviso UNIQUE (Usu_Id, Tav_Codigo)
);
GO

-- ── Tipo de una notificación según a dónde lleva ──
CREATE OR ALTER FUNCTION app.FN_Aviso_CategoriaNotificacion (@Url VARCHAR(200))
RETURNS VARCHAR(15)
AS
BEGIN
    RETURN CASE
        WHEN @Url LIKE '/Sustituciones%' OR @Url LIKE '/Horarios%' OR @Url LIKE '/VisorHorarios%' THEN 'horarios'
        WHEN @Url LIKE '/PlanesApoyo%' OR @Url LIKE '/Notas%' OR @Url LIKE '/CuadernoNotas%'
             OR @Url LIKE '/Tareas%' OR @Url LIKE '/PlanClases%' OR @Url LIKE '/Boletin%' THEN 'academico'
        ELSE 'general' END;
END
GO

-- ── Opciones de la persona: solo los tipos que aplican a su audiencia ──
CREATE OR ALTER PROCEDURE app.PR_PreferenciasAviso_List
    @Usu_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @EsFamilia BIT = CASE WHEN EXISTS (SELECT 1 FROM seguridad.tbUsuarios WHERE Usu_Id = @Usu_Id AND Rol_Id = 1008) THEN 1 ELSE 0 END;

    SELECT t.Tav_Codigo, t.Tav_Nombre, t.Tav_Descripcion,
           CAST(ISNULL(p.Pre_EnApp, 1)  AS BIT) AS Pre_EnApp,
           CAST(ISNULL(p.Pre_Correo, 0) AS BIT) AS Pre_Correo
    FROM app.tbTiposAviso t
    LEFT JOIN app.tbPreferenciasAviso p ON p.Tav_Codigo = t.Tav_Codigo AND p.Usu_Id = @Usu_Id
    WHERE (@EsFamilia = 1 AND t.Tav_Familias = 1) OR (@EsFamilia = 0 AND t.Tav_Personal = 1)
    ORDER BY t.Tav_Orden;
END
GO

-- ── Guardar: llega la lista de tipos que la persona NO quiere ver (separados por coma) ──
CREATE OR ALTER PROCEDURE app.PR_PreferenciasAviso_Guardar
    @Usu_Id      INT,
    @Silenciados VARCHAR(200) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @EsFamilia BIT = CASE WHEN EXISTS (SELECT 1 FROM seguridad.tbUsuarios WHERE Usu_Id = @Usu_Id AND Rol_Id = 1008) THEN 1 ELSE 0 END;

    DECLARE @Pedidos TABLE (Codigo VARCHAR(15) PRIMARY KEY);
    INSERT INTO @Pedidos (Codigo)
    SELECT DISTINCT LTRIM(RTRIM(value)) FROM STRING_SPLIT(ISNULL(@Silenciados, ''), ',') WHERE LTRIM(RTRIM(value)) <> '';

    -- Cada tipo pedido tiene que existir y aplicar a la audiencia de la persona
    IF EXISTS (SELECT 1 FROM @Pedidos x
               WHERE NOT EXISTS (SELECT 1 FROM app.tbTiposAviso t
                                 WHERE t.Tav_Codigo = x.Codigo
                                   AND ((@EsFamilia = 1 AND t.Tav_Familias = 1) OR (@EsFamilia = 0 AND t.Tav_Personal = 1))))
        THROW 50099, 'Alguno de los tipos de aviso no es válido.', 1;

    BEGIN TRAN;
    -- Todos los tipos de su audiencia: los pedidos quedan apagados, los demás encendidos
    MERGE app.tbPreferenciasAviso AS d
    USING (SELECT t.Tav_Codigo, CAST(CASE WHEN x.Codigo IS NULL THEN 1 ELSE 0 END AS BIT) AS EnApp
           FROM app.tbTiposAviso t
           LEFT JOIN @Pedidos x ON x.Codigo = t.Tav_Codigo
           WHERE (@EsFamilia = 1 AND t.Tav_Familias = 1) OR (@EsFamilia = 0 AND t.Tav_Personal = 1)) AS s
    ON d.Usu_Id = @Usu_Id AND d.Tav_Codigo = s.Tav_Codigo
    WHEN MATCHED AND d.Pre_EnApp <> s.EnApp THEN
        UPDATE SET Pre_EnApp = s.EnApp, Pre_FechaModifica = GETDATE()
    WHEN NOT MATCHED AND s.EnApp = 0 THEN
        INSERT (Usu_Id, Tav_Codigo, Pre_EnApp, Pre_Correo) VALUES (@Usu_Id, s.Tav_Codigo, 0, 0);
    COMMIT;

    SELECT CAST(1 AS INT) AS Ok;
END
GO

-- ── Resumen para el colegio: cuántas personas silenciaron cada tipo ──
CREATE OR ALTER PROCEDURE app.PR_PreferenciasAviso_Resumen
AS
BEGIN
    SET NOCOUNT ON;
    ;WITH Gente AS (
        SELECT Usu_Id, CASE WHEN Rol_Id = 1008 THEN 'familias' ELSE 'personal' END AS Audiencia
        FROM seguridad.tbUsuarios WHERE Usu_EsEliminado = 0 AND Usu_EsActivo = 1
    ),
    Tipos AS (
        SELECT t.Tav_Codigo, t.Tav_Nombre, t.Tav_Orden, 'familias' AS Audiencia FROM app.tbTiposAviso t WHERE t.Tav_Familias = 1
        UNION ALL
        SELECT t.Tav_Codigo, t.Tav_Nombre, t.Tav_Orden, 'personal' FROM app.tbTiposAviso t WHERE t.Tav_Personal = 1
    )
    SELECT x.Audiencia, x.Tav_Codigo, x.Tav_Nombre,
           (SELECT COUNT(*) FROM Gente g WHERE g.Audiencia = x.Audiencia) AS Total,
           (SELECT COUNT(*) FROM Gente g
            INNER JOIN app.tbPreferenciasAviso p ON p.Usu_Id = g.Usu_Id AND p.Tav_Codigo = x.Tav_Codigo AND p.Pre_EnApp = 0
            WHERE g.Audiencia = x.Audiencia) AS Silenciaron
    FROM Tipos x
    ORDER BY CASE x.Audiencia WHEN 'familias' THEN 0 ELSE 1 END, x.Tav_Orden;
END
GO

-- ── Portal: anuncios para una familia (respeta sus preferencias; lo urgente llega siempre) ──
-- @IncluirSilenciados = 1 devuelve también los que silenció, marcados con Silenciado = 1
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
                                     AND (a.Anu_SecId IS NULL OR al.Sec_Id = a.Anu_SecId)))))
    ) z
    WHERE @IncluirSilenciados = 1 OR z.Silenciado = 0
    ORDER BY z.Anu_EsUrgente DESC, z.Anu_FechaPublicacion DESC, z.Anu_Id DESC;
END
GO

-- ── Personal: bandeja de notificaciones (respeta preferencias; Alerta y Error llegan siempre) ──
CREATE OR ALTER PROCEDURE app.PR_tbNotificaciones_ListByUsuario
    @Usu_Id       INT,
    @SoloNoLeidas BIT = 0,
    @IncluirSilenciados BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP 50 z.Not_Id, z.Not_Titulo, z.Not_Mensaje, z.Not_Tipo, z.Not_EsLeida, z.Not_UrlDestino, z.Not_FechaEnvio,
           z.Categoria, z.CategoriaNombre, z.Silenciada
    FROM (
        SELECT n.Not_Id, n.Not_Titulo, n.Not_Mensaje, n.Not_Tipo, n.Not_EsLeida, n.Not_UrlDestino, n.Not_FechaEnvio,
               c.Categoria, t.Tav_Nombre AS CategoriaNombre,
               CAST(CASE WHEN n.Not_Tipo = 'I' AND EXISTS (
                         SELECT 1 FROM app.tbPreferenciasAviso p
                         WHERE p.Usu_Id = n.Usu_Id AND p.Tav_Codigo = c.Categoria AND p.Pre_EnApp = 0)
                    THEN 1 ELSE 0 END AS BIT) AS Silenciada
        FROM app.tbNotificaciones n
        CROSS APPLY (SELECT app.FN_Aviso_CategoriaNotificacion(n.Not_UrlDestino) AS Categoria) c
        INNER JOIN app.tbTiposAviso t ON t.Tav_Codigo = c.Categoria
        WHERE n.Usu_Id = @Usu_Id AND n.Not_EsEliminado = 0
          AND (@SoloNoLeidas = 0 OR n.Not_EsLeida = 0)
    ) z
    WHERE @IncluirSilenciados = 1 OR z.Silenciada = 0
    ORDER BY z.Not_FechaEnvio DESC;
END
GO

-- ── Centro de anuncios: la lista trae tipo y urgente ──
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
                ELSE N'Familias: ' + CASE
                        WHEN a.Anu_SecId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'') + N' sección ' + ISNULL(s.Sec_Descripcion, N'')
                        WHEN a.Anu_CunId IS NOT NULL THEN ISNULL(cun.Cun_Descripcion, N'')
                        WHEN a.Anu_NivId IS NOT NULL THEN ISNULL(niv.Niv_Descripcion, N'')
                        ELSE N'todas' END
           END AS PublicoTexto,
           a.Anu_Tipo, tav.Tav_Nombre AS TipoNombre, a.Anu_EsUrgente
    FROM app.tbAnuncios a
    LEFT JOIN seguridad.tbUsuarios u       ON u.Usu_Id = a.Anu_UsuarioRegistra
    LEFT JOIN app.tbNivelesEducativos niv  ON niv.Niv_Id = a.Anu_NivId
    LEFT JOIN app.tbCursosNiveles cun      ON cun.Cun_Id = a.Anu_CunId
    LEFT JOIN app.tbSecciones s            ON s.Sec_Id = a.Anu_SecId
    LEFT JOIN app.tbTiposAviso tav         ON tav.Tav_Codigo = a.Anu_Tipo
    WHERE a.Anu_EsEliminado = 0
      AND (@SoloActivos = 0
           OR (a.Anu_Activo = 1 AND (a.Anu_FechaExpiracion IS NULL OR a.Anu_FechaExpiracion >= @Hoy)))
    ORDER BY a.Anu_FechaPublicacion DESC, a.Anu_Id DESC;
END
GO

-- ── Centro de anuncios: el alta valida el tipo contra el público ──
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
    @Anu_EsUrgente        BIT         = 0
AS
BEGIN
    SET NOCOUNT ON;

    IF @Anu_Publico NOT IN ('todos', 'personal', 'familias')
        THROW 50083, 'El público del anuncio no es válido.', 1;

    -- El tipo tiene que existir y aplicar al público (familias, personal o cualquiera si es para todos)
    IF NOT EXISTS (SELECT 1 FROM app.tbTiposAviso t
                   WHERE t.Tav_Codigo = ISNULL(@Anu_Tipo, '')
                     AND ((@Anu_Publico = 'familias' AND t.Tav_Familias = 1)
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

    IF @Anu_FechaPublicacion IS NULL SET @Anu_FechaPublicacion = CAST(GETDATE() AS DATE);

    INSERT INTO app.tbAnuncios
        (Anu_Titulo, Anu_Contenido, Anu_FechaPublicacion, Anu_FechaExpiracion, Anu_Activo, Anu_EsEliminado,
         Anu_UsuarioRegistra, Anu_FechaRegistra, Anu_Publico, Anu_NivId, Anu_CunId, Anu_SecId, Anu_Tipo, Anu_EsUrgente)
    VALUES
        (@Anu_Titulo, @Anu_Contenido, @Anu_FechaPublicacion, @Anu_FechaExpiracion, 1, 0,
         @Anu_UsuarioRegistra, GETDATE(), @Anu_Publico, @Anu_NivId, @Anu_CunId, @Anu_SecId, @Anu_Tipo, ISNULL(@Anu_EsUrgente, 0));

    SELECT CAST(SCOPE_IDENTITY() AS INT) AS Anu_Id;
END
GO
