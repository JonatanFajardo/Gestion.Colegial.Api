/* =============================================================================
   111 · Cuentas y accesos

   - Recuperar contraseña e invitar por correo: seguridad.tbTokensCuenta guarda SOLO la huella
     (SHA-256) del enlace; el enlace sirve una vez y vence (1 h al recuperar, 72 h al invitar).
   - Accesos: seguridad.tbAccesos registra cada inicio de sesión (exitoso, fallido o bloqueado)
     con usuario, IP y fecha.
   - Sesiones: seguridad.tbSesiones (que existía vacía) ahora se llena al iniciar sesión; el ADM
     la consulta cada pocos minutos (PR_tbUsuarios_EstadoSesion) y una sesión cerrada por el
     administrador saca a esa persona en su siguiente petición.
   - Usuarios: último acceso (Usu_UltimoAcceso), bloquear / desbloquear (Usu_Suspendido).
   - Bitácora con filtros, notificaciones "marcar todas" y foto de perfil.
   Idempotente. Los procedimientos que ya existían conservan su firma y columnas (solo agregan).
   ============================================================================= */
SET NOCOUNT ON;
GO

IF COL_LENGTH('seguridad.tbUsuarios', 'Usu_UltimoAcceso') IS NULL
    ALTER TABLE seguridad.tbUsuarios ADD Usu_UltimoAcceso datetime NULL;
GO

IF OBJECT_ID(N'seguridad.tbTokensCuenta') IS NULL
BEGIN
    CREATE TABLE seguridad.tbTokensCuenta (
        Tok_Id      int IDENTITY(1,1) CONSTRAINT PK_tbTokensCuenta PRIMARY KEY,
        Tok_Hash    char(64)    NOT NULL,
        Tok_Tipo    varchar(12) NOT NULL CONSTRAINT CK_tbTokensCuenta_Tipo CHECK (Tok_Tipo IN ('Recuperar','Invitacion')),
        Usu_Id      int NULL,        -- Recuperar: la cuenta
        Emp_Id      int NULL,        -- Invitacion: el empleado invitado
        Rol_Id      int NULL,        -- Invitacion: el rol con que se crea la cuenta
        Tok_Vence   datetime    NOT NULL,
        Tok_Usado   bit         NOT NULL CONSTRAINT DF_tbTokensCuenta_Usado DEFAULT (0),
        Tok_FechaUso datetime   NULL,
        Tok_Fecha   datetime    NOT NULL CONSTRAINT DF_tbTokensCuenta_Fecha DEFAULT (GETDATE()),
        Tok_Actor   int NULL         -- quién lo pidió (NULL = la propia persona)
    );
    CREATE UNIQUE INDEX UX_tbTokensCuenta_Hash ON seguridad.tbTokensCuenta (Tok_Hash);
    CREATE INDEX IX_tbTokensCuenta_Usuario ON seguridad.tbTokensCuenta (Usu_Id, Tok_Tipo, Tok_Fecha);
END
GO

IF OBJECT_ID(N'seguridad.tbAccesos') IS NULL
BEGIN
    CREATE TABLE seguridad.tbAccesos (
        Acc_Id        int IDENTITY(1,1) CONSTRAINT PK_tbAccesos PRIMARY KEY,
        Acc_Usuario   nvarchar(100) NOT NULL,
        Usu_Id        int NULL,
        Acc_Ip        varchar(45) NULL,
        Acc_Fecha     datetime NOT NULL CONSTRAINT DF_tbAccesos_Fecha DEFAULT (GETDATE()),
        Acc_Resultado varchar(12) NOT NULL CONSTRAINT CK_tbAccesos_Resultado CHECK (Acc_Resultado IN ('Exitoso','Fallido','Bloqueado')),
        Acc_Motivo    nvarchar(200) NULL,
        Acc_Agente    nvarchar(300) NULL
    );
    CREATE INDEX IX_tbAccesos_Fecha ON seguridad.tbAccesos (Acc_Fecha DESC);
END
GO

