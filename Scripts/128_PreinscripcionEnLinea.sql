/* =============================================================================
   128 · Pre-inscripción en línea (formulario público) y correo del encargado
         (RosarioSIS: Custom/Registration.php)

   - Un padre llena el formulario público (sin iniciar sesión) y la solicitud cae a la lista
     de espera como "Solicitud en línea" (Asp_Origen = 'en_linea') y queda "por revisar"
     (Asp_Revisada = 0) hasta que Secretaría la marque.
   - Protección contra abuso: máximo 3 solicitudes por dirección (IP) cada 24 horas y 10
     intentos (con o sin error) por IP; tope general de 200 solicitudes al día. Cada intento
     queda en app.tbPreinscripcionesIntentos. El campo trampa oculto lo revisa el ADM.
   - Las solicitudes no se mezclan con la lógica interna: usan la misma cola (misma posición
     por grado) pero se registran con su propio procedimiento, sin sesión.

   Solo agrega objetos nuevos; se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Columnas y tabla */
IF COL_LENGTH('app.tbAspirantes', 'Asp_Origen') IS NULL
    ALTER TABLE app.tbAspirantes ADD Asp_Origen varchar(15) NOT NULL CONSTRAINT DF_tbAspirantes_Origen DEFAULT ('interno');
GO
IF COL_LENGTH('app.tbAspirantes', 'Asp_Revisada') IS NULL
    ALTER TABLE app.tbAspirantes ADD Asp_Revisada bit NOT NULL CONSTRAINT DF_tbAspirantes_Revisada DEFAULT (1);
GO
IF COL_LENGTH('app.tbAspirantes', 'Asp_IpOrigen') IS NULL
    ALTER TABLE app.tbAspirantes ADD Asp_IpOrigen varchar(45) NULL;
GO
IF COL_LENGTH('app.tbAspirantes', 'Asp_RevisadaPor') IS NULL
    ALTER TABLE app.tbAspirantes ADD Asp_RevisadaPor int NULL, Asp_FechaRevisada datetime NULL;
GO

IF OBJECT_ID('app.tbPreinscripcionesIntentos') IS NULL
BEGIN
    CREATE TABLE app.tbPreinscripcionesIntentos
    (
        Pri_Id        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPreinscripcionesIntentos PRIMARY KEY,
        Pri_Ip        varchar(45)  NOT NULL,
        Pri_Resultado varchar(12)  NOT NULL,   -- ok | rechazo | limite | trampa
        Pri_Fecha     datetime2(0) NOT NULL CONSTRAINT DF_tbPreinscripcionesIntentos_Fecha DEFAULT (SYSDATETIME())
    );
    CREATE INDEX IX_tbPreinscripcionesIntentos_Ip ON app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Fecha);
END
GO

/* ---------------------------------------------------------------- Opciones del formulario público */
-- Tipo: 'anio' (año al que aspira) · 'nivel' · 'grado' (Padre = nivel) · 'parentesco'.
CREATE OR ALTER PROCEDURE app.PR_Publico_Preinscripcion_Opciones
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Activo int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'anio_lectivo_activo_id');
    DECLARE @AnioActivo int = ISNULL((SELECT Ani_Anio FROM app.tbAnioLectivo WHERE Ani_Id = @Activo), 0);

    SELECT 'anio' AS Tipo, a.Ani_Id AS Id, CAST(NULL AS int) AS Padre, CAST(a.Ani_Anio AS nvarchar(100)) AS Texto, a.Ani_Anio AS Orden
    FROM app.tbAnioLectivo a
    WHERE a.Ani_EsEliminado = 0 AND a.Ani_Estado BETWEEN 1 AND 3 AND a.Ani_Anio >= @AnioActivo AND a.Ani_Anio <= @AnioActivo + 1
    UNION ALL
    SELECT 'nivel', n.Niv_Id, NULL, CAST(n.Niv_Descripcion AS nvarchar(100)), n.Niv_Id
    FROM app.tbNivelesEducativos n WHERE n.Niv_EsEliminado = 0 AND n.Niv_EsActivo = 1
    UNION ALL
    SELECT 'grado', g.Cun_Id, g.Niv_Id, CAST(g.Cun_Descripcion AS nvarchar(100)), ISNULL(g.Cun_Orden, g.Cun_Id)
    FROM app.tbCursosNiveles g WHERE g.Cun_EsEliminado = 0
    UNION ALL
    SELECT 'parentesco', p.Par_Id, NULL, CAST(p.Par_Descripcion AS nvarchar(100)), p.Par_Id
    FROM app.tbParentescos p WHERE p.Par_EsEliminado = 0
    ORDER BY Tipo, Orden;
