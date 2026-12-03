/* =============================================================================
   103 · Cartas a padres  (espejo de RosarioSIS: Students > Print Letters)

   - Plantillas de carta guardadas (nombre, asunto, cuerpo con campos entre llaves: {alumno},
     {identidad}, {grado}, {seccion}, {encargado}, {saldo_pendiente}, {fecha}, {colegio}…).
   - Se eligen los alumnos (filtros Nivel > Grado > Sección, estado, solo con saldo, o sueltos), se
     arma UNA carta por alumno para su encargado y se imprime en lote. El sistema no envía correos.
   - Registro: cada carta generada queda guardada tal como se imprimió (tbCartasEmitidas) con su
     lote, quién y cuándo. No se edita ni se borra.
   - Saldo: el saldo pendiente sale de finanza.tbCuentasCobrar y solo se entrega a quien tiene
     «Listado de cuentas por cobrar» (la API pone @IncluirSaldo / @PuedeVerSaldo según el usuario).
     Una plantilla que usa {saldo_pendiente} o {cuotas_pendientes} queda marcada (Cpl_UsaSaldo) y
     solo la generan quienes pueden ver el saldo; sus cartas guardadas solo las reabre quien también
     puede verlo.
   - Permisos: «Cartas a padres» (ver y generar: admin, director, secretaria, cajero) y
     «Editar cartas a padres» (crear/editar/quitar plantillas: admin, director, secretaria).
   - Prefijos: Cpl_ plantilla, Cae_ carta emitida.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF OBJECT_ID(N'app.tbCartasPlantillas') IS NULL
BEGIN
    CREATE TABLE app.tbCartasPlantillas
    (
        Cpl_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCartasPlantillas PRIMARY KEY,
        Cpl_Nombre          nvarchar(100) NOT NULL,
        Cpl_Asunto          nvarchar(200) NOT NULL,
        Cpl_Cuerpo          nvarchar(max) NOT NULL,
        Cpl_UsaSaldo        bit NOT NULL CONSTRAINT DF_tbCartasPlantillas_UsaSaldo DEFAULT (0),
        Cpl_EsEliminado     bit NOT NULL CONSTRAINT DF_tbCartasPlantillas_Elim DEFAULT (0),
        Cpl_UsuarioRegistra int NULL,
        Cpl_FechaRegistra   datetime NOT NULL CONSTRAINT DF_tbCartasPlantillas_FReg DEFAULT (GETDATE()),
        Cpl_UsuarioModifica int NULL,
        Cpl_FechaModifica   datetime NULL
    );
END
GO

IF OBJECT_ID(N'app.tbCartasEmitidas') IS NULL
BEGIN
    CREATE TABLE app.tbCartasEmitidas
    (
        Cae_Id      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCartasEmitidas PRIMARY KEY,
        Cae_Lote    uniqueidentifier NOT NULL,
        Cpl_Id      int NULL CONSTRAINT FK_tbCartasEmitidas_Plantilla REFERENCES app.tbCartasPlantillas (Cpl_Id),
        Cae_Plantilla nvarchar(100) NOT NULL,
        Alu_Id      int NOT NULL,
        Cae_Asunto  nvarchar(200) NOT NULL,
        Cae_Cuerpo  nvarchar(max) NOT NULL,
        Cae_ConSaldo bit NOT NULL CONSTRAINT DF_tbCartasEmitidas_ConSaldo DEFAULT (0),
        Cae_Usuario int NULL,
        Cae_Fecha   datetime NOT NULL CONSTRAINT DF_tbCartasEmitidas_Fecha DEFAULT (GETDATE())
    );
    CREATE INDEX IX_tbCartasEmitidas_Lote ON app.tbCartasEmitidas (Cae_Lote);
    CREATE INDEX IX_tbCartasEmitidas_Alumno ON app.tbCartasEmitidas (Alu_Id, Cae_Fecha DESC);
END
GO

/* ───────────── Plantillas ───────────── */