/* ───────────── Accesos ───────────── */
CREATE OR ALTER PROCEDURE seguridad.PR_tbAccesos_Registrar
    @Usuario nvarchar(100), @Usu_Id int = NULL, @Ip varchar(45) = NULL,
    @Resultado varchar(12), @Motivo nvarchar(200) = NULL, @Navegador nvarchar(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO seguridad.tbAccesos (Acc_Usuario, Usu_Id, Acc_Ip, Acc_Resultado, Acc_Motivo, Acc_Agente)
    VALUES (LEFT(ISNULL(@Usuario, N''), 100), @Usu_Id, LEFT(@Ip, 45), @Resultado, LEFT(@Motivo, 200), LEFT(@Navegador, 300));
    SELECT @@ROWCOUNT AS Filas;
END
GO

CREATE OR ALTER PROCEDURE seguridad.PR_tbAccesos_List
    @Desde date = NULL, @Hasta date = NULL, @Usuario nvarchar(100) = NULL, @Resultado varchar(12) = NULL, @Top int = 1000
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (@Top) a.Acc_Id, a.Acc_Usuario, a.Usu_Id, a.Acc_Ip, a.Acc_Fecha, a.Acc_Resultado, a.Acc_Motivo, a.Acc_Agente
    FROM seguridad.tbAccesos a
    WHERE (@Desde IS NULL OR a.Acc_Fecha >= @Desde)
      AND (@Hasta IS NULL OR a.Acc_Fecha < DATEADD(DAY, 1, @Hasta))
      AND (@Usuario IS NULL OR a.Acc_Usuario LIKE N'%' + @Usuario + N'%')
      AND (@Resultado IS NULL OR a.Acc_Resultado = @Resultado)
    ORDER BY a.Acc_Fecha DESC, a.Acc_Id DESC;
END
GO

/* ───────────── Sesiones ───────────── */
-- Abre la sesión al iniciar: deja el último acceso, el registro de acceso exitoso y devuelve Ses_Id.
CREATE OR ALTER PROCEDURE seguridad.PR_tbSesiones_Abrir
    @Usu_Id int, @Ip varchar(50) = NULL, @UserAgent nvarchar(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- La cookie más larga ("Recordarme") dura 7 días: lo más viejo ya no puede estar abierto.
    UPDATE seguridad.tbSesiones SET Ses_EsActiva = 0, Ses_FechaCierre = GETDATE()
    WHERE Ses_EsActiva = 1 AND Ses_UltimaActividad < DATEADD(DAY, -8, GETDATE());

    DECLARE @Ses int;
    INSERT INTO seguridad.tbSesiones (Usu_Id, Ses_Token, Ses_FechaInicio, Ses_UltimaActividad, Ses_IP, Ses_UserAgent, Ses_EsActiva)
    VALUES (@Usu_Id, CONVERT(nvarchar(500), NEWID()), GETDATE(), GETDATE(), @Ip, LEFT(@UserAgent, 300), 1);
    SET @Ses = SCOPE_IDENTITY();

    UPDATE seguridad.tbUsuarios SET Usu_UltimoAcceso = GETDATE() WHERE Usu_Id = @Usu_Id;

    INSERT INTO seguridad.tbAccesos (Acc_Usuario, Usu_Id, Acc_Ip, Acc_Resultado, Acc_Agente)
    SELECT u.Usu_Name, u.Usu_Id, LEFT(@Ip, 45), 'Exitoso', LEFT(@UserAgent, 300)
    FROM seguridad.tbUsuarios u WHERE u.Usu_Id = @Usu_Id;

    SELECT @Ses AS Ses_Id;
END
GO

-- La propia persona cierra su sesión (salir). Solo toca una sesión suya.
CREATE OR ALTER PROCEDURE seguridad.PR_tbSesiones_CerrarPropia
    @Ses_Id int, @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE seguridad.tbSesiones SET Ses_EsActiva = 0, Ses_FechaCierre = GETDATE()
    WHERE Ses_Id = @Ses_Id AND Usu_Id = @Usu_Id AND Ses_EsActiva = 1;
    SELECT @@ROWCOUNT AS Filas;
END
GO

-- Un administrador cierra la sesión de otra persona. Devuelve de quién era (Usu_Id) para olvidar su caché.
CREATE OR ALTER PROCEDURE seguridad.PR_SesionesActivas_Cerrar
    @Ses_Id int, @Actor int, @Ip varchar(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Usu int = (SELECT Usu_Id FROM seguridad.tbSesiones WHERE Ses_Id = @Ses_Id AND Ses_EsActiva = 1);
    IF @Usu IS NULL BEGIN SELECT CAST(0 AS int) AS Usu_Id; RETURN; END

    UPDATE seguridad.tbSesiones SET Ses_EsActiva = 0, Ses_FechaCierre = GETDATE() WHERE Ses_Id = @Ses_Id;
    INSERT INTO seguridad.tbBitacora (Usu_Id, Bit_Accion, Bit_Tabla, Bit_RegistroId, Bit_Descripcion, Bit_Ip)
    VALUES (@Actor, 'Sesión cerrada por administrador', 'seguridad.tbSesiones', @Ses_Id,
            CONCAT(N'Se cerró la sesión de ', (SELECT Usu_Name FROM seguridad.tbUsuarios WHERE Usu_Id = @Usu)), @Ip);
    SELECT @Usu AS Usu_Id;
END
GO

-- Mismas columnas que antes; ahora solo lista sesiones con actividad en las últimas 12 horas.
CREATE OR ALTER PROCEDURE seguridad.PR_SesionesActivas_List
    @Usu_Id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        s.Ses_Id, s.Usu_Id, u.Usu_Name,
        LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', ISNULL(p.Per_SegundoNombre + ' ', ''),
                           p.Per_ApellidoPaterno, ' ', ISNULL(p.Per_ApellidoMaterno, '')))) AS NombreCompleto,
        r.Rol_Descripcion, s.Ses_FechaInicio, s.Ses_UltimaActividad,
        DATEDIFF(MINUTE, s.Ses_UltimaActividad, GETDATE()) AS MinutosInactivo,
        s.Ses_IP, s.Ses_UserAgent
    FROM seguridad.tbSesiones s
    INNER JOIN seguridad.tbUsuarios u ON s.Usu_Id = u.Usu_Id
    INNER JOIN seguridad.tbRoles    r ON u.Rol_Id  = r.Rol_Id
    LEFT  JOIN app.tbEmpleados  e ON u.Emp_Id  = e.Emp_Id
    LEFT  JOIN app.tbPersonas   p ON e.Per_Id  = p.Per_Id
    WHERE s.Ses_EsActiva = 1
      AND s.Ses_UltimaActividad >= DATEADD(HOUR, -12, GETDATE())
      AND u.Usu_EsEliminado = 0
      AND (@Usu_Id IS NULL OR s.Usu_Id = @Usu_Id)
    ORDER BY s.Ses_UltimaActividad DESC;