END
GO

/* ---------------------------------------------------------------- Guardar la solicitud */
CREATE OR ALTER PROCEDURE app.PR_Publico_Preinscripcion_Guardar
    @Ip                     varchar(45),
    @Ani_Id                 int,
    @Cun_Id                 int,
    @Asp_Nombres            nvarchar(100),
    @Asp_Apellidos          nvarchar(100),
    @Asp_Identidad          varchar(13)    = NULL,
    @Asp_FechaNacimiento    date,
    @Asp_Sexo               char(1),
    @Asp_EscuelaProcedencia nvarchar(150)  = NULL,
    @Asp_EncargadoNombre    nvarchar(150),
    @Par_Id                 int            = NULL,
    @Asp_EncargadoTelefono  varchar(20),
    @Asp_EncargadoCorreo    nvarchar(150)  = NULL,
    @Asp_Notas              nvarchar(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Ahora datetime = app.FN_AhoraHonduras();
    DECLARE @Hoy date = CAST(@Ahora AS date);
    DECLARE @Desde datetime2(0) = DATEADD(HOUR, -24, SYSDATETIME());
    SET @Ip = LEFT(LTRIM(RTRIM(ISNULL(@Ip, ''))), 45);
    IF @Ip = '' SET @Ip = 'desconocida';

    -- Límites (se anota cada intento, así un bot no puede probar sin tope).
    IF (SELECT COUNT(*) FROM app.tbPreinscripcionesIntentos WHERE Pri_Ip = @Ip AND Pri_Fecha >= @Desde AND Pri_Resultado = 'ok') >= 3
       OR (SELECT COUNT(*) FROM app.tbPreinscripcionesIntentos WHERE Pri_Ip = @Ip AND Pri_Fecha >= @Desde) >= 10
    BEGIN
        INSERT INTO app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Resultado) VALUES (@Ip, 'limite');
        THROW 50281, N'Ya recibimos varias solicitudes desde este dispositivo. Si necesita enviar otra, llame al colegio o intente mañana.', 1;
    END
    IF (SELECT COUNT(*) FROM app.tbPreinscripcionesIntentos WHERE Pri_Fecha >= @Desde AND Pri_Resultado = 'ok') >= 200
    BEGIN
        INSERT INTO app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Resultado) VALUES (@Ip, 'limite');
        THROW 50282, N'Estamos recibiendo muchas solicitudes. Intente de nuevo más tarde o llame al colegio.', 1;
    END

    SET @Asp_Nombres = LTRIM(RTRIM(ISNULL(@Asp_Nombres, N'')));
    SET @Asp_Apellidos = LTRIM(RTRIM(ISNULL(@Asp_Apellidos, N'')));
    SET @Asp_Identidad = NULLIF(REPLACE(LTRIM(RTRIM(@Asp_Identidad)), '-', ''), '');
    SET @Asp_EscuelaProcedencia = NULLIF(LTRIM(RTRIM(@Asp_EscuelaProcedencia)), N'');
    SET @Asp_EncargadoNombre = LTRIM(RTRIM(ISNULL(@Asp_EncargadoNombre, N'')));
    SET @Asp_EncargadoTelefono = LTRIM(RTRIM(ISNULL(@Asp_EncargadoTelefono, '')));
    SET @Asp_EncargadoCorreo = NULLIF(LTRIM(RTRIM(@Asp_EncargadoCorreo)), N'');
    SET @Asp_Notas = NULLIF(LTRIM(RTRIM(@Asp_Notas)), N'');
    SET @Par_Id = NULLIF(@Par_Id, 0);
    DECLARE @Niv_Id int = (SELECT Niv_Id FROM app.tbCursosNiveles WHERE Cun_Id = @Cun_Id AND Cun_EsEliminado = 0);

    BEGIN TRY
        IF @Asp_Nombres = N'' OR @Asp_Apellidos = N''
            THROW 50271, N'Escriba los nombres y los apellidos del aspirante.', 1;
        IF @Asp_FechaNacimiento IS NULL OR @Asp_FechaNacimiento >= @Hoy OR @Asp_FechaNacimiento < DATEADD(YEAR, -25, @Hoy)
           OR @Asp_FechaNacimiento > DATEADD(YEAR, -2, @Hoy)
            THROW 50272, N'Revise la fecha de nacimiento del aspirante.', 1;
        IF @Asp_Sexo IS NULL OR @Asp_Sexo NOT IN ('M','F')
            THROW 50273, N'Elija el sexo del aspirante.', 1;
        IF @Asp_Identidad IS NOT NULL AND (LEN(@Asp_Identidad) <> 13 OR @Asp_Identidad LIKE '%[^0-9]%')
            THROW 50274, N'La identidad lleva 13 números (o déjela vacía si no la tiene).', 1;
        IF @Asp_EncargadoNombre = N''
            THROW 50275, N'Escriba su nombre completo (encargado).', 1;
        IF @Asp_EncargadoTelefono = '' OR @Asp_EncargadoTelefono LIKE '%[^0-9 +-]%'
           OR LEN(REPLACE(REPLACE(REPLACE(@Asp_EncargadoTelefono, ' ', ''), '-', ''), '+', '')) < 8
            THROW 50276, N'Escriba un teléfono de al menos 8 números.', 1;
        IF @Asp_EncargadoCorreo IS NULL OR @Asp_EncargadoCorreo NOT LIKE '%_@_%._%' OR @Asp_EncargadoCorreo LIKE '% %'
            THROW 50277, N'Escriba un correo electrónico válido para poder contactarle.', 1;
        IF NOT EXISTS (SELECT 1 FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Id AND Ani_EsEliminado = 0 AND Ani_Estado BETWEEN 1 AND 3)
            THROW 50278, N'Ese año lectivo ya no recibe solicitudes. Elija otro.', 1;
        IF @Niv_Id IS NULL
            THROW 50279, N'Elija el grado al que aspira.', 1;
        IF @Par_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbParentescos WHERE Par_Id = @Par_Id AND Par_EsEliminado = 0)
            THROW 50280, N'Elija un parentesco de la lista.', 1;

        BEGIN TRANSACTION;
        DECLARE @Bloqueo int;
        EXEC @Bloqueo = sp_getapplock @Resource = N'app.tbAspirantes', @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 10000;
        IF @Bloqueo < 0
            THROW 50283, N'El sistema está ocupado. Intente de nuevo en un momento.', 1;

        IF EXISTS (SELECT 1 FROM app.tbAspirantes a
                   WHERE a.Ani_Id = @Ani_Id AND a.Asp_EsEliminado = 0 AND a.Asp_Estado IN ('EE','OF')
                     AND (   (@Asp_Identidad IS NOT NULL AND a.Asp_Identidad = @Asp_Identidad)
                          OR (a.Asp_FechaNacimiento = @Asp_FechaNacimiento
                              AND LTRIM(RTRIM(a.Asp_Nombres))   COLLATE Latin1_General_CI_AI = @Asp_Nombres   COLLATE Latin1_General_CI_AI
                              AND LTRIM(RTRIM(a.Asp_Apellidos)) COLLATE Latin1_General_CI_AI = @Asp_Apellidos COLLATE Latin1_General_CI_AI)))
            THROW 50284, N'Ya tenemos una solicitud para este aspirante en ese año. El colegio se comunicará con usted.', 1;

        DECLARE @Posicion int = ISNULL((SELECT MAX(Asp_Posicion) FROM app.tbAspirantes WITH (UPDLOCK, HOLDLOCK)
                                         WHERE Ani_Id = @Ani_Id AND Cun_Id = @Cun_Id AND Asp_EsEliminado = 0), 0) + 1;

        INSERT INTO app.tbAspirantes
            (Ani_Id, Asp_Nombres, Asp_Apellidos, Asp_Identidad, Asp_FechaNacimiento, Asp_Sexo, Asp_EscuelaProcedencia,
             Asp_EncargadoNombre, Par_Id, Asp_EncargadoTelefono, Asp_EncargadoCorreo,
             Niv_Id, Cun_Id, Asp_FechaSolicitud, Asp_Estado, Asp_Prioridad, Asp_Posicion, Asp_Notas, Asp_EsEliminado,
             Asp_UsuarioRegistra, Asp_FechaRegistra, Asp_Origen, Asp_Revisada, Asp_IpOrigen)
        VALUES
            (@Ani_Id, @Asp_Nombres, @Asp_Apellidos, @Asp_Identidad, @Asp_FechaNacimiento, @Asp_Sexo, @Asp_EscuelaProcedencia,
             @Asp_EncargadoNombre, @Par_Id, @Asp_EncargadoTelefono, @Asp_EncargadoCorreo,
             @Niv_Id, @Cun_Id, @Hoy, 'EE', 0, @Posicion, @Asp_Notas, 0,
             NULL, @Ahora, 'en_linea', 0, @Ip);
        DECLARE @Asp_Id int = SCOPE_IDENTITY();

        INSERT INTO app.tbAspirantesHistorial (Asp_Id, Ash_EstadoAnterior, Ash_EstadoNuevo, Ash_Motivo, Ash_Usuario, Ash_Fecha)
        VALUES (@Asp_Id, NULL, 'EE', N'Solicitud recibida por el formulario en línea.', NULL, @Ahora);

        INSERT INTO app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Resultado) VALUES (@Ip, 'ok');
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() NOT IN (50281, 50282)
            INSERT INTO app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Resultado) VALUES (@Ip, 'rechazo');
        THROW;
    END CATCH;

    SELECT CAST(1 AS bit) AS Ok, @Asp_Id AS Asp_Id, @Posicion AS Posicion;
