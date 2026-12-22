/* =============================================================================
   110 · Correo saliente y adjuntos genéricos (piezas compartidas)

   Bandeja de correos (app.tbCorreosSalida)
   - El ADM (Web) manda el correo por SMTP. Si no hay SMTP configurado queda en modo prueba:
     el correo se guarda aquí con estado 'En prueba' y no falla nada.
   - Cor_Sensible = 1 (enlaces de contraseña): al quedar 'Enviado' el cuerpo se borra.
   - Pantalla "Bandeja de correos" (grupo Seguridad): solo la ve el rol admin (el admin pasa todo).

   Adjuntos (app.tbAdjuntos)
   - Cualquier pantalla puede colgar archivos de una entidad (Pago, Gasto, Deposito, Permiso,
     Anuncio, Mensaje, Tarea...). Los archivos viven en App_Data/adjuntos/<entidad>/ del ADM;
     aquí solo está el registro (nombre original, ruta, tipo, tamaño, quién y cuándo).
   Idempotente.
   ============================================================================= */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'app.tbCorreosSalida') IS NULL
BEGIN
    CREATE TABLE app.tbCorreosSalida (
        Cor_Id          int IDENTITY(1,1) CONSTRAINT PK_tbCorreosSalida PRIMARY KEY,
        Cor_Para        nvarchar(300)  NOT NULL,
        Cor_Asunto      nvarchar(300)  NOT NULL,
        Cor_Cuerpo      nvarchar(max)  NULL,
        Cor_Estado      varchar(12)    NOT NULL CONSTRAINT CK_tbCorreosSalida_Estado CHECK (Cor_Estado IN ('Enviado','En prueba','Error')),
        Cor_Error       nvarchar(1000) NULL,
        Cor_Origen      nvarchar(100)  NULL,
        Usu_Id          int            NULL,
        Cor_Sensible    bit            NOT NULL CONSTRAINT DF_tbCorreosSalida_Sensible DEFAULT (0),
        Cor_Intentos    int            NOT NULL CONSTRAINT DF_tbCorreosSalida_Intentos DEFAULT (1),
        Cor_Fecha       datetime       NOT NULL CONSTRAINT DF_tbCorreosSalida_Fecha DEFAULT (GETDATE()),
        Cor_FechaEnvio  datetime       NULL
    );
    CREATE INDEX IX_tbCorreosSalida_Estado_Fecha ON app.tbCorreosSalida (Cor_Estado, Cor_Fecha DESC);
END
GO