CREATE OR ALTER PROCEDURE app.PR_tbCartasPlantillas_List
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Cpl_Id, Cpl_Nombre, Cpl_Asunto, Cpl_Cuerpo, Cpl_UsaSaldo,
           ISNULL(Cpl_FechaModifica, Cpl_FechaRegistra) AS Cpl_Fecha
    FROM app.tbCartasPlantillas
    WHERE Cpl_EsEliminado = 0
    ORDER BY Cpl_Nombre;
END
GO

-- Codigo: id (>0) · -1 ya hay otra con ese nombre · -2 no existe · -3 faltan datos
CREATE OR ALTER PROCEDURE app.PR_tbCartasPlantillas_Guardar
    @Cpl_Id int = NULL, @Cpl_Nombre nvarchar(100), @Cpl_Asunto nvarchar(200), @Cpl_Cuerpo nvarchar(max), @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Cpl_Nombre = LTRIM(RTRIM(ISNULL(@Cpl_Nombre, N'')));
    SET @Cpl_Asunto = LTRIM(RTRIM(ISNULL(@Cpl_Asunto, N'')));
    IF @Cpl_Nombre = N'' OR @Cpl_Asunto = N'' OR LTRIM(RTRIM(ISNULL(@Cpl_Cuerpo, N''))) = N''
    BEGIN SELECT -3 AS Codigo; RETURN; END

    IF EXISTS (SELECT 1 FROM app.tbCartasPlantillas
               WHERE Cpl_EsEliminado = 0 AND Cpl_Nombre = @Cpl_Nombre AND Cpl_Id <> ISNULL(@Cpl_Id, 0))
    BEGIN SELECT -1 AS Codigo; RETURN; END

    DECLARE @UsaSaldo bit = CASE WHEN @Cpl_Cuerpo LIKE N'%{saldo_pendiente}%' OR @Cpl_Cuerpo LIKE N'%{cuotas_pendientes}%'
                                   OR @Cpl_Asunto LIKE N'%{saldo_pendiente}%' OR @Cpl_Asunto LIKE N'%{cuotas_pendientes}%'
                                 THEN 1 ELSE 0 END;

    IF @Cpl_Id IS NULL OR @Cpl_Id = 0
    BEGIN
        INSERT INTO app.tbCartasPlantillas (Cpl_Nombre, Cpl_Asunto, Cpl_Cuerpo, Cpl_UsaSaldo, Cpl_UsuarioRegistra)
        VALUES (@Cpl_Nombre, @Cpl_Asunto, @Cpl_Cuerpo, @UsaSaldo, @Usuario);
        SELECT CAST(SCOPE_IDENTITY() AS int) AS Codigo;
        RETURN;
    END

    UPDATE app.tbCartasPlantillas
       SET Cpl_Nombre = @Cpl_Nombre, Cpl_Asunto = @Cpl_Asunto, Cpl_Cuerpo = @Cpl_Cuerpo, Cpl_UsaSaldo = @UsaSaldo,
           Cpl_UsuarioModifica = @Usuario, Cpl_FechaModifica = GETDATE()
     WHERE Cpl_Id = @Cpl_Id AND Cpl_EsEliminado = 0;
    SELECT CASE WHEN @@ROWCOUNT = 0 THEN -2 ELSE @Cpl_Id END AS Codigo;
END
GO

-- Quita la plantilla de la lista; las cartas ya emitidas conservan su copia.
CREATE OR ALTER PROCEDURE app.PR_tbCartasPlantillas_Eliminar
    @Cpl_Id int, @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE app.tbCartasPlantillas
       SET Cpl_EsEliminado = 1, Cpl_UsuarioModifica = @Usuario, Cpl_FechaModifica = GETDATE()
     WHERE Cpl_Id = @Cpl_Id AND Cpl_EsEliminado = 0;
    SELECT CASE WHEN @@ROWCOUNT = 0 THEN -2 ELSE @Cpl_Id END AS Codigo;