END
GO

-- Intento descartado por el campo trampa (no revela nada al robot).
CREATE OR ALTER PROCEDURE app.PR_Publico_Preinscripcion_Trampa
    @Ip varchar(45)
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO app.tbPreinscripcionesIntentos (Pri_Ip, Pri_Resultado) VALUES (LEFT(ISNULL(@Ip, 'desconocida'), 45), 'trampa');
    SELECT CAST(1 AS bit) AS Ok;
END
GO

/* ---------------------------------------------------------------- Revisión por Secretaría */
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_PreinscripcionesPendientes
AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.Asp_Id, a.Asp_Nombres, a.Asp_Apellidos, a.Asp_FechaSolicitud, a.Asp_FechaRegistra,
           CAST(g.Cun_Descripcion AS nvarchar(100)) AS Cun_Descripcion, an.Ani_Anio,
           a.Asp_EncargadoNombre, a.Asp_EncargadoTelefono, a.Asp_EncargadoCorreo, a.Asp_Estado
    FROM app.tbAspirantes a
    JOIN app.tbCursosNiveles g ON g.Cun_Id = a.Cun_Id
    JOIN app.tbAnioLectivo an ON an.Ani_Id = a.Ani_Id
    WHERE a.Asp_Origen = 'en_linea' AND a.Asp_Revisada = 0 AND a.Asp_EsEliminado = 0
    ORDER BY a.Asp_FechaRegistra, a.Asp_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Estudiantes_PreinscripcionRevisar
    @Asp_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ahora datetime = app.FN_AhoraHonduras();
    DECLARE @Estado varchar(2);
    UPDATE app.tbAspirantes
    SET Asp_Revisada = 1, Asp_RevisadaPor = @Usuario, Asp_FechaRevisada = @Ahora, @Estado = Asp_Estado
    WHERE Asp_Id = @Asp_Id AND Asp_Origen = 'en_linea' AND Asp_Revisada = 0 AND Asp_EsEliminado = 0;
    IF @@ROWCOUNT = 0 THROW 50285, N'Esa solicitud ya fue revisada o no existe.', 1;
    INSERT INTO app.tbAspirantesHistorial (Asp_Id, Ash_EstadoAnterior, Ash_EstadoNuevo, Ash_Motivo, Ash_Usuario, Ash_Fecha)
    VALUES (@Asp_Id, @Estado, @Estado, N'Secretaría revisó la solicitud en línea.', @Usuario, @Ahora);
    SELECT CAST(1 AS bit) AS Ok;
END
GO

-- Origen de un aspirante (para el aviso en su ficha).
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_AspiranteOrigen
    @Asp_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Asp_Id, Asp_Origen, Asp_Revisada FROM app.tbAspirantes WHERE Asp_Id = @Asp_Id;
END
GO

/* ---------------------------------------------------------------- Correo del encargado (invitaciones) */
CREATE OR ALTER PROCEDURE app.PR_Estudiantes_EncargadoCorreo
    @Enc_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.Enc_Id, app.FN_Portal_NombrePersona(e.Per_Id) AS Nombre,
           CASE WHEN LTRIM(RTRIM(p.Per_CorreoElectronico)) LIKE '%_@_%._%' THEN LTRIM(RTRIM(p.Per_CorreoElectronico)) END AS Correo
    FROM app.tbEncargados e
    JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    WHERE e.Enc_Id = @Enc_Id;
END
GO