IF OBJECT_ID(N'app.tbAdjuntos') IS NULL
BEGIN
    CREATE TABLE app.tbAdjuntos (
        Adj_Id        int IDENTITY(1,1) CONSTRAINT PK_tbAdjuntos PRIMARY KEY,
        Adj_Entidad   varchar(30)    NOT NULL,   -- 'Pago','Gasto','Deposito','Permiso','Anuncio','Mensaje','Tarea'
        Adj_EntidadId int            NOT NULL,
        Adj_Nombre    nvarchar(255)  NOT NULL,   -- nombre original
        Adj_Ruta      nvarchar(400)  NOT NULL,   -- relativa a App_Data/adjuntos
        Adj_Tipo      varchar(100)   NOT NULL,   -- tipo MIME
        Adj_Tamano    int            NOT NULL,   -- bytes
        Usu_Id        int            NOT NULL,
        Adj_Fecha     datetime       NOT NULL CONSTRAINT DF_tbAdjuntos_Fecha DEFAULT (GETDATE()),
        Adj_EsActivo  bit            NOT NULL CONSTRAINT DF_tbAdjuntos_Activo DEFAULT (1)
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_tbAdjuntos_Entidad' AND object_id = OBJECT_ID(N'app.tbAdjuntos'))
    CREATE INDEX IX_tbAdjuntos_Entidad ON app.tbAdjuntos (Adj_Entidad, Adj_EntidadId) WHERE Adj_EsActivo = 1;
GO

/* ───────────── Correos ───────────── */
CREATE OR ALTER PROCEDURE app.PR_tbCorreosSalida_Insert
    @Para nvarchar(300), @Asunto nvarchar(300), @Cuerpo nvarchar(max),
    @Estado varchar(12), @Error nvarchar(1000) = NULL, @Origen nvarchar(100) = NULL,
    @Usu_Id int = NULL, @Sensible bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO app.tbCorreosSalida (Cor_Para, Cor_Asunto, Cor_Cuerpo, Cor_Estado, Cor_Error, Cor_Origen, Usu_Id, Cor_Sensible, Cor_FechaEnvio)
    VALUES (@Para, @Asunto,
            CASE WHEN @Sensible = 1 AND @Estado = 'Enviado' THEN N'(contenido oculto: el correo tenía un enlace personal)' ELSE @Cuerpo END,
            @Estado, @Error, @Origen, @Usu_Id, @Sensible,
            CASE WHEN @Estado = 'Enviado' THEN GETDATE() END);
    SELECT CAST(SCOPE_IDENTITY() AS int) AS Cor_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbCorreosSalida_List
    @Estado varchar(12) = NULL, @Top int = 300
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (@Top) c.Cor_Id, c.Cor_Para, c.Cor_Asunto, c.Cor_Estado, c.Cor_Error, c.Cor_Origen, c.Cor_Intentos,
           c.Cor_Fecha, c.Cor_FechaEnvio, u.Usu_Name AS Usu_Origen
    FROM app.tbCorreosSalida c
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = c.Usu_Id
    WHERE @Estado IS NULL OR c.Cor_Estado = @Estado
    ORDER BY c.Cor_Fecha DESC, c.Cor_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbCorreosSalida_Find
    @Cor_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Cor_Id, c.Cor_Para, c.Cor_Asunto, c.Cor_Cuerpo, c.Cor_Estado, c.Cor_Error, c.Cor_Origen, c.Cor_Sensible,
           c.Cor_Intentos, c.Cor_Fecha, c.Cor_FechaEnvio
    FROM app.tbCorreosSalida c WHERE c.Cor_Id = @Cor_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbCorreosSalida_Actualizar
    @Cor_Id int, @Estado varchar(12), @Error nvarchar(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbCorreosSalida
    SET Cor_Estado = @Estado, Cor_Error = @Error, Cor_Intentos = Cor_Intentos + 1,
        Cor_FechaEnvio = CASE WHEN @Estado = 'Enviado' THEN GETDATE() ELSE Cor_FechaEnvio END,
        Cor_Cuerpo = CASE WHEN @Estado = 'Enviado' AND Cor_Sensible = 1
                          THEN N'(contenido oculto: el correo tenía un enlace personal)' ELSE Cor_Cuerpo END
    WHERE Cor_Id = @Cor_Id;
    SELECT @@ROWCOUNT AS Filas;
END
GO

/* ───────────── Adjuntos ───────────── */
CREATE OR ALTER PROCEDURE app.PR_tbAdjuntos_Insert
    @Entidad varchar(30), @EntidadId int, @Nombre nvarchar(255), @Ruta nvarchar(400),
    @Tipo varchar(100), @Tamano int, @Usu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO app.tbAdjuntos (Adj_Entidad, Adj_EntidadId, Adj_Nombre, Adj_Ruta, Adj_Tipo, Adj_Tamano, Usu_Id)
    VALUES (@Entidad, @EntidadId, @Nombre, @Ruta, @Tipo, @Tamano, @Usu_Id);
    SELECT CAST(SCOPE_IDENTITY() AS int) AS Adj_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbAdjuntos_ListByEntidad
    @Entidad varchar(30), @EntidadId int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT a.Adj_Id, a.Adj_Entidad, a.Adj_EntidadId, a.Adj_Nombre, a.Adj_Tipo, a.Adj_Tamano, a.Adj_Fecha, a.Usu_Id, u.Usu_Name AS Usu_Nombre
    FROM app.tbAdjuntos a
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = a.Usu_Id
    WHERE a.Adj_Entidad = @Entidad AND a.Adj_EntidadId = @EntidadId AND a.Adj_EsActivo = 1
    ORDER BY a.Adj_Fecha DESC, a.Adj_Id DESC;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbAdjuntos_Find
    @Adj_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Adj_Id, Adj_Entidad, Adj_EntidadId, Adj_Nombre, Adj_Ruta, Adj_Tipo, Adj_Tamano, Usu_Id, Adj_Fecha
    FROM app.tbAdjuntos WHERE Adj_Id = @Adj_Id AND Adj_EsActivo = 1;
END
GO

CREATE OR ALTER PROCEDURE app.PR_tbAdjuntos_Remove
    @Adj_Id int
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbAdjuntos SET Adj_EsActivo = 0 WHERE Adj_Id = @Adj_Id AND Adj_EsActivo = 1;
    SELECT @@ROWCOUNT AS Filas;
END
GO

/* ───────────── Pantalla: Bandeja de correos (solo admin) ───────────── */
IF NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Bandeja de correos')
    INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
    VALUES (N'Bandeja de correos', 1, 0, 'Seguridad');
GO

-- El rol admin pasa todo por nombre de rol; aun así se le asigna para que aparezca en la matriz de permisos.
INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT 1, p.Pan_Id FROM seguridad.tbPantallas p
WHERE p.Pan_Descripcion = N'Bandeja de correos'
  AND NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas x WHERE x.Rol_Id = 1 AND x.Pan_Id = p.Pan_Id);
GO

PRINT 'Script 110 completado.';
GO