END
GO

/* ───────────── Opciones de los filtros en cascada ───────────── */

-- @Tipo: 'niveles' · 'grados' (@Padre = Niv_Id) · 'secciones' (@Padre = Cun_Id).
-- Solo salen las opciones que tienen alumnos (no vale elegir un grado vacío).
CREATE OR ALTER PROCEDURE app.PR_tbCartas_Opciones
    @Tipo varchar(20), @Padre int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Tipo = 'niveles'
        SELECT n.Niv_Id AS Id, n.Niv_Descripcion AS Nombre
        FROM app.tbNivelesEducativos n
        WHERE n.Niv_EsEliminado = 0
          AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Niv_Id = n.Niv_Id)
        ORDER BY n.Niv_Id;
    ELSE IF @Tipo = 'grados'
        SELECT g.Cun_Id AS Id, g.Cun_Descripcion AS Nombre
        FROM app.tbCursosNiveles g
        WHERE g.Cun_EsEliminado = 0 AND g.Niv_Id = @Padre
          AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Cun_Id = g.Cun_Id)
        ORDER BY g.Cun_Orden;
    ELSE IF @Tipo = 'secciones'
        SELECT s.Sec_Id AS Id, s.Sec_Descripcion AS Nombre
        FROM app.tbSecciones s
        WHERE s.Sec_EsEliminado = 0
          AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Cun_Id = @Padre AND a.Sec_Id = s.Sec_Id)
        ORDER BY s.Sec_Descripcion;
    ELSE IF @Tipo = 'estados'
        SELECT Est_Id AS Id, Est_Descripcion AS Nombre
        FROM app.tbEstados WHERE Est_EsEliminado = 0 ORDER BY Est_Id;
END
GO

/* ───────────── Destinatarios (y datos para llenar la carta) ─────────────
   Filtros opcionales; @Alu_Ids (lista separada por comas) pide exactamente esos alumnos.
   Saldo = suma de lo pendiente en cuentas por cobrar (todos los años). Sin @IncluirSaldo el saldo
   sale vacío y @SoloConSaldo no filtra. Encargado = el primero ligado al alumno.               */
CREATE OR ALTER PROCEDURE app.PR_tbCartas_Destinatarios
    @Niv_Id int = NULL, @Cun_Id int = NULL, @Sec_Id int = NULL, @Est_Id int = NULL,
    @SoloConSaldo bit = 0, @Buscar nvarchar(100) = NULL, @Alu_Ids nvarchar(max) = NULL,
    @IncluirSaldo bit = 0, @Top int = 600