END
GO

-- Estado de la sesión (lo consulta el ADM cada pocos minutos). @Ses_Id es opcional: sin él responde como antes.
-- Con él, además dice si esa sesión sigue abierta y anota su última actividad.
CREATE OR ALTER PROCEDURE seguridad.PR_tbUsuarios_EstadoSesion
    @Usu_Id int, @Ses_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Ses_Id IS NOT NULL
        UPDATE seguridad.tbSesiones SET Ses_UltimaActividad = GETDATE()
        WHERE Ses_Id = @Ses_Id AND Usu_Id = @Usu_Id AND Ses_EsActiva = 1;

    SELECT CAST(CASE WHEN u.Usu_EsActivo = 1
                      AND ISNULL(u.Usu_Suspendido, 0) = 0
                      AND ISNULL(u.Usu_EsEliminado, 0) = 0 THEN 1 ELSE 0 END AS int) AS Habilitado,
           CONVERT(varchar(36), u.Usu_SelloSesion) AS Sello,
           CAST(CASE WHEN @Ses_Id IS NULL THEN 1
                     WHEN EXISTS (SELECT 1 FROM seguridad.tbSesiones s WHERE s.Ses_Id = @Ses_Id AND s.Usu_Id = @Usu_Id AND s.Ses_EsActiva = 1)
                     THEN 1 ELSE 0 END AS int) AS SesionActiva
    FROM seguridad.tbUsuarios u
    WHERE u.Usu_Id = @Usu_Id;
END
GO

/* ───────────── Usuarios ───────────── */
-- Mismas columnas que antes + bloqueo, último acceso, empleado y correo.
CREATE OR ALTER PROCEDURE Seguridad.UDP_tbUsuarios_List
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Usu_Id, u.Usu_Name, r.Rol_Descripcion, u.Rol_Id, u.Emp_Id, u.Usu_EsActivo,
           CAST(ISNULL(u.Usu_Suspendido, 0) AS bit) AS Usu_Bloqueado,
           u.Usu_UltimoAcceso,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS Emp_Nombre,
           p.Per_CorreoElectronico AS Emp_Correo
    FROM Seguridad.tbUsuarios u
    INNER JOIN Seguridad.tbRoles r ON u.Rol_Id = r.Rol_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = u.Emp_Id
    LEFT JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    WHERE u.Usu_EsEliminado = 0
    ORDER BY u.Usu_Name;
END
GO