AS
BEGIN
    SET NOCOUNT ON;
    IF @IncluirSaldo = 0 SET @SoloConSaldo = 0;
    SET @Buscar = NULLIF(LTRIM(RTRIM(@Buscar)), N'');

    SELECT TOP (@Top)
        a.Alu_Id,
        LTRIM(RTRIM(CONCAT(pa.Per_PrimerNombre, ' ', ISNULL(pa.Per_SegundoNombre + ' ', ''),
                           pa.Per_ApellidoPaterno, ' ', ISNULL(pa.Per_ApellidoMaterno, '')))) AS Alu_Nombre,
        pa.Per_Identidad     AS Alu_Identidad,
        niv.Niv_Descripcion  AS Nivel,
        cn.Cun_Descripcion   AS Grado,
        s.Sec_Descripcion    AS Seccion,
        c.Cur_Nombre         AS Curso,
        est.Est_Descripcion  AS Estado,
        LTRIM(RTRIM(CONCAT(pe.Per_PrimerNombre, ' ', ISNULL(pe.Per_SegundoNombre + ' ', ''),
                           pe.Per_ApellidoPaterno, ' ', ISNULL(pe.Per_ApellidoMaterno, '')))) AS Encargado,
        pe.Per_Identidad     AS Encargado_Identidad,
        pe.Per_Telefono      AS Encargado_Telefono,
        CASE WHEN @IncluirSaldo = 1 THEN ISNULL(sd.Saldo, 0) END   AS Saldo,
        CASE WHEN @IncluirSaldo = 1 THEN ISNULL(sd.Cuotas, 0) END  AS Cuotas
    FROM app.tbAlumnos a
    JOIN app.tbPersonas pa          ON pa.Per_Id = a.Per_Id
    LEFT JOIN app.tbCursos c        ON c.Cur_Id = a.Cur_Id
    LEFT JOIN app.tbSecciones s     ON s.Sec_Id = a.Sec_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = a.Niv_Id
    LEFT JOIN app.tbEstados est     ON est.Est_Id = a.Est_Id
    OUTER APPLY (SELECT TOP 1 ea.Enc_Id FROM app.tbEncargados_tbAlumnos ea
                 WHERE ea.Alu_Id = a.Alu_Id ORDER BY ea.Enc_Id) rel
    LEFT JOIN app.tbEncargados enc  ON enc.Enc_Id = rel.Enc_Id
    LEFT JOIN app.tbPersonas pe     ON pe.Per_Id = enc.Per_Id
    OUTER APPLY (SELECT SUM(cc.Cco_MontoPendiente) AS Saldo, COUNT(*) AS Cuotas
                 FROM finanza.tbCuentasCobrar cc
                 WHERE cc.Alu_Id = a.Alu_Id AND cc.Cco_EsEliminado = 0 AND cc.Cco_MontoPendiente > 0) sd
    WHERE pa.Per_EsEliminado = 0
      AND (@Niv_Id IS NULL OR a.Niv_Id = @Niv_Id)
      AND (@Cun_Id IS NULL OR a.Cun_Id = @Cun_Id)
      AND (@Sec_Id IS NULL OR a.Sec_Id = @Sec_Id)
      AND (@Est_Id IS NULL OR a.Est_Id = @Est_Id)
      AND (@SoloConSaldo = 0 OR ISNULL(sd.Saldo, 0) > 0)
      AND (@Buscar IS NULL OR CONCAT(pa.Per_PrimerNombre, ' ', pa.Per_SegundoNombre, ' ', pa.Per_ApellidoPaterno, ' ',
                                     pa.Per_ApellidoMaterno, ' ', pa.Per_Identidad) LIKE N'%' + @Buscar + N'%')
      AND (@Alu_Ids IS NULL OR a.Alu_Id IN (SELECT TRY_CAST(value AS int) FROM STRING_SPLIT(@Alu_Ids, ',')))
    ORDER BY cn.Cun_Orden, s.Sec_Descripcion, pa.Per_ApellidoPaterno, pa.Per_PrimerNombre;
END
GO

/* ───────────── Registro de cartas generadas ─────────────
   @Cartas = JSON: [{"Alu_Id":1,"Asunto":"...","Cuerpo":"<p>..</p>"}, ...]
   Devuelve cuántas guardó, o -1 plantilla inexistente · -2 la plantilla usa saldo y el usuario no
   puede verlo · -3 no llegó ninguna carta.                                                      */