CREATE OR ALTER PROCEDURE seguridad.PR_tbUsuarios_Bloquear
    @Usu_Id int, @Bloquear bit, @Actor int, @Ip varchar(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE seguridad.tbUsuarios
    SET Usu_Suspendido = @Bloquear,
        Usu_SelloSesion = CASE WHEN @Bloquear = 1 THEN NEWID() ELSE Usu_SelloSesion END,
        Usu_fechaModificacion = GETDATE()
    WHERE Usu_Id = @Usu_Id AND Usu_EsEliminado = 0;
    DECLARE @Filas int = @@ROWCOUNT;

    IF @Filas > 0
    BEGIN
        IF @Bloquear = 1
            UPDATE seguridad.tbSesiones SET Ses_EsActiva = 0, Ses_FechaCierre = GETDATE() WHERE Usu_Id = @Usu_Id AND Ses_EsActiva = 1;
        INSERT INTO seguridad.tbBitacora (Usu_Id, Bit_Accion, Bit_Tabla, Bit_RegistroId, Bit_Descripcion, Bit_Ip)
        VALUES (@Actor, CASE WHEN @Bloquear = 1 THEN 'Usuario bloqueado' ELSE 'Usuario desbloqueado' END,
                'seguridad.tbUsuarios', @Usu_Id, NULL, @Ip);
    END
    SELECT @Filas AS Filas;
END
GO

/* ───────────── Enlaces de un solo uso ───────────── */
-- Cuentas a las que se puede mandar un enlace de recuperación (por usuario o por correo del empleado).
CREATE OR ALTER PROCEDURE seguridad.PR_Cuentas_BuscarParaRecuperar
    @Identificador nvarchar(150)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (3) u.Usu_Id, u.Usu_Name,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS Nombre,
           p.Per_CorreoElectronico AS Correo,
           (SELECT COUNT(*) FROM seguridad.tbTokensCuenta t
             WHERE t.Usu_Id = u.Usu_Id AND t.Tok_Tipo = 'Recuperar' AND t.Tok_Fecha > DATEADD(HOUR, -1, GETDATE())) AS Recientes
    FROM seguridad.tbUsuarios u
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = u.Emp_Id
    LEFT JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    WHERE u.Usu_EsActivo = 1 AND ISNULL(u.Usu_Suspendido, 0) = 0 AND u.Usu_EsEliminado = 0
      AND (u.Usu_Name = LTRIM(RTRIM(@Identificador))
           OR (p.Per_CorreoElectronico IS NOT NULL AND p.Per_CorreoElectronico = LTRIM(RTRIM(@Identificador))));
END
GO

-- Datos de un usuario por Id (para restablecer desde la pantalla de Usuarios).
CREATE OR ALTER PROCEDURE seguridad.PR_Cuentas_DatosUsuario
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.Usu_Id, u.Usu_Name,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS Nombre,
           p.Per_CorreoElectronico AS Correo, CAST(0 AS int) AS Recientes
    FROM seguridad.tbUsuarios u
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = u.Emp_Id
    LEFT JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    WHERE u.Usu_Id = @Usu_Id AND u.Usu_EsEliminado = 0;
END
GO

-- Empleado que se quiere invitar: nombre, correo y si ya tiene cuenta.
CREATE OR ALTER PROCEDURE seguridad.PR_Cuentas_DatosEmpleado
    @Emp_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.Emp_Id,
           LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno))) AS Nombre,
           p.Per_CorreoElectronico AS Correo,
           (SELECT COUNT(*) FROM seguridad.tbUsuarios u WHERE u.Emp_Id = e.Emp_Id AND u.Usu_EsEliminado = 0) AS Cuentas
    FROM app.tbEmpleados e
    JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
    WHERE e.Emp_Id = @Emp_Id;
END
GO

CREATE OR ALTER PROCEDURE seguridad.PR_tbTokensCuenta_Crear
    @Tipo varchar(12), @Hash char(64), @Horas int, @Usu_Id int = NULL, @Emp_Id int = NULL, @Rol_Id int = NULL, @Actor int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- Un enlace nuevo anula los anteriores sin usar de la misma cuenta o empleado.
    UPDATE seguridad.tbTokensCuenta SET Tok_Usado = 1
    WHERE Tok_Usado = 0 AND Tok_Tipo = @Tipo
      AND ((@Usu_Id IS NOT NULL AND Usu_Id = @Usu_Id) OR (@Emp_Id IS NOT NULL AND Emp_Id = @Emp_Id));

    INSERT INTO seguridad.tbTokensCuenta (Tok_Hash, Tok_Tipo, Usu_Id, Emp_Id, Rol_Id, Tok_Vence, Tok_Actor)
    VALUES (@Hash, @Tipo, @Usu_Id, @Emp_Id, @Rol_Id, DATEADD(HOUR, @Horas, GETDATE()), @Actor);
    SELECT CAST(SCOPE_IDENTITY() AS int) AS Tok_Id;
END
GO