CREATE OR ALTER PROCEDURE app.PR_tbCartasEmitidas_Registrar
    @Cae_Lote uniqueidentifier, @Cpl_Id int, @Cartas nvarchar(max), @Usuario int = NULL, @PuedeVerSaldo bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Nombre nvarchar(100), @UsaSaldo bit;
    SELECT @Nombre = Cpl_Nombre, @UsaSaldo = Cpl_UsaSaldo
    FROM app.tbCartasPlantillas WHERE Cpl_Id = @Cpl_Id AND Cpl_EsEliminado = 0;
    IF @Nombre IS NULL BEGIN SELECT -1 AS Codigo; RETURN; END
    IF @UsaSaldo = 1 AND ISNULL(@PuedeVerSaldo, 0) = 0 BEGIN SELECT -2 AS Codigo; RETURN; END
    IF ISJSON(@Cartas) <> 1 BEGIN SELECT -3 AS Codigo; RETURN; END

    -- La hora se guarda en hora de Honduras (el servidor de la base trabaja en UTC).
    DECLARE @Ahora datetime = CAST(SYSUTCDATETIME() AT TIME ZONE 'UTC' AT TIME ZONE 'Central America Standard Time' AS datetime);
    INSERT INTO app.tbCartasEmitidas (Cae_Lote, Cpl_Id, Cae_Plantilla, Alu_Id, Cae_Asunto, Cae_Cuerpo, Cae_ConSaldo, Cae_Usuario, Cae_Fecha)
    SELECT @Cae_Lote, @Cpl_Id, @Nombre, j.Alu_Id, LEFT(j.Asunto, 200), j.Cuerpo, @UsaSaldo, @Usuario, @Ahora
    FROM OPENJSON(@Cartas) WITH (Alu_Id int '$.Alu_Id', Asunto nvarchar(200) '$.Asunto', Cuerpo nvarchar(max) '$.Cuerpo') j
    WHERE j.Alu_Id > 0 AND ISNULL(j.Cuerpo, N'') <> N'';

    SELECT CASE WHEN @@ROWCOUNT = 0 THEN -3 ELSE @@ROWCOUNT END AS Codigo;
END
GO

-- Historial: lo más reciente primero. Sin cuerpo (para eso está PR_tbCartasEmitidas_Lote).
CREATE OR ALTER PROCEDURE app.PR_tbCartasEmitidas_List
    @Alu_Id int = NULL, @Top int = 300
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (@Top)
        e.Cae_Id, e.Cae_Lote, e.Cae_Plantilla, e.Alu_Id,
        LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno, ' ', ISNULL(p.Per_ApellidoMaterno, '')))) AS Alu_Nombre,
        cn.Cun_Descripcion AS Grado, s.Sec_Descripcion AS Seccion,
        e.Cae_Asunto, e.Cae_ConSaldo, e.Cae_Fecha,
        u.Usu_Name AS Cae_UsuarioNombre,
        (SELECT COUNT(*) FROM app.tbCartasEmitidas x WHERE x.Cae_Lote = e.Cae_Lote) AS Cae_TotalLote
    FROM app.tbCartasEmitidas e
    JOIN app.tbAlumnos a ON a.Alu_Id = e.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = e.Cae_Usuario
    WHERE (@Alu_Id IS NULL OR e.Alu_Id = @Alu_Id)
    ORDER BY e.Cae_Fecha DESC, e.Cae_Id DESC;
END
GO

-- Las cartas de un lote (@Cae_Lote) o una sola (@Cae_Id), con su texto. Si la carta usó el saldo y
-- el usuario no puede verlo, el texto sale vacío (Cae_Bloqueada = 1).
CREATE OR ALTER PROCEDURE app.PR_tbCartasEmitidas_Lote
    @Cae_Lote uniqueidentifier = NULL, @Cae_Id int = NULL, @PuedeVerSaldo bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        e.Cae_Id, e.Cae_Lote, e.Cae_Plantilla, e.Alu_Id,
        LTRIM(RTRIM(CONCAT(p.Per_PrimerNombre, ' ', p.Per_ApellidoPaterno, ' ', ISNULL(p.Per_ApellidoMaterno, '')))) AS Alu_Nombre,
        e.Cae_Fecha,
        u.Usu_Name AS Cae_UsuarioNombre,
        CAST(CASE WHEN e.Cae_ConSaldo = 1 AND ISNULL(@PuedeVerSaldo, 0) = 0 THEN 1 ELSE 0 END AS bit) AS Cae_Bloqueada,
        CASE WHEN e.Cae_ConSaldo = 1 AND ISNULL(@PuedeVerSaldo, 0) = 0 THEN NULL ELSE e.Cae_Asunto END AS Cae_Asunto,
        CASE WHEN e.Cae_ConSaldo = 1 AND ISNULL(@PuedeVerSaldo, 0) = 0 THEN NULL ELSE e.Cae_Cuerpo END AS Cae_Cuerpo
    FROM app.tbCartasEmitidas e
    JOIN app.tbAlumnos a ON a.Alu_Id = e.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = e.Cae_Usuario
    WHERE (@Cae_Lote IS NOT NULL AND e.Cae_Lote = @Cae_Lote) OR (@Cae_Id IS NOT NULL AND e.Cae_Id = @Cae_Id)
    ORDER BY e.Cae_Id;