CREATE OR ALTER PROCEDURE seguridad.PR_tbTokensCuenta_Consultar
    @Hash char(64)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.Tok_Id, t.Tok_Tipo, t.Usu_Id, t.Emp_Id, t.Rol_Id,
           CAST(CASE WHEN t.Tok_Usado = 0 AND t.Tok_Vence > GETDATE() THEN 1 ELSE 0 END AS int) AS Vigente,
           u.Usu_Name,
           CAST(CASE WHEN u.Usu_Id IS NULL THEN 1
                     WHEN u.Usu_EsActivo = 1 AND ISNULL(u.Usu_Suspendido, 0) = 0 AND u.Usu_EsEliminado = 0 THEN 1 ELSE 0 END AS int) AS CuentaHabilitada
    FROM seguridad.tbTokensCuenta t
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = t.Usu_Id
    WHERE t.Tok_Hash = @Hash;
END
GO

-- Gasta el enlace (una sola vez, aunque lleguen dos peticiones a la vez).
CREATE OR ALTER PROCEDURE seguridad.PR_tbTokensCuenta_Usar
    @Tok_Id int
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE seguridad.tbTokensCuenta SET Tok_Usado = 1, Tok_FechaUso = GETDATE()
    WHERE Tok_Id = @Tok_Id AND Tok_Usado = 0 AND Tok_Vence > GETDATE();
    SELECT @@ROWCOUNT AS Filas;
END
GO

/* ───────────── Bitácora con filtros ───────────── */
CREATE OR ALTER PROCEDURE seguridad.PR_tbBitacora_Buscar
    @Desde date = NULL, @Hasta date = NULL, @Usu_Id int = NULL, @Accion varchar(50) = NULL, @Top int = 1000
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (@Top) b.Bit_Id, b.Bit_Accion, b.Bit_Tabla, b.Bit_RegistroId, b.Bit_Descripcion, b.Bit_Ip, b.Bit_Fecha,
           b.Usu_Id, ISNULL(u.Usu_Name, CONCAT('#', b.Usu_Id)) AS Usu_Name
    FROM seguridad.tbBitacora b
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = b.Usu_Id
    WHERE (@Desde IS NULL OR b.Bit_Fecha >= @Desde)
      AND (@Hasta IS NULL OR b.Bit_Fecha < DATEADD(DAY, 1, @Hasta))
      AND (@Usu_Id IS NULL OR b.Usu_Id = @Usu_Id)
      AND (@Accion IS NULL OR b.Bit_Accion = @Accion)
    ORDER BY b.Bit_Fecha DESC, b.Bit_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE seguridad.PR_tbBitacora_Acciones
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Bit_Accion, COUNT(*) AS Total FROM seguridad.tbBitacora GROUP BY Bit_Accion ORDER BY Bit_Accion;
END
GO

/* ───────────── Notificaciones y perfil ───────────── */
CREATE OR ALTER PROCEDURE app.PR_tbNotificaciones_MarcarTodas
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbNotificaciones SET Not_EsLeida = 1, Not_FechaLectura = GETDATE()
    WHERE Usu_Id = @Usu_Id AND Not_EsLeida = 0 AND Not_EsEliminado = 0;
    SELECT @@ROWCOUNT AS Filas;
END
GO

-- Foto de la persona dueña de la cuenta (por su empleado). Per_Imagen guarda la dirección de la foto.
CREATE OR ALTER PROCEDURE app.PR_tbPersonas_ImagenPerfil
    @Usu_Id int, @Imagen varchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE p SET Per_Imagen = @Imagen, Per_UsuarioModifica = @Usu_Id, Per_FechaModifica = GETDATE()
    FROM app.tbPersonas p
    JOIN app.tbEmpleados e ON e.Per_Id = p.Per_Id
    JOIN seguridad.tbUsuarios u ON u.Emp_Id = e.Emp_Id
    WHERE u.Usu_Id = @Usu_Id;
    DECLARE @Filas int = @@ROWCOUNT;
    DECLARE @PerId int = (SELECT TOP 1 e.Per_Id FROM app.tbEmpleados e JOIN seguridad.tbUsuarios u ON u.Emp_Id = e.Emp_Id WHERE u.Usu_Id = @Usu_Id);
    SELECT @Filas AS Filas, @PerId AS Per_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbPersonas_PerIdDeUsuario
    @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP 1 CAST(e.Per_Id AS int) AS Per_Id FROM app.tbEmpleados e JOIN seguridad.tbUsuarios u ON u.Emp_Id = e.Emp_Id WHERE u.Usu_Id = @Usu_Id;
END
GO

PRINT 'Script 111 completado.';
GO