END
GO

/* ───────────── Permisos ───────────── */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Cartas a padres',        N'|admin|director|secretaria|cajero|'),
    (N'Editar cartas a padres', N'|admin|director|secretaria|');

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

/* ───────────── Plantillas de ejemplo ───────────── */
IF NOT EXISTS (SELECT 1 FROM app.tbCartasPlantillas WHERE Cpl_Nombre = N'Citación a reunión de padres')
INSERT INTO app.tbCartasPlantillas (Cpl_Nombre, Cpl_Asunto, Cpl_Cuerpo) VALUES (
    N'Citación a reunión de padres',
    N'Citación a reunión de padres de familia',
    N'<p>Estimado(a) {encargado}:</p>'
  + N'<p>Por este medio le saludamos cordialmente y le <strong>citamos</strong> a una reunión en {colegio}, para tratar asuntos relacionados con el desempeño de su hijo(a) <strong>{alumno}</strong>, alumno(a) de {grado}, sección {seccion}.</p>'
  + N'<p>Fecha y hora de la reunión: ______________________________</p>'
  + N'<p>Su presencia es muy importante. Si no puede asistir, le pedimos comunicarse con la Secretaría para fijar otra fecha.</p>'
  + N'<p>Atentamente,</p>');

IF NOT EXISTS (SELECT 1 FROM app.tbCartasPlantillas WHERE Cpl_Nombre = N'Aviso de saldo pendiente')
INSERT INTO app.tbCartasPlantillas (Cpl_Nombre, Cpl_Asunto, Cpl_Cuerpo, Cpl_UsaSaldo) VALUES (
    N'Aviso de saldo pendiente',
    N'Aviso de saldo pendiente de pago',
    N'<p>Estimado(a) {encargado}:</p>'
  + N'<p>Le informamos que, a la fecha de hoy ({fecha}), el alumno(a) <strong>{alumno}</strong> ({grado}, sección {seccion}) tiene <strong>{cuotas_pendientes}</strong> cuota(s) pendiente(s) de pago, por un saldo total de <strong>{saldo_pendiente}</strong>.</p>'
  + N'<p>Le pedimos pasar por la caja de {colegio} para ponerse al día. Si ya realizó el pago, haga caso omiso de este aviso o presente su recibo en la Secretaría.</p>'
  + N'<p>Atentamente,</p>', 1);

IF NOT EXISTS (SELECT 1 FROM app.tbCartasPlantillas WHERE Cpl_Nombre = N'Permiso de salida')
INSERT INTO app.tbCartasPlantillas (Cpl_Nombre, Cpl_Asunto, Cpl_Cuerpo) VALUES (
    N'Permiso de salida',
    N'Permiso de salida de {alumno}',
    N'<p>Estimado(a) {encargado}:</p>'
  + N'<p>Le solicitamos su autorización para que el alumno(a) <strong>{alumno}</strong>, de {grado}, sección {seccion}, con identidad {identidad}, pueda salir de {colegio} el día ______________ para: ______________________________.</p>'
  + N'<p>Si está de acuerdo, firme y devuelva este documento con su hijo(a).</p>'
  + N'<p>Yo, {encargado}, <strong>autorizo</strong> la salida indicada.</p>'
  + N'<p>Firma: ______________________________   Fecha: ______________</p>');
GO
