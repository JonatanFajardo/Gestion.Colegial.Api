/* =============================================================================
   098 · Biblioteca (espejo de la biblioteca de Skuul: library_titles, library_copies,
         library_loans, library_reservations, library_lending_rules)

   - Catálogo: un TÍTULO es el libro (título, autores, ISBN, editorial, año, materia, categoría,
     tipo: libro de biblioteca o libro de texto); un EJEMPLAR es el objeto en el estante, con su
     código (el que se escanea en el mostrador, único) y su estado físico:
       disponible (en el estante) · danado (dañado / en reparación) · perdido · baja (dado de baja).
     "Prestado" y "reservado" no se guardan: salen de un préstamo abierto o de una reserva
     apartada (vista app.vwBibliotecaEjemplares). Un ejemplar dado de baja no vuelve.
   - Mostrador: prestar a un alumno o empleado activo por código, devolver (bien, dañado o
     perdido), renovar y prestar un libro de texto a toda una sección (todo o nada).
       · Libros de biblioteca: vencen a los días de la regla de su tipo de lector y cuentan en
         el máximo de libros a la vez.
       · Libros de texto: vencen al fin del año escolar activo, no cuentan en el máximo y no se
         renuevan.
       · Renovar suma otro período a la fecha de vencimiento; no se renueva un préstamo atrasado,
         ni uno cuyo título espera otra persona, ni el de alguien que ya no está activo
         (app.FN_Biblioteca_MotivoNoRenovar, la usan el mostrador y el procedimiento).
   - Cola de reservas: se reserva un TÍTULO (cualquier ejemplar sirve). Si hay un ejemplar libre
     se aparta de una vez para el primero de la cola, durante los días de la regla; al devolverse
     un ejemplar pasa al siguiente (PR_Biblioteca_ApartarSiguiente). Un apartado que nadie retira
     vence (PR_Biblioteca_VencerApartados, se corre al leer el mostrador, la cola y el resumen).
   - Multas: al devolver con atraso un ALUMNO, multa = días de atraso × multa por día, con tope
     opcional por préstamo. Queda pendiente hasta que el mostrador la carga a la cuenta del
     alumno (finanza.tbCuentasCobrar, concepto «Multa de biblioteca») o la condona con motivo.
     A los empleados no se les cobra multa (Skuul solo cobra a cuentas de alumnos).
     El índice UX_CuentaCobrar_AlumnoMesAnio admite un cargo por concepto, alumno y mes: la multa
     se suma al cargo de multa pendiente del mes; si el mes ya tiene uno pagado, a otro cargo de
     multa pendiente del alumno, y si no hay, va en el siguiente mes libre.
   - Permisos (seguridad.tbPantallas):
       Catálogo de biblioteca  = ver catálogo, ejemplares y quién tiene cada uno (admin, secretaria,
                                 director, docente)
       Administrar biblioteca  = crear y editar títulos y ejemplares, dar de baja, reglas (admin,
                                 secretaria)
       Mostrador de biblioteca = prestar, devolver, renovar, reservas y multas (admin, secretaria)
     El portal de padres lee con «Portal de padres» y solo a los hijos del encargado.
   - Prefijos: Bti_ (títulos), Bej_ (ejemplares), Bpr_ (préstamos), Bre_ (reservas),
     Brg_ (reglas).

   Solo agrega objetos nuevos y el concepto de pago «Multa de biblioteca»; se puede ejecutar
   varias veces. Crear SIEMPRE con QUOTED_IDENTIFIER ON (índices filtrados).
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Tablas */
IF OBJECT_ID('app.tbBibliotecaReglas') IS NULL
BEGIN
    CREATE TABLE app.tbBibliotecaReglas
    (
        Brg_Id                   tinyint       NOT NULL CONSTRAINT PK_tbBibliotecaReglas PRIMARY KEY
                                                        CONSTRAINT CK_tbBibliotecaReglas_Unica CHECK (Brg_Id = 1),
        Brg_DiasAlumno           smallint      NOT NULL CONSTRAINT DF_tbBibliotecaReglas_DiasAlu DEFAULT (14),
        Brg_DiasEmpleado         smallint      NOT NULL CONSTRAINT DF_tbBibliotecaReglas_DiasEmp DEFAULT (30),
        Brg_RenovacionesAlumno   tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaReglas_RenAlu DEFAULT (1),
        Brg_RenovacionesEmpleado tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaReglas_RenEmp DEFAULT (2),
        Brg_MaxAlumno            tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaReglas_MaxAlu DEFAULT (3),
        Brg_MaxEmpleado          tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaReglas_MaxEmp DEFAULT (10),
        Brg_DiasApartado         tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaReglas_Apartado DEFAULT (3),
        Brg_MultaDia             decimal(10,2) NOT NULL CONSTRAINT DF_tbBibliotecaReglas_Multa DEFAULT (0),
        Brg_TopeMulta            decimal(10,2) NULL,
        Brg_UsuarioModifica      int           NULL,
        Brg_FechaModifica        datetime      NULL
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaReglas WHERE Brg_Id = 1)
    INSERT INTO app.tbBibliotecaReglas (Brg_Id, Brg_MultaDia, Brg_TopeMulta) VALUES (1, 5.00, 100.00);
GO

IF OBJECT_ID('app.tbBibliotecaTitulos') IS NULL
BEGIN
    CREATE TABLE app.tbBibliotecaTitulos
    (
        Bti_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbBibliotecaTitulos PRIMARY KEY,
        Bti_Titulo          nvarchar(255)  NOT NULL,
        Bti_Autores         nvarchar(255)  NULL,
        Bti_Isbn            varchar(20)    NULL,
        Bti_Editorial       nvarchar(120)  NULL,
        Bti_AnioPublicacion smallint       NULL,
        Mat_Id              int            NULL CONSTRAINT FK_tbBibliotecaTitulos_tbMaterias REFERENCES app.tbMaterias (Mat_Id),
        Bti_Categoria       nvarchar(80)   NULL,
        Bti_Tipo            varchar(10)    NOT NULL CONSTRAINT DF_tbBibliotecaTitulos_Tipo DEFAULT ('biblioteca')
                                                    CONSTRAINT CK_tbBibliotecaTitulos_Tipo CHECK (Bti_Tipo IN ('biblioteca', 'texto')),
        Bti_Resumen         nvarchar(1000) NULL,
        Bti_EsEliminado     bit            NOT NULL CONSTRAINT DF_tbBibliotecaTitulos_Eliminado DEFAULT (0),
        Bti_UsuarioRegistra int            NULL,
        Bti_FechaRegistra   datetime       NOT NULL CONSTRAINT DF_tbBibliotecaTitulos_Fecha DEFAULT (GETDATE()),
        Bti_UsuarioModifica int            NULL,
        Bti_FechaModifica   datetime       NULL
    );
    CREATE UNIQUE INDEX UX_tbBibliotecaTitulos_Isbn ON app.tbBibliotecaTitulos (Bti_Isbn)
        WHERE Bti_Isbn IS NOT NULL AND Bti_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbBibliotecaEjemplares') IS NULL
BEGIN
    CREATE TABLE app.tbBibliotecaEjemplares
    (
        Bej_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbBibliotecaEjemplares PRIMARY KEY,
        Bti_Id              int           NOT NULL CONSTRAINT FK_tbBibliotecaEjemplares_Titulo REFERENCES app.tbBibliotecaTitulos (Bti_Id),
        Bej_Codigo          nvarchar(60)  NOT NULL CONSTRAINT UQ_tbBibliotecaEjemplares_Codigo UNIQUE,
        Bej_Estado          varchar(12)   NOT NULL CONSTRAINT DF_tbBibliotecaEjemplares_Estado DEFAULT ('disponible')
                                                   CONSTRAINT CK_tbBibliotecaEjemplares_Estado CHECK (Bej_Estado IN ('disponible', 'danado', 'perdido', 'baja')),
        Bej_Ubicacion       nvarchar(60)  NULL,
        Bej_Nota            nvarchar(300) NULL,
        Bej_UsuarioRegistra int           NULL,
        Bej_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbBibliotecaEjemplares_Fecha DEFAULT (GETDATE()),
        Bej_UsuarioModifica int           NULL,
        Bej_FechaModifica   datetime      NULL
    );
    CREATE INDEX IX_tbBibliotecaEjemplares_Titulo ON app.tbBibliotecaEjemplares (Bti_Id);
END
GO

IF OBJECT_ID('app.tbBibliotecaPrestamos') IS NULL
BEGIN
    CREATE TABLE app.tbBibliotecaPrestamos
    (
        Bpr_Id               int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbBibliotecaPrestamos PRIMARY KEY,
        Bej_Id               int           NOT NULL CONSTRAINT FK_tbBibliotecaPrestamos_Ejemplar REFERENCES app.tbBibliotecaEjemplares (Bej_Id),
        Alu_Id               int           NULL CONSTRAINT FK_tbBibliotecaPrestamos_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Emp_Id               int           NULL CONSTRAINT FK_tbBibliotecaPrestamos_Empleado REFERENCES app.tbEmpleados (Emp_Id),
        Bpr_Lector           AS (CAST(CASE WHEN Alu_Id IS NOT NULL THEN 'alumno' ELSE 'empleado' END AS varchar(10))),
        Bpr_LectorId         AS (ISNULL(Alu_Id, Emp_Id)),
        Bpr_FechaPrestamo    date          NOT NULL,
        Bpr_FechaVence       date          NOT NULL,
        Bpr_Renovaciones     tinyint       NOT NULL CONSTRAINT DF_tbBibliotecaPrestamos_Renov DEFAULT (0),
        Bpr_FechaDevolucion  date          NULL,
        Bpr_EstadoDevolucion varchar(10)   NULL CONSTRAINT CK_tbBibliotecaPrestamos_EstadoDev CHECK (Bpr_EstadoDevolucion IN ('bien', 'danado', 'perdido')),
        Bpr_DiasAtraso       int           NOT NULL CONSTRAINT DF_tbBibliotecaPrestamos_Atraso DEFAULT (0),
        Bpr_Multa            decimal(10,2) NOT NULL CONSTRAINT DF_tbBibliotecaPrestamos_Multa DEFAULT (0),
        Bpr_MultaEstado      varchar(10)   NULL CONSTRAINT CK_tbBibliotecaPrestamos_MultaEstado CHECK (Bpr_MultaEstado IN ('pendiente', 'cargada', 'condonada')),
        Bpr_MultaMotivo      nvarchar(300) NULL,
        Cco_Id               int           NULL CONSTRAINT FK_tbBibliotecaPrestamos_Cargo REFERENCES finanza.tbCuentasCobrar (Cco_Id),
        Bpr_MultaUsuario     int           NULL,
        Bpr_MultaFecha       datetime      NULL,
        Sea_Id               int           NULL CONSTRAINT FK_tbBibliotecaPrestamos_Seccion REFERENCES app.tbSeccionesAnio (Sea_Id),
        Bpr_UsuarioPresta    int           NULL,
        Bpr_UsuarioRecibe    int           NULL,
        Bpr_FechaRegistra    datetime      NOT NULL CONSTRAINT DF_tbBibliotecaPrestamos_Fecha DEFAULT (GETDATE()),
        CONSTRAINT CK_tbBibliotecaPrestamos_Lector CHECK ((Alu_Id IS NULL AND Emp_Id IS NOT NULL) OR (Alu_Id IS NOT NULL AND Emp_Id IS NULL))
    );
    -- Un ejemplar no puede estar prestado dos veces a la vez.
    CREATE UNIQUE INDEX UX_tbBibliotecaPrestamos_Abierto ON app.tbBibliotecaPrestamos (Bej_Id) WHERE Bpr_FechaDevolucion IS NULL;
    CREATE INDEX IX_tbBibliotecaPrestamos_Alumno ON app.tbBibliotecaPrestamos (Alu_Id) WHERE Alu_Id IS NOT NULL;
    CREATE INDEX IX_tbBibliotecaPrestamos_Empleado ON app.tbBibliotecaPrestamos (Emp_Id) WHERE Emp_Id IS NOT NULL;
END
GO

IF OBJECT_ID('app.tbBibliotecaReservas') IS NULL
BEGIN
    CREATE TABLE app.tbBibliotecaReservas
    (
        Bre_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbBibliotecaReservas PRIMARY KEY,
        Bti_Id              int          NOT NULL CONSTRAINT FK_tbBibliotecaReservas_Titulo REFERENCES app.tbBibliotecaTitulos (Bti_Id),
        Alu_Id              int          NULL CONSTRAINT FK_tbBibliotecaReservas_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Emp_Id              int          NULL CONSTRAINT FK_tbBibliotecaReservas_Empleado REFERENCES app.tbEmpleados (Emp_Id),
        Bre_Lector          AS (CAST(CASE WHEN Alu_Id IS NOT NULL THEN 'alumno' ELSE 'empleado' END AS varchar(10))),
        Bre_LectorId        AS (ISNULL(Alu_Id, Emp_Id)),
        Bre_Estado          varchar(10)  NOT NULL CONSTRAINT DF_tbBibliotecaReservas_Estado DEFAULT ('espera')
                                                  CONSTRAINT CK_tbBibliotecaReservas_Estado CHECK (Bre_Estado IN ('espera', 'apartado', 'retirado', 'cancelado', 'vencido')),
        Bre_FechaReserva    date         NOT NULL,
        Bej_Id              int          NULL CONSTRAINT FK_tbBibliotecaReservas_Ejemplar REFERENCES app.tbBibliotecaEjemplares (Bej_Id),
        Bre_FechaApartado   date         NULL,
        Bre_ApartadoHasta   date         NULL,
        Bre_FechaCierre     date         NULL,
        Bre_UsuarioRegistra int          NULL,
        Bre_UsuarioCierra   int          NULL,
        Bre_FechaRegistra   datetime     NOT NULL CONSTRAINT DF_tbBibliotecaReservas_Fecha DEFAULT (GETDATE()),
        CONSTRAINT CK_tbBibliotecaReservas_Lector CHECK ((Alu_Id IS NULL AND Emp_Id IS NOT NULL) OR (Alu_Id IS NOT NULL AND Emp_Id IS NULL))
    );
    -- Un ejemplar se aparta para una sola persona.
    CREATE UNIQUE INDEX UX_tbBibliotecaReservas_Apartado ON app.tbBibliotecaReservas (Bej_Id) WHERE Bre_Estado = 'apartado';
    CREATE INDEX IX_tbBibliotecaReservas_Titulo ON app.tbBibliotecaReservas (Bti_Id, Bre_Estado);
END
GO

/* ---------------------------------------------------------------- Funciones y vistas */

-- Fecha de hoy en Honduras (UTC-6 todo el año, sin horario de verano).
CREATE OR ALTER FUNCTION app.FN_Biblioteca_Hoy ()
RETURNS date
AS
BEGIN
    RETURN CAST(SWITCHOFFSET(SYSDATETIMEOFFSET(), '-06:00') AS date);
END
GO

-- Año escolar activo (app.tbConfiguracion, clave anio_lectivo_activo_id).
CREATE OR ALTER FUNCTION app.FN_Biblioteca_AnioActivo ()
RETURNS int
AS
BEGIN
    RETURN (SELECT TOP (1) TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = N'anio_lectivo_activo_id');
END
GO

-- Quién puede llevarse un libro: alumnos y empleados, con su detalle (sección del año activo o cargo).
CREATE OR ALTER VIEW app.vwBibliotecaLectores
AS
SELECT CAST('alumno' AS varchar(10)) AS Tipo, a.Alu_Id AS Id, a.Alu_Id, CAST(NULL AS int) AS Emp_Id,
       CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                       NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(250)) AS Nombre,
       p.Per_Identidad AS Identidad,
       CAST(NULL AS varchar(20)) AS Codigo,
       CAST(COALESCE(m.Sea_Nombre, NULLIF(CONCAT_WS(N' · ', cn.Cun_Descripcion, s.Sec_Descripcion), N'')) AS nvarchar(150)) AS Detalle,
       CAST(CASE WHEN ISNULL(p.Per_EsEliminado, 0) = 0 AND ISNULL(a.Est_Id, 1) = 1 THEN 1 ELSE 0 END AS bit) AS EsActivo
FROM app.tbAlumnos a
JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
OUTER APPLY (SELECT TOP (1) sa.Sea_Nombre
             FROM app.tbMatriculaAnio ma
             JOIN app.tbSeccionesAnio sa ON sa.Sea_Id = ma.Sea_Id
             WHERE ma.Alu_Id = a.Alu_Id AND ma.Mta_EsEliminado = 0 AND ma.Mta_Estado = 1
               AND ma.Ani_Id = (SELECT TOP (1) TRY_CAST(c.Con_Valor AS int) FROM app.tbConfiguracion c WHERE c.Con_Clave = N'anio_lectivo_activo_id')
             ORDER BY ma.Mta_Id DESC) m
UNION ALL
SELECT CAST('empleado' AS varchar(10)), e.Emp_Id, NULL, e.Emp_Id,
       CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                       NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(250)),
       p.Per_Identidad,
       CAST(e.Emp_Codigo AS varchar(20)),
       CAST(ISNULL(c.Car_Descripcion, N'Empleado') AS nvarchar(150)),
       CAST(CASE WHEN ISNULL(p.Per_EsEliminado, 0) = 0 AND ISNULL(p.Per_EsActivo, 1) = 1 THEN 1 ELSE 0 END AS bit)
FROM app.tbEmpleados e
JOIN app.tbPersonas p ON p.Per_Id = e.Per_Id
LEFT JOIN app.tbCargos c ON c.Car_Id = e.Car_Id;
GO

-- Cada ejemplar con su estado actual: prestado (préstamo abierto), reservado (apartado) o su estado físico.
CREATE OR ALTER VIEW app.vwBibliotecaEjemplares
AS
SELECT e.Bej_Id, e.Bti_Id, e.Bej_Codigo, e.Bej_Estado, e.Bej_Ubicacion, e.Bej_Nota,
       p.Bpr_Id, p.Bpr_Lector, p.Bpr_LectorId, p.Bpr_FechaPrestamo, p.Bpr_FechaVence, p.Bpr_Renovaciones,
       r.Bre_Id AS Bre_IdApartado, r.Bre_Lector AS ApartadoLector, r.Bre_LectorId AS ApartadoLectorId, r.Bre_ApartadoHasta,
       CAST(CASE WHEN p.Bpr_Id IS NOT NULL THEN 'prestado'
                 WHEN r.Bre_Id IS NOT NULL THEN 'reservado'
                 ELSE e.Bej_Estado END AS varchar(12)) AS EstadoActual
FROM app.tbBibliotecaEjemplares e
LEFT JOIN app.tbBibliotecaPrestamos p ON p.Bej_Id = e.Bej_Id AND p.Bpr_FechaDevolucion IS NULL
LEFT JOIN app.tbBibliotecaReservas r ON r.Bej_Id = e.Bej_Id AND r.Bre_Estado = 'apartado';
GO

-- NULL si el préstamo se puede renovar; si no, el motivo (lo usan el mostrador y PR_Biblioteca_Renovar).
CREATE OR ALTER FUNCTION app.FN_Biblioteca_MotivoNoRenovar (@Bpr_Id int)
RETURNS nvarchar(200)
AS
BEGIN
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Devuelto date, @Vence date, @Renov int, @Tipo varchar(10), @Lector varchar(10), @LectorId int, @Bti int;
    SELECT @Devuelto = p.Bpr_FechaDevolucion, @Vence = p.Bpr_FechaVence, @Renov = p.Bpr_Renovaciones, @Tipo = t.Bti_Tipo,
           @Lector = p.Bpr_Lector, @LectorId = p.Bpr_LectorId, @Bti = t.Bti_Id
    FROM app.tbBibliotecaPrestamos p
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    WHERE p.Bpr_Id = @Bpr_Id;

    IF @Vence IS NULL RETURN N'Ese préstamo no existe.';
    IF @Devuelto IS NOT NULL RETURN N'Este ejemplar ya fue devuelto.';
    IF @Tipo = 'texto' RETURN N'Los libros de texto se prestan hasta el fin del año escolar: no se renuevan.';

    DECLARE @Permitidas int = (SELECT CASE WHEN @Lector = 'alumno' THEN Brg_RenovacionesAlumno ELSE Brg_RenovacionesEmpleado END
                               FROM app.tbBibliotecaReglas WHERE Brg_Id = 1);
    IF ISNULL(@Permitidas, 0) = 0
        RETURN CASE WHEN @Lector = 'alumno' THEN N'La biblioteca no renueva préstamos a alumnos.' ELSE N'La biblioteca no renueva préstamos a empleados.' END;
    IF @Renov >= @Permitidas RETURN N'Este préstamo ya se renovó las veces que permite la biblioteca.';
    IF @Vence < @Hoy RETURN N'Este ejemplar está atrasado: debe devolverse antes de volver a salir.';
    IF NOT EXISTS (SELECT 1 FROM app.vwBibliotecaLectores l WHERE l.Tipo = @Lector AND l.Id = @LectorId AND l.EsActivo = 1)
        RETURN N'La persona ya no está activa en el colegio: el ejemplar debe volver.';
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaReservas r
               WHERE r.Bti_Id = @Bti AND r.Bre_Estado = 'espera' AND NOT (r.Bre_Lector = @Lector AND r.Bre_LectorId = @LectorId))
        RETURN N'Alguien está esperando este título: debe devolverse para que pase a esa persona.';
    RETURN NULL;
END
GO

/* ---------------------------------------------------------------- Cola de reservas (interno) */

-- Aparta los ejemplares libres de un título para los primeros de la cola (uno por persona).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_ApartarSiguiente
    @Bti_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Dias int = ISNULL((SELECT Brg_DiasApartado FROM app.tbBibliotecaReglas WHERE Brg_Id = 1), 3);
    DECLARE @Bre int, @Bej int;
    WHILE 1 = 1
    BEGIN
        SET @Bre = NULL; SET @Bej = NULL;
        SELECT TOP (1) @Bre = r.Bre_Id
        FROM app.tbBibliotecaReservas r WITH (UPDLOCK, HOLDLOCK)
        WHERE r.Bti_Id = @Bti_Id AND r.Bre_Estado = 'espera'
        ORDER BY r.Bre_Id;
        IF @Bre IS NULL BREAK;

        SELECT TOP (1) @Bej = e.Bej_Id
        FROM app.tbBibliotecaEjemplares e WITH (UPDLOCK, HOLDLOCK)
        WHERE e.Bti_Id = @Bti_Id AND e.Bej_Estado = 'disponible'
          AND NOT EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos p WHERE p.Bej_Id = e.Bej_Id AND p.Bpr_FechaDevolucion IS NULL)
          AND NOT EXISTS (SELECT 1 FROM app.tbBibliotecaReservas x WHERE x.Bej_Id = e.Bej_Id AND x.Bre_Estado = 'apartado')
        ORDER BY e.Bej_Id;
        IF @Bej IS NULL BREAK;

        UPDATE app.tbBibliotecaReservas
           SET Bre_Estado = 'apartado', Bej_Id = @Bej, Bre_FechaApartado = @Hoy, Bre_ApartadoHasta = DATEADD(DAY, @Dias, @Hoy)
         WHERE Bre_Id = @Bre;
    END
END
GO

-- Apartados que nadie retiró a tiempo: vencen y el ejemplar pasa al siguiente de la cola.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_VencerApartados
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaReservas WHERE Bre_Estado = 'apartado' AND Bre_ApartadoHasta < @Hoy) RETURN;

    DECLARE @Vencidas TABLE (Bti_Id int);
    BEGIN TRAN;
    UPDATE app.tbBibliotecaReservas
       SET Bre_Estado = 'vencido', Bej_Id = NULL, Bre_FechaCierre = @Hoy
    OUTPUT inserted.Bti_Id INTO @Vencidas (Bti_Id)
     WHERE Bre_Estado = 'apartado' AND Bre_ApartadoHasta < @Hoy;

    DECLARE @Bti int;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT DISTINCT Bti_Id FROM @Vencidas;
    OPEN c;
    FETCH NEXT FROM c INTO @Bti;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC app.PR_Biblioteca_ApartarSiguiente @Bti;
        FETCH NEXT FROM c INTO @Bti;
    END
    CLOSE c; DEALLOCATE c;
    COMMIT;
END
GO

/* ---------------------------------------------------------------- Lecturas */

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Reglas
AS
BEGIN
    SET NOCOUNT ON;
    SELECT CAST(r.Brg_DiasAlumno AS int) AS Brg_DiasAlumno, CAST(r.Brg_DiasEmpleado AS int) AS Brg_DiasEmpleado,
           CAST(r.Brg_RenovacionesAlumno AS int) AS Brg_RenovacionesAlumno, CAST(r.Brg_RenovacionesEmpleado AS int) AS Brg_RenovacionesEmpleado,
           CAST(r.Brg_MaxAlumno AS int) AS Brg_MaxAlumno, CAST(r.Brg_MaxEmpleado AS int) AS Brg_MaxEmpleado,
           CAST(r.Brg_DiasApartado AS int) AS Brg_DiasApartado, r.Brg_MultaDia, r.Brg_TopeMulta,
           r.Brg_FechaModifica, u.Usu_Name AS ModificadoPor,
           (SELECT Ani_FechaFin FROM app.tbAnioLectivo WHERE Ani_Id = app.FN_Biblioteca_AnioActivo()) AS FinAnioEscolar
    FROM app.tbBibliotecaReglas r
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = r.Brg_UsuarioModifica
    WHERE r.Brg_Id = 1;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Resumen
AS
BEGIN
    SET NOCOUNT ON;
    EXEC app.PR_Biblioteca_VencerApartados;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    SELECT
        (SELECT COUNT(*) FROM app.tbBibliotecaTitulos WHERE Bti_EsEliminado = 0) AS Titulos,
        (SELECT COUNT(*) FROM app.tbBibliotecaEjemplares e JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
          WHERE t.Bti_EsEliminado = 0 AND e.Bej_Estado <> 'baja') AS Ejemplares,
        (SELECT COUNT(*) FROM app.vwBibliotecaEjemplares v JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = v.Bti_Id
          WHERE t.Bti_EsEliminado = 0 AND v.EstadoActual = 'disponible') AS EnEstante,
        (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos WHERE Bpr_FechaDevolucion IS NULL) AS Prestados,
        (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos WHERE Bpr_FechaDevolucion IS NULL AND Bpr_FechaVence < @Hoy) AS Atrasados,
        (SELECT COUNT(*) FROM app.tbBibliotecaReservas WHERE Bre_Estado = 'apartado') AS Apartados,
        (SELECT COUNT(*) FROM app.tbBibliotecaReservas WHERE Bre_Estado = 'espera') AS EnEspera,
        (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos WHERE Bpr_MultaEstado = 'pendiente') AS MultasPendientes,
        ISNULL((SELECT SUM(Bpr_Multa) FROM app.tbBibliotecaPrestamos WHERE Bpr_MultaEstado = 'pendiente'), 0) AS MontoMultasPendientes,
        (SELECT COUNT(*) FROM app.tbBibliotecaEjemplares e JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
          WHERE t.Bti_EsEliminado = 0 AND e.Bej_Estado IN ('danado', 'perdido')) AS FueraDeServicio;
END
GO

-- Títulos del catálogo con el conteo de sus ejemplares.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Titulos
AS
BEGIN
    SET NOCOUNT ON;
    SELECT t.Bti_Id, t.Bti_Titulo, t.Bti_Autores, t.Bti_Isbn, t.Bti_Editorial, CAST(t.Bti_AnioPublicacion AS int) AS Bti_AnioPublicacion,
           t.Mat_Id, m.Mat_Nombre AS Materia, t.Bti_Categoria, t.Bti_Tipo, t.Bti_Resumen,
           ISNULL(c.Ejemplares, 0) AS Ejemplares, ISNULL(c.Disponibles, 0) AS Disponibles,
           ISNULL(c.Prestados, 0) AS Prestados, ISNULL(c.Reservados, 0) AS Reservados,
           ISNULL(c.FueraDeServicio, 0) AS FueraDeServicio,
           (SELECT COUNT(*) FROM app.tbBibliotecaReservas r WHERE r.Bti_Id = t.Bti_Id AND r.Bre_Estado = 'espera') AS EnEspera,
           (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos p JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
             WHERE e.Bti_Id = t.Bti_Id) AS VecesPrestado,
           STUFF((SELECT TOP (3) N', ' + e.Bej_Codigo FROM app.tbBibliotecaEjemplares e
                  WHERE e.Bti_Id = t.Bti_Id ORDER BY e.Bej_Id FOR XML PATH(''), TYPE).value('.', 'nvarchar(400)'), 1, 2, N'') AS Codigos
    FROM app.tbBibliotecaTitulos t
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    OUTER APPLY (SELECT SUM(CASE WHEN v.Bej_Estado <> 'baja' THEN 1 ELSE 0 END) AS Ejemplares,
                        SUM(CASE WHEN v.EstadoActual = 'disponible' THEN 1 ELSE 0 END) AS Disponibles,
                        SUM(CASE WHEN v.EstadoActual = 'prestado' THEN 1 ELSE 0 END) AS Prestados,
                        SUM(CASE WHEN v.EstadoActual = 'reservado' THEN 1 ELSE 0 END) AS Reservados,
                        SUM(CASE WHEN v.EstadoActual IN ('danado', 'perdido') THEN 1 ELSE 0 END) AS FueraDeServicio
                 FROM app.vwBibliotecaEjemplares v WHERE v.Bti_Id = t.Bti_Id) c
    WHERE t.Bti_EsEliminado = 0
    ORDER BY t.Bti_Titulo;
END
GO

-- Ejemplares (todos o los de un título) con quién lo tiene y hasta cuándo.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Ejemplares
    @Bti_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    SELECT v.Bej_Id, v.Bti_Id, t.Bti_Titulo, t.Bti_Autores, t.Bti_Tipo, v.Bej_Codigo, v.Bej_Estado, v.EstadoActual,
           v.Bej_Ubicacion, v.Bej_Nota,
           v.Bpr_Id, l.Tipo AS TipoLector, l.Nombre AS Lector, l.Detalle AS LectorDetalle,
           v.Bpr_FechaPrestamo AS FechaPrestamo, v.Bpr_FechaVence AS FechaVence,
           CASE WHEN v.Bpr_FechaVence < @Hoy THEN DATEDIFF(DAY, v.Bpr_FechaVence, @Hoy) ELSE 0 END AS DiasAtraso,
           la.Nombre AS ApartadoPara, v.Bre_ApartadoHasta AS ApartadoHasta
    FROM app.vwBibliotecaEjemplares v
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = v.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = v.Bpr_Lector AND l.Id = v.Bpr_LectorId
    LEFT JOIN app.vwBibliotecaLectores la ON la.Tipo = v.ApartadoLector AND la.Id = v.ApartadoLectorId
    WHERE t.Bti_EsEliminado = 0 AND (@Bti_Id IS NULL OR v.Bti_Id = @Bti_Id)
    ORDER BY t.Bti_Titulo, v.Bej_Codigo;
END
GO

-- Un ejemplar por su código (lo que se escanea en el mostrador), con su préstamo o apartado.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_EjemplarPorCodigo
    @Codigo nvarchar(60)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC app.PR_Biblioteca_VencerApartados;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    SET @Codigo = NULLIF(LTRIM(RTRIM(@Codigo)), N'');
    SELECT v.Bej_Id, v.Bti_Id, t.Bti_Titulo, t.Bti_Autores, t.Bti_Tipo, v.Bej_Codigo, v.Bej_Estado, v.EstadoActual,
           v.Bej_Ubicacion, v.Bpr_Id, l.Tipo AS TipoLector, l.Id AS LectorId, l.Nombre AS Lector, l.Detalle AS LectorDetalle,
           v.Bpr_FechaPrestamo AS FechaPrestamo, v.Bpr_FechaVence AS FechaVence, CAST(v.Bpr_Renovaciones AS int) AS Renovaciones,
           CASE WHEN v.Bpr_FechaVence < @Hoy THEN DATEDIFF(DAY, v.Bpr_FechaVence, @Hoy) ELSE 0 END AS DiasAtraso,
           CASE WHEN v.Bpr_Id IS NOT NULL THEN app.FN_Biblioteca_MotivoNoRenovar(v.Bpr_Id) END AS MotivoNoRenovar,
           v.Bre_IdApartado, la.Tipo AS ApartadoTipo, la.Id AS ApartadoLectorId, la.Nombre AS ApartadoPara,
           la.Detalle AS ApartadoDetalle, v.Bre_ApartadoHasta AS ApartadoHasta,
           (SELECT COUNT(*) FROM app.tbBibliotecaReservas r WHERE r.Bti_Id = v.Bti_Id AND r.Bre_Estado = 'espera') AS EnEspera
    FROM app.vwBibliotecaEjemplares v
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = v.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = v.Bpr_Lector AND l.Id = v.Bpr_LectorId
    LEFT JOIN app.vwBibliotecaLectores la ON la.Tipo = v.ApartadoLector AND la.Id = v.ApartadoLectorId
    WHERE t.Bti_EsEliminado = 0 AND v.Bej_Codigo = @Codigo;
END
GO

-- Alumnos y empleados activos que coinciden con un nombre, identidad o código (máximo 20).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Lectores
    @Buscar nvarchar(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET @Buscar = LTRIM(RTRIM(ISNULL(@Buscar, N'')));
    DECLARE @Patron nvarchar(210) = N'%' + REPLACE(REPLACE(REPLACE(@Buscar, N'[', N'[[]'), N'%', N'[%]'), N' ', N'%') + N'%';
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();

    SELECT TOP (20) l.Tipo, l.Id, l.Nombre, l.Identidad, l.Codigo, l.Detalle,
           ISNULL(x.Abiertos, 0) AS PrestamosAbiertos, ISNULL(x.DeBiblioteca, 0) AS PrestamosBiblioteca,
           ISNULL(x.Atrasados, 0) AS Atrasados,
           CAST(CASE WHEN l.Tipo = 'alumno' THEN r.Brg_MaxAlumno ELSE r.Brg_MaxEmpleado END AS int) AS Maximo,
           (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos p
             WHERE p.Bpr_Lector = l.Tipo AND p.Bpr_LectorId = l.Id AND p.Bpr_MultaEstado = 'pendiente') AS MultasPendientes
    FROM app.vwBibliotecaLectores l
    CROSS JOIN app.tbBibliotecaReglas r
    OUTER APPLY (SELECT COUNT(*) AS Abiertos,
                        SUM(CASE WHEN t.Bti_Tipo = 'biblioteca' THEN 1 ELSE 0 END) AS DeBiblioteca,
                        SUM(CASE WHEN p.Bpr_FechaVence < @Hoy THEN 1 ELSE 0 END) AS Atrasados
                 FROM app.tbBibliotecaPrestamos p
                 JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
                 JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
                 WHERE p.Bpr_Lector = l.Tipo AND p.Bpr_LectorId = l.Id AND p.Bpr_FechaDevolucion IS NULL) x
    WHERE r.Brg_Id = 1 AND l.EsActivo = 1 AND LEN(@Buscar) >= 2
      AND (l.Nombre COLLATE Latin1_General_CI_AI LIKE @Patron COLLATE Latin1_General_CI_AI
           OR l.Identidad LIKE @Patron OR l.Codigo LIKE @Patron)
    ORDER BY CASE WHEN l.Nombre COLLATE Latin1_General_CI_AI LIKE @Buscar + N'%' THEN 0 ELSE 1 END, l.Nombre;
END
GO

-- Préstamos: abiertos, solo atrasados o devueltos en los últimos @Dias días.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Prestamos
    @Estado varchar(12) = 'abiertos',
    @Dias   int = 30
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @MultaDia decimal(10,2), @Tope decimal(10,2);
    SELECT @MultaDia = Brg_MultaDia, @Tope = Brg_TopeMulta FROM app.tbBibliotecaReglas WHERE Brg_Id = 1;
    IF @Estado NOT IN ('abiertos', 'atrasados', 'devueltos') SET @Estado = 'abiertos';
    SET @Dias = CASE WHEN @Dias BETWEEN 1 AND 366 THEN @Dias ELSE 30 END;

    SELECT p.Bpr_Id, p.Bej_Id, e.Bej_Codigo, t.Bti_Id, t.Bti_Titulo, t.Bti_Tipo,
           l.Tipo AS TipoLector, l.Id AS LectorId, l.Nombre AS Lector, l.Detalle AS LectorDetalle,
           p.Bpr_FechaPrestamo AS FechaPrestamo, p.Bpr_FechaVence AS FechaVence, CAST(p.Bpr_Renovaciones AS int) AS Renovaciones,
           p.Bpr_FechaDevolucion AS FechaDevolucion, p.Bpr_EstadoDevolucion AS EstadoDevolucion,
           a.Dias AS DiasAtraso,
           CASE WHEN p.Bpr_FechaDevolucion IS NOT NULL THEN p.Bpr_Multa
                WHEN p.Alu_Id IS NULL OR a.Dias = 0 OR ISNULL(@MultaDia, 0) = 0 THEN 0
                WHEN @Tope IS NOT NULL AND a.Dias * @MultaDia > @Tope THEN @Tope
                ELSE a.Dias * @MultaDia END AS Multa,
           p.Bpr_MultaEstado AS MultaEstado,
           CASE WHEN p.Bpr_FechaDevolucion IS NULL THEN app.FN_Biblioteca_MotivoNoRenovar(p.Bpr_Id) END AS MotivoNoRenovar,
           sa.Sea_Nombre AS SeccionPrestamo
    FROM app.tbBibliotecaPrestamos p
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = p.Bpr_Lector AND l.Id = p.Bpr_LectorId
    LEFT JOIN app.tbSeccionesAnio sa ON sa.Sea_Id = p.Sea_Id
    CROSS APPLY (SELECT CASE WHEN p.Bpr_FechaDevolucion IS NOT NULL THEN p.Bpr_DiasAtraso
                             WHEN p.Bpr_FechaVence < @Hoy THEN DATEDIFF(DAY, p.Bpr_FechaVence, @Hoy) ELSE 0 END AS Dias) a
    WHERE (@Estado = 'abiertos' AND p.Bpr_FechaDevolucion IS NULL)
       OR (@Estado = 'atrasados' AND p.Bpr_FechaDevolucion IS NULL AND p.Bpr_FechaVence < @Hoy)
       OR (@Estado = 'devueltos' AND p.Bpr_FechaDevolucion >= DATEADD(DAY, -@Dias, @Hoy))
    ORDER BY CASE WHEN @Estado = 'devueltos' THEN 0 ELSE 1 END, p.Bpr_FechaDevolucion DESC, p.Bpr_FechaVence, t.Bti_Titulo;
END
GO

-- Multas (préstamos devueltos con multa), las pendientes primero.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Multas
    @Estado varchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @Estado = NULLIF(LTRIM(RTRIM(@Estado)), '');
    SELECT p.Bpr_Id, t.Bti_Titulo, e.Bej_Codigo, l.Tipo AS TipoLector, l.Id AS LectorId, l.Nombre AS Lector,
           l.Detalle AS LectorDetalle, p.Bpr_FechaVence AS FechaVence, p.Bpr_FechaDevolucion AS FechaDevolucion,
           p.Bpr_DiasAtraso AS DiasAtraso, p.Bpr_Multa AS Multa, p.Bpr_MultaEstado AS MultaEstado,
           p.Bpr_MultaMotivo AS MultaMotivo, p.Cco_Id, p.Bpr_MultaFecha AS MultaFecha, u.Usu_Name AS DecididoPor
    FROM app.tbBibliotecaPrestamos p
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = p.Bpr_Lector AND l.Id = p.Bpr_LectorId
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = p.Bpr_MultaUsuario
    WHERE p.Bpr_Multa > 0 AND (@Estado IS NULL OR p.Bpr_MultaEstado = @Estado)
    ORDER BY CASE WHEN p.Bpr_MultaEstado = 'pendiente' THEN 0 ELSE 1 END, p.Bpr_FechaDevolucion DESC, p.Bpr_Id DESC;
END
GO

-- Cola: apartados (para retirar) y en espera, con el lugar de cada uno en la cola de su título.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Reservas
AS
BEGIN
    SET NOCOUNT ON;
    EXEC app.PR_Biblioteca_VencerApartados;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    SELECT r.Bre_Id, r.Bti_Id, t.Bti_Titulo, t.Bti_Autores, r.Bre_Estado, l.Tipo AS TipoLector, l.Id AS LectorId,
           l.Nombre AS Lector, l.Detalle AS LectorDetalle, r.Bre_FechaReserva AS FechaReserva,
           r.Bej_Id, e.Bej_Codigo, r.Bre_ApartadoHasta AS ApartadoHasta,
           CAST(CASE WHEN r.Bre_Estado = 'espera' THEN ROW_NUMBER() OVER (PARTITION BY r.Bti_Id, r.Bre_Estado ORDER BY r.Bre_Id) END AS int) AS Posicion,
           (SELECT MIN(p.Bpr_FechaVence) FROM app.tbBibliotecaPrestamos p JOIN app.tbBibliotecaEjemplares x ON x.Bej_Id = p.Bej_Id
             WHERE x.Bti_Id = r.Bti_Id AND p.Bpr_FechaDevolucion IS NULL) AS ProximaDevolucion
    FROM app.tbBibliotecaReservas r
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = r.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = r.Bre_Lector AND l.Id = r.Bre_LectorId
    LEFT JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = r.Bej_Id
    WHERE r.Bre_Estado IN ('espera', 'apartado')
    ORDER BY CASE WHEN r.Bre_Estado = 'apartado' THEN 0 ELSE 1 END, t.Bti_Titulo, r.Bre_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Materias
AS
BEGIN
    SET NOCOUNT ON;
    SELECT Mat_Id, Mat_Nombre FROM app.tbMaterias
    WHERE ISNULL(Mat_EsEliminado, 0) = 0 AND ISNULL(Mat_EsActivo, 1) = 1
    ORDER BY Mat_Nombre;
END
GO

-- Cascada Nivel → Grado → Sección del año activo (para prestar libros de texto a una sección).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Niveles
AS
BEGIN
    SET NOCOUNT ON;
    SELECT DISTINCT n.Niv_Id, n.Niv_Descripcion
    FROM app.tbSeccionesAnio sa
    JOIN app.tbNivelesEducativos n ON n.Niv_Id = sa.Niv_Id
    WHERE sa.Ani_Id = app.FN_Biblioteca_AnioActivo() AND sa.Sea_EsEliminado = 0
    ORDER BY n.Niv_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Grados
    @Niv_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT DISTINCT cn.Cun_Id, cn.Cun_Descripcion, cn.Cun_Orden
    FROM app.tbSeccionesAnio sa
    JOIN app.tbCursosNiveles cn ON cn.Cun_Id = sa.Cun_Id
    WHERE sa.Ani_Id = app.FN_Biblioteca_AnioActivo() AND sa.Sea_EsEliminado = 0 AND sa.Niv_Id = @Niv_Id
    ORDER BY cn.Cun_Orden, cn.Cun_Id;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Secciones
    @Cun_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT sa.Sea_Id, sa.Sea_Nombre,
           (SELECT COUNT(*) FROM app.tbMatriculaAnio ma JOIN app.tbAlumnos a ON a.Alu_Id = ma.Alu_Id
             WHERE ma.Sea_Id = sa.Sea_Id AND ma.Mta_EsEliminado = 0 AND ma.Mta_Estado = 1 AND ISNULL(a.Est_Id, 1) = 1) AS Alumnos
    FROM app.tbSeccionesAnio sa
    WHERE sa.Ani_Id = app.FN_Biblioteca_AnioActivo() AND sa.Sea_EsEliminado = 0 AND sa.Cun_Id = @Cun_Id
    ORDER BY sa.Sea_Nombre;
END
GO

-- Antes de prestar un título a una sección: cuántos alumnos, cuántos ya lo tienen y cuántos ejemplares hay libres.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_SeccionPrevia
    @Sea_Id int,
    @Bti_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Alumnos TABLE (Alu_Id int PRIMARY KEY);
    INSERT INTO @Alumnos (Alu_Id)
    SELECT DISTINCT ma.Alu_Id FROM app.tbMatriculaAnio ma JOIN app.tbAlumnos a ON a.Alu_Id = ma.Alu_Id
    JOIN app.tbPersonas pe ON pe.Per_Id = a.Per_Id
    WHERE ma.Sea_Id = @Sea_Id AND ma.Ani_Id = app.FN_Biblioteca_AnioActivo() AND ma.Mta_EsEliminado = 0 AND ma.Mta_Estado = 1
      AND ISNULL(a.Est_Id, 1) = 1 AND ISNULL(pe.Per_EsEliminado, 0) = 0;

    SELECT (SELECT COUNT(*) FROM @Alumnos) AS Alumnos,
           (SELECT COUNT(*) FROM @Alumnos x WHERE EXISTS (
                SELECT 1 FROM app.tbBibliotecaPrestamos p JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
                WHERE p.Alu_Id = x.Alu_Id AND p.Bpr_FechaDevolucion IS NULL AND e.Bti_Id = @Bti_Id)) AS YaLoTienen,
           (SELECT COUNT(*) FROM app.vwBibliotecaEjemplares v WHERE v.Bti_Id = @Bti_Id AND v.EstadoActual = 'disponible') AS Disponibles;
END
GO

-- Préstamos (abiertos y los últimos 10 devueltos) y reservas abiertas de un alumno (ficha y portal).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Alumno
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    SELECT x.* FROM (
        SELECT 'prestamo' AS Tipo, p.Bpr_Id AS Id, t.Bti_Titulo AS Titulo, t.Bti_Tipo AS TipoTitulo, e.Bej_Codigo AS Codigo,
               p.Bpr_FechaPrestamo AS Fecha, p.Bpr_FechaVence AS FechaLimite, CAST(NULL AS date) AS FechaDevolucion,
               CASE WHEN p.Bpr_FechaVence < @Hoy THEN DATEDIFF(DAY, p.Bpr_FechaVence, @Hoy) ELSE 0 END AS DiasAtraso,
               CAST(0 AS decimal(10,2)) AS Multa, CAST(NULL AS varchar(10)) AS MultaEstado,
               CAST(NULL AS varchar(10)) AS EstadoReserva, CAST(NULL AS int) AS Posicion
        FROM app.tbBibliotecaPrestamos p
        JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
        JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
        WHERE p.Alu_Id = @Alu_Id AND p.Bpr_FechaDevolucion IS NULL
        UNION ALL
        SELECT d.* FROM (
            SELECT TOP (10) 'devuelto' AS Tipo, p.Bpr_Id AS Id, t.Bti_Titulo AS Titulo, t.Bti_Tipo AS TipoTitulo, e.Bej_Codigo AS Codigo,
                   p.Bpr_FechaPrestamo AS Fecha, p.Bpr_FechaVence AS FechaLimite, p.Bpr_FechaDevolucion AS FechaDevolucion,
                   p.Bpr_DiasAtraso AS DiasAtraso, p.Bpr_Multa AS Multa, p.Bpr_MultaEstado AS MultaEstado,
                   CAST(NULL AS varchar(10)) AS EstadoReserva, CAST(NULL AS int) AS Posicion
            FROM app.tbBibliotecaPrestamos p
            JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
            JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
            WHERE p.Alu_Id = @Alu_Id AND p.Bpr_FechaDevolucion IS NOT NULL
            ORDER BY p.Bpr_FechaDevolucion DESC, p.Bpr_Id DESC) d
        UNION ALL
        SELECT 'reserva', r.Bre_Id, t.Bti_Titulo, t.Bti_Tipo, e.Bej_Codigo,
               r.Bre_FechaReserva, r.Bre_ApartadoHasta, NULL, 0, 0, NULL, r.Bre_Estado,
               CASE WHEN r.Bre_Estado = 'espera'
                    THEN (SELECT COUNT(*) FROM app.tbBibliotecaReservas q
                          WHERE q.Bti_Id = r.Bti_Id AND q.Bre_Estado = 'espera' AND q.Bre_Id <= r.Bre_Id) END
        FROM app.tbBibliotecaReservas r
        JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = r.Bti_Id
        LEFT JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = r.Bej_Id
        WHERE r.Alu_Id = @Alu_Id AND r.Bre_Estado IN ('espera', 'apartado')
    ) x
    ORDER BY CASE x.Tipo WHEN 'prestamo' THEN 0 WHEN 'reserva' THEN 1 ELSE 2 END, x.FechaLimite, x.FechaDevolucion DESC;
END
GO

-- Portal de padres: lo mismo, solo si el alumno es hijo del encargado de la cuenta.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Portal
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Usu_Id IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 SET @Alu_Id = -1;
    EXEC app.PR_Biblioteca_Alumno @Alu_Id;
END
GO

-- Centro de reportes: préstamos atrasados hoy.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_ReporteAtrasados
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @MultaDia decimal(10,2), @Tope decimal(10,2);
    SELECT @MultaDia = Brg_MultaDia, @Tope = Brg_TopeMulta FROM app.tbBibliotecaReglas WHERE Brg_Id = 1;
    SELECT t.Bti_Titulo AS Titulo, e.Bej_Codigo AS Codigo, l.Nombre AS Lector,
           CASE WHEN l.Tipo = 'alumno' THEN N'Alumno' ELSE N'Empleado' END AS TipoLector, l.Detalle,
           p.Bpr_FechaPrestamo AS FechaPrestamo, p.Bpr_FechaVence AS FechaVence,
           DATEDIFF(DAY, p.Bpr_FechaVence, @Hoy) AS DiasAtraso,
           CASE WHEN p.Alu_Id IS NULL OR ISNULL(@MultaDia, 0) = 0 THEN 0
                WHEN @Tope IS NOT NULL AND DATEDIFF(DAY, p.Bpr_FechaVence, @Hoy) * @MultaDia > @Tope THEN @Tope
                ELSE DATEDIFF(DAY, p.Bpr_FechaVence, @Hoy) * @MultaDia END AS MultaAlDia
    FROM app.tbBibliotecaPrestamos p
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    LEFT JOIN app.vwBibliotecaLectores l ON l.Tipo = p.Bpr_Lector AND l.Id = p.Bpr_LectorId
    WHERE p.Bpr_FechaDevolucion IS NULL AND p.Bpr_FechaVence < @Hoy
    ORDER BY p.Bpr_FechaVence, l.Nombre;
END
GO

-- Centro de reportes: títulos más prestados en un rango de fechas.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_ReporteMasPrestados
    @Desde date,
    @Hasta date
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Desde > @Hasta
        THROW 50040, N'Elija un rango de fechas válido.', 1;
    SELECT t.Bti_Titulo AS Titulo, t.Bti_Autores AS Autores,
           CASE WHEN t.Bti_Tipo = 'texto' THEN N'Libro de texto' ELSE N'Biblioteca' END AS Tipo,
           COALESCE(m.Mat_Nombre, t.Bti_Categoria) AS Materia,
           COUNT(*) AS Prestamos,
           COUNT(DISTINCT CONCAT(p.Bpr_Lector, ':', p.Bpr_LectorId)) AS Lectores,
           (SELECT COUNT(*) FROM app.tbBibliotecaEjemplares x WHERE x.Bti_Id = t.Bti_Id AND x.Bej_Estado <> 'baja') AS Ejemplares
    FROM app.tbBibliotecaPrestamos p
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = t.Mat_Id
    WHERE p.Bpr_FechaPrestamo BETWEEN @Desde AND @Hasta
    GROUP BY t.Bti_Id, t.Bti_Titulo, t.Bti_Autores, t.Bti_Tipo, m.Mat_Nombre, t.Bti_Categoria
    ORDER BY COUNT(*) DESC, t.Bti_Titulo;
END
GO

/* ---------------------------------------------------------------- Escrituras
   Todas devuelven una fila: Id, Estado, Detalle, Monto, Fecha, Cantidad. Los errores de
   validación son THROW 50041-50099 (el mensaje llega tal cual al mostrador). */

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_TituloGuardar
    @Bti_Id          int = NULL,
    @Titulo          nvarchar(255),
    @Autores         nvarchar(255) = NULL,
    @Isbn            varchar(30) = NULL,
    @Editorial       nvarchar(120) = NULL,
    @AnioPublicacion int = NULL,
    @Mat_Id          int = NULL,
    @Categoria       nvarchar(80) = NULL,
    @Tipo            varchar(10) = 'biblioteca',
    @Resumen         nvarchar(1000) = NULL,
    @Usuario         int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Titulo = NULLIF(LTRIM(RTRIM(@Titulo)), N'');
    SET @Autores = NULLIF(LTRIM(RTRIM(@Autores)), N'');
    SET @Isbn = NULLIF(REPLACE(REPLACE(LTRIM(RTRIM(@Isbn)), ' ', ''), '-', ''), '');
    SET @Editorial = NULLIF(LTRIM(RTRIM(@Editorial)), N'');
    SET @Categoria = NULLIF(LTRIM(RTRIM(@Categoria)), N'');
    SET @Resumen = NULLIF(LTRIM(RTRIM(@Resumen)), N'');
    SET @Tipo = ISNULL(NULLIF(LTRIM(RTRIM(@Tipo)), ''), 'biblioteca');
    IF @Mat_Id = 0 SET @Mat_Id = NULL;

    IF @Titulo IS NULL THROW 50041, N'Escriba el título del libro.', 1;
    IF @Tipo NOT IN ('biblioteca', 'texto') THROW 50042, N'Elija si es un libro de biblioteca o un libro de texto.', 1;
    IF @Isbn IS NOT NULL AND (LEN(@Isbn) NOT IN (10, 13) OR @Isbn LIKE '%[^0-9X]%')
        THROW 50043, N'El ISBN tiene 10 o 13 dígitos (puede terminar en X).', 1;
    IF @AnioPublicacion IS NOT NULL AND (@AnioPublicacion < 1450 OR @AnioPublicacion > YEAR(app.FN_Biblioteca_Hoy()) + 1)
        THROW 50044, N'Revise el año de publicación.', 1;
    IF @Mat_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbMaterias WHERE Mat_Id = @Mat_Id)
        THROW 50045, N'Esa materia no existe.', 1;
    IF @Bti_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbBibliotecaTitulos WHERE Bti_Id = @Bti_Id AND Bti_EsEliminado = 0)
        THROW 50046, N'Ese título no existe.', 1;

    DECLARE @Otro nvarchar(255) = (SELECT TOP (1) Bti_Titulo FROM app.tbBibliotecaTitulos
                                   WHERE Bti_Isbn = @Isbn AND Bti_EsEliminado = 0 AND Bti_Id <> ISNULL(@Bti_Id, 0));
    IF @Otro IS NOT NULL
    BEGIN
        DECLARE @Msg nvarchar(400) = CONCAT(N'El catálogo ya tiene este ISBN como «', @Otro, N'».');
        THROW 50047, @Msg, 1;
    END

    IF @Bti_Id IS NULL
    BEGIN
        INSERT INTO app.tbBibliotecaTitulos (Bti_Titulo, Bti_Autores, Bti_Isbn, Bti_Editorial, Bti_AnioPublicacion, Mat_Id,
                                             Bti_Categoria, Bti_Tipo, Bti_Resumen, Bti_UsuarioRegistra)
        VALUES (@Titulo, @Autores, @Isbn, @Editorial, @AnioPublicacion, @Mat_Id, @Categoria, @Tipo, @Resumen, @Usuario);
        SET @Bti_Id = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE app.tbBibliotecaTitulos
           SET Bti_Titulo = @Titulo, Bti_Autores = @Autores, Bti_Isbn = @Isbn, Bti_Editorial = @Editorial,
               Bti_AnioPublicacion = @AnioPublicacion, Mat_Id = @Mat_Id, Bti_Categoria = @Categoria, Bti_Tipo = @Tipo,
               Bti_Resumen = @Resumen, Bti_UsuarioModifica = @Usuario, Bti_FechaModifica = GETDATE()
         WHERE Bti_Id = @Bti_Id;

    SELECT @Bti_Id AS Id, CAST('guardado' AS varchar(20)) AS Estado, @Titulo AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

-- Quitar un título del catálogo: solo si nunca tuvo ejemplares (los ejemplares se dan de baja).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_TituloEliminar
    @Bti_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaTitulos WHERE Bti_Id = @Bti_Id AND Bti_EsEliminado = 0)
        THROW 50046, N'Ese título no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaEjemplares WHERE Bti_Id = @Bti_Id)
        THROW 50048, N'Este título tiene ejemplares: no se quita del catálogo. Dé de baja sus ejemplares si ya no están.', 1;
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaReservas WHERE Bti_Id = @Bti_Id AND Bre_Estado IN ('espera', 'apartado'))
        THROW 50049, N'Hay personas en la cola de este título.', 1;
    UPDATE app.tbBibliotecaTitulos SET Bti_EsEliminado = 1, Bti_UsuarioModifica = @Usuario, Bti_FechaModifica = GETDATE()
     WHERE Bti_Id = @Bti_Id;
    SELECT @Bti_Id AS Id, CAST('eliminado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

-- Poner ejemplares en el estante: varios se numeran desde el código escrito (X, X-1, X-2…).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_EjemplaresAgregar
    @Bti_Id    int,
    @Codigo    nvarchar(60),
    @Cantidad  int = 1,
    @Ubicacion nvarchar(60) = NULL,
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Codigo = NULLIF(LTRIM(RTRIM(@Codigo)), N'');
    SET @Ubicacion = NULLIF(LTRIM(RTRIM(@Ubicacion)), N'');
    IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaTitulos WHERE Bti_Id = @Bti_Id AND Bti_EsEliminado = 0)
        THROW 50046, N'Ese título no existe.', 1;
    IF @Codigo IS NULL THROW 50050, N'Escriba el código del primer ejemplar.', 1;
    IF @Cantidad IS NULL OR @Cantidad < 1 OR @Cantidad > 50 THROW 50051, N'Se agregan de 1 a 50 ejemplares a la vez.', 1;

    DECLARE @Codigos TABLE (N int PRIMARY KEY, Codigo nvarchar(80));
    INSERT INTO @Codigos (N, Codigo)
    SELECT v.N, CASE WHEN v.N = 0 THEN @Codigo ELSE CONCAT(@Codigo, N'-', v.N) END
    FROM (SELECT TOP (@Cantidad) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS N FROM sys.all_objects) v;

    IF EXISTS (SELECT 1 FROM @Codigos WHERE LEN(Codigo) > 60)
    BEGIN
        DECLARE @MsgL nvarchar(300) = CONCAT(N'El código es muy largo para numerar ', @Cantidad, N' ejemplares. Use uno más corto.');
        THROW 50052, @MsgL, 1;
    END

    BEGIN TRAN;
    DECLARE @Ocupados nvarchar(1000) = (SELECT STRING_AGG(e.Bej_Codigo, N', ') WITHIN GROUP (ORDER BY e.Bej_Codigo)
                                        FROM app.tbBibliotecaEjemplares e WITH (UPDLOCK, HOLDLOCK)
                                        JOIN @Codigos c ON c.Codigo = e.Bej_Codigo);
    IF @Ocupados IS NOT NULL
    BEGIN
        DECLARE @MsgO nvarchar(1200) = CONCAT(N'Ya existe un ejemplar con el código ', @Ocupados, N'.');
        THROW 50053, @MsgO, 1;
    END

    INSERT INTO app.tbBibliotecaEjemplares (Bti_Id, Bej_Codigo, Bej_Ubicacion, Bej_UsuarioRegistra)
    SELECT @Bti_Id, Codigo, @Ubicacion, @Usuario FROM @Codigos ORDER BY N;

    -- Alguien puede estar esperando este título.
    EXEC app.PR_Biblioteca_ApartarSiguiente @Bti_Id;
    COMMIT;

    SELECT @Bti_Id AS Id, CAST('agregados' AS varchar(20)) AS Estado,
           CASE WHEN @Cantidad = 1 THEN @Codigo ELSE CONCAT(@Codigo, N' … ', @Codigo, N'-', @Cantidad - 1) END AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, @Cantidad AS Cantidad;
END
GO

-- Cambiar código, estado físico, ubicación o nota de un ejemplar.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_EjemplarEditar
    @Bej_Id    int,
    @Codigo    nvarchar(60),
    @Estado    varchar(12),
    @Ubicacion nvarchar(60) = NULL,
    @Nota      nvarchar(300) = NULL,
    @Usuario   int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Codigo = NULLIF(LTRIM(RTRIM(@Codigo)), N'');
    SET @Ubicacion = NULLIF(LTRIM(RTRIM(@Ubicacion)), N'');
    SET @Nota = NULLIF(LTRIM(RTRIM(@Nota)), N'');
    IF @Codigo IS NULL THROW 50050, N'Escriba el código del ejemplar.', 1;
    IF @Estado NOT IN ('disponible', 'danado', 'perdido', 'baja') THROW 50054, N'Elija el estado del ejemplar.', 1;

    BEGIN TRAN;
    DECLARE @Bti int, @Actual varchar(12);
    SELECT @Bti = Bti_Id, @Actual = Bej_Estado FROM app.tbBibliotecaEjemplares WITH (UPDLOCK, HOLDLOCK) WHERE Bej_Id = @Bej_Id;
    IF @Bti IS NULL THROW 50055, N'Ese ejemplar no existe.', 1;
    IF @Actual = 'baja' AND @Estado <> 'baja' THROW 50056, N'Un ejemplar dado de baja no vuelve al catálogo.', 1;
    IF @Actual <> @Estado AND EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos WHERE Bej_Id = @Bej_Id AND Bpr_FechaDevolucion IS NULL)
        THROW 50057, N'Alguien tiene este ejemplar. Recíbalo en el mostrador primero.', 1;
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaEjemplares WHERE Bej_Codigo = @Codigo AND Bej_Id <> @Bej_Id)
        THROW 50053, N'Ya existe otro ejemplar con ese código.', 1;

    -- Si estaba apartado para alguien y sale del estante, esa persona vuelve a la cola (con su mismo lugar).
    IF @Estado <> 'disponible'
        UPDATE app.tbBibliotecaReservas
           SET Bre_Estado = 'espera', Bej_Id = NULL, Bre_FechaApartado = NULL, Bre_ApartadoHasta = NULL
         WHERE Bej_Id = @Bej_Id AND Bre_Estado = 'apartado';

    UPDATE app.tbBibliotecaEjemplares
       SET Bej_Codigo = @Codigo, Bej_Estado = @Estado, Bej_Ubicacion = @Ubicacion, Bej_Nota = @Nota,
           Bej_UsuarioModifica = @Usuario, Bej_FechaModifica = GETDATE()
     WHERE Bej_Id = @Bej_Id;

    EXEC app.PR_Biblioteca_ApartarSiguiente @Bti;
    COMMIT;

    SELECT @Bej_Id AS Id, CAST(@Estado AS varchar(20)) AS Estado, @Codigo AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

-- Prestar un ejemplar a un alumno o a un empleado.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Prestar
    @Bej_Id  int,
    @Alu_Id  int = NULL,
    @Emp_Id  int = NULL,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Alu_Id = 0 SET @Alu_Id = NULL;
    IF @Emp_Id = 0 SET @Emp_Id = NULL;
    IF (@Alu_Id IS NULL AND @Emp_Id IS NULL) OR (@Alu_Id IS NOT NULL AND @Emp_Id IS NOT NULL)
        THROW 50058, N'Elija a quién se le presta.', 1;
    DECLARE @Lector varchar(10) = CASE WHEN @Alu_Id IS NOT NULL THEN 'alumno' ELSE 'empleado' END;
    DECLARE @LectorId int = ISNULL(@Alu_Id, @Emp_Id);
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Msg nvarchar(400);

    BEGIN TRAN;
    DECLARE @Bti int, @Estado varchar(12), @Tipo varchar(10), @Titulo nvarchar(255);
    SELECT @Bti = e.Bti_Id, @Estado = e.Bej_Estado, @Tipo = t.Bti_Tipo, @Titulo = t.Bti_Titulo
    FROM app.tbBibliotecaEjemplares e WITH (UPDLOCK, HOLDLOCK)
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    WHERE e.Bej_Id = @Bej_Id AND t.Bti_EsEliminado = 0;

    IF @Bti IS NULL THROW 50055, N'Ese ejemplar no existe.', 1;
    IF @Estado <> 'disponible'
    BEGIN
        SET @Msg = CONCAT(N'Este ejemplar no está en el estante: ',
                          CASE @Estado WHEN 'danado' THEN N'está dañado' WHEN 'perdido' THEN N'está perdido' ELSE N'fue dado de baja' END, N'.');
        THROW 50059, @Msg, 1;
    END
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos WITH (UPDLOCK, HOLDLOCK) WHERE Bej_Id = @Bej_Id AND Bpr_FechaDevolucion IS NULL)
        THROW 50060, N'Alguien ya tiene este ejemplar.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.vwBibliotecaLectores WHERE Tipo = @Lector AND Id = @LectorId AND EsActivo = 1)
    BEGIN
        SET @Msg = CASE WHEN @Lector = 'alumno' THEN N'Este alumno no está activo en el colegio.' ELSE N'Este empleado no está activo.' END;
        THROW 50061, @Msg, 1;
    END

    DECLARE @BreApartado int, @ApLector varchar(10), @ApLectorId int;
    SELECT @BreApartado = Bre_Id, @ApLector = Bre_Lector, @ApLectorId = Bre_LectorId
    FROM app.tbBibliotecaReservas WITH (UPDLOCK, HOLDLOCK) WHERE Bej_Id = @Bej_Id AND Bre_Estado = 'apartado';
    IF @BreApartado IS NOT NULL AND NOT (@ApLector = @Lector AND @ApLectorId = @LectorId)
        THROW 50062, N'Este ejemplar está apartado para otra persona que lo reservó. Preste otro ejemplar.', 1;

    IF EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos p JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
               WHERE p.Bpr_Lector = @Lector AND p.Bpr_LectorId = @LectorId AND p.Bpr_FechaDevolucion IS NULL AND e.Bti_Id = @Bti)
        THROW 50063, N'Esta persona ya tiene un ejemplar de este título.', 1;

    DECLARE @Max int, @Dias int;
    SELECT @Max = CASE WHEN @Lector = 'alumno' THEN Brg_MaxAlumno ELSE Brg_MaxEmpleado END,
           @Dias = CASE WHEN @Lector = 'alumno' THEN Brg_DiasAlumno ELSE Brg_DiasEmpleado END
    FROM app.tbBibliotecaReglas WHERE Brg_Id = 1;

    -- Los libros de texto no cuentan en el máximo de libros a la vez.
    IF @Tipo = 'biblioteca'
    BEGIN
        DECLARE @Tiene int = (SELECT COUNT(*) FROM app.tbBibliotecaPrestamos p
                              JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
                              JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
                              WHERE p.Bpr_Lector = @Lector AND p.Bpr_LectorId = @LectorId
                                AND p.Bpr_FechaDevolucion IS NULL AND t.Bti_Tipo = 'biblioteca');
        IF @Tiene >= ISNULL(@Max, 3)
        BEGIN
            SET @Msg = CONCAT(N'Esta persona ya tiene ', @Tiene, N' libro(s) de la biblioteca: es el máximo que se presta a la vez.');
            THROW 50064, @Msg, 1;
        END
    END

    DECLARE @Vence date = NULL;
    IF @Tipo = 'texto'
        SET @Vence = (SELECT Ani_FechaFin FROM app.tbAnioLectivo WHERE Ani_Id = app.FN_Biblioteca_AnioActivo());
    IF @Vence IS NULL OR @Vence <= @Hoy SET @Vence = DATEADD(DAY, ISNULL(@Dias, 14), @Hoy);

    INSERT INTO app.tbBibliotecaPrestamos (Bej_Id, Alu_Id, Emp_Id, Bpr_FechaPrestamo, Bpr_FechaVence, Bpr_UsuarioPresta)
    VALUES (@Bej_Id, @Alu_Id, @Emp_Id, @Hoy, @Vence, @Usuario);
    DECLARE @Id int = SCOPE_IDENTITY();

    -- La persona vino por lo que reservó: su lugar en la cola termina.
    UPDATE app.tbBibliotecaReservas
       SET Bre_Estado = 'retirado', Bre_FechaCierre = @Hoy, Bre_UsuarioCierra = @Usuario,
           Bej_Id = CASE WHEN Bre_Estado = 'apartado' THEN Bej_Id END
     WHERE Bti_Id = @Bti AND Bre_Lector = @Lector AND Bre_LectorId = @LectorId AND Bre_Estado IN ('espera', 'apartado');
    COMMIT;

    SELECT @Id AS Id, CAST('prestado' AS varchar(20)) AS Estado, @Titulo AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, @Vence AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

-- Recibir un ejemplar: calcula el atraso y la multa (solo alumnos) y lo aparta para el siguiente de la cola.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Devolver
    @Bpr_Id         int,
    @EstadoEjemplar varchar(10) = 'bien',
    @Usuario        int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @EstadoEjemplar = ISNULL(NULLIF(LTRIM(RTRIM(@EstadoEjemplar)), ''), 'bien');
    IF @EstadoEjemplar NOT IN ('bien', 'danado', 'perdido') THROW 50065, N'Indique cómo vuelve el ejemplar.', 1;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();

    BEGIN TRAN;
    DECLARE @Bej int, @Vence date, @Alu int, @Devuelto date;
    SELECT @Bej = Bej_Id, @Vence = Bpr_FechaVence, @Alu = Alu_Id, @Devuelto = Bpr_FechaDevolucion
    FROM app.tbBibliotecaPrestamos WITH (UPDLOCK, HOLDLOCK) WHERE Bpr_Id = @Bpr_Id;
    IF @Bej IS NULL THROW 50066, N'Ese préstamo no existe.', 1;
    IF @Devuelto IS NOT NULL THROW 50067, N'Este ejemplar ya fue devuelto.', 1;

    DECLARE @Dias int = CASE WHEN @Hoy > @Vence THEN DATEDIFF(DAY, @Vence, @Hoy) ELSE 0 END;
    DECLARE @MultaDia decimal(10,2), @Tope decimal(10,2), @Multa decimal(10,2) = 0;
    SELECT @MultaDia = Brg_MultaDia, @Tope = Brg_TopeMulta FROM app.tbBibliotecaReglas WHERE Brg_Id = 1;
    IF @Alu IS NOT NULL AND @Dias > 0 AND ISNULL(@MultaDia, 0) > 0
    BEGIN
        SET @Multa = @Dias * @MultaDia;
        IF @Tope IS NOT NULL AND @Multa > @Tope SET @Multa = @Tope;
    END

    UPDATE app.tbBibliotecaPrestamos
       SET Bpr_FechaDevolucion = @Hoy, Bpr_EstadoDevolucion = @EstadoEjemplar, Bpr_DiasAtraso = @Dias, Bpr_Multa = @Multa,
           Bpr_MultaEstado = CASE WHEN @Multa > 0 THEN 'pendiente' END, Bpr_UsuarioRecibe = @Usuario
     WHERE Bpr_Id = @Bpr_Id;

    IF @EstadoEjemplar <> 'bien'
        UPDATE app.tbBibliotecaEjemplares
           SET Bej_Estado = @EstadoEjemplar, Bej_UsuarioModifica = @Usuario, Bej_FechaModifica = GETDATE()
         WHERE Bej_Id = @Bej AND Bej_Estado = 'disponible';

    DECLARE @Bti int = (SELECT Bti_Id FROM app.tbBibliotecaEjemplares WHERE Bej_Id = @Bej);
    EXEC app.PR_Biblioteca_ApartarSiguiente @Bti;

    -- Si alguien lo esperaba, el ejemplar se queda detrás del mostrador para esa persona.
    DECLARE @Para nvarchar(250) = (SELECT TOP (1) l.Nombre FROM app.tbBibliotecaReservas r
                                   JOIN app.vwBibliotecaLectores l ON l.Tipo = r.Bre_Lector AND l.Id = r.Bre_LectorId
                                   WHERE r.Bej_Id = @Bej AND r.Bre_Estado = 'apartado');
    COMMIT;

    SELECT @Bpr_Id AS Id, CAST(CASE WHEN @Multa > 0 THEN 'multa' ELSE 'devuelto' END AS varchar(20)) AS Estado,
           CAST(@Para AS nvarchar(400)) AS Detalle, @Multa AS Monto, CAST(NULL AS date) AS Fecha, @Dias AS Cantidad;
END
GO

-- Dar más tiempo: suma otro período de préstamo a la fecha de vencimiento.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Renovar
    @Bpr_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRAN;
    DECLARE @Vence date, @Lector varchar(10);
    SELECT @Vence = Bpr_FechaVence, @Lector = Bpr_Lector FROM app.tbBibliotecaPrestamos WITH (UPDLOCK, HOLDLOCK) WHERE Bpr_Id = @Bpr_Id;
    DECLARE @Motivo nvarchar(200) = app.FN_Biblioteca_MotivoNoRenovar(@Bpr_Id);
    IF @Motivo IS NOT NULL THROW 50068, @Motivo, 1;

    DECLARE @Dias int = (SELECT CASE WHEN @Lector = 'alumno' THEN Brg_DiasAlumno ELSE Brg_DiasEmpleado END
                         FROM app.tbBibliotecaReglas WHERE Brg_Id = 1);
    DECLARE @Nueva date = DATEADD(DAY, ISNULL(@Dias, 14), @Vence);
    UPDATE app.tbBibliotecaPrestamos SET Bpr_FechaVence = @Nueva, Bpr_Renovaciones = Bpr_Renovaciones + 1 WHERE Bpr_Id = @Bpr_Id;
    COMMIT;

    SELECT @Bpr_Id AS Id, CAST('renovado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, @Nueva AS Fecha,
           (SELECT CAST(Bpr_Renovaciones AS int) FROM app.tbBibliotecaPrestamos WHERE Bpr_Id = @Bpr_Id) AS Cantidad;
END
GO

-- Prestar un libro de texto a todos los alumnos activos de una sección del año (todo o nada).
-- Se salta a quien ya tiene un ejemplar de ese título.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_PrestarSeccion
    @Sea_Id  int,
    @Bti_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Ani int = app.FN_Biblioteca_AnioActivo();
    DECLARE @Msg nvarchar(400);

    DECLARE @Tipo varchar(10), @Titulo nvarchar(255);
    SELECT @Tipo = Bti_Tipo, @Titulo = Bti_Titulo FROM app.tbBibliotecaTitulos WHERE Bti_Id = @Bti_Id AND Bti_EsEliminado = 0;
    IF @Tipo IS NULL THROW 50046, N'Ese título no existe.', 1;
    IF @Tipo <> 'texto' THROW 50069, N'Solo los libros de texto se prestan a una sección completa.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbSeccionesAnio WHERE Sea_Id = @Sea_Id AND Ani_Id = @Ani AND Sea_EsEliminado = 0)
        THROW 50070, N'Esa sección no es del año escolar activo.', 1;

    BEGIN TRAN;
    DECLARE @Alumnos TABLE (N int IDENTITY(1,1) PRIMARY KEY, Alu_Id int NOT NULL UNIQUE);
    INSERT INTO @Alumnos (Alu_Id)
    SELECT DISTINCT ma.Alu_Id
    FROM app.tbMatriculaAnio ma
    JOIN app.tbAlumnos a ON a.Alu_Id = ma.Alu_Id
    JOIN app.tbPersonas pe ON pe.Per_Id = a.Per_Id
    WHERE ma.Sea_Id = @Sea_Id AND ma.Ani_Id = @Ani AND ma.Mta_EsEliminado = 0 AND ma.Mta_Estado = 1
      AND ISNULL(a.Est_Id, 1) = 1 AND ISNULL(pe.Per_EsEliminado, 0) = 0;
    DECLARE @Total int = @@ROWCOUNT;
    IF @Total = 0 THROW 50071, N'Esta sección no tiene alumnos activos.', 1;

    DELETE x FROM @Alumnos x
    WHERE EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos p WITH (UPDLOCK, HOLDLOCK)
                  JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
                  WHERE p.Alu_Id = x.Alu_Id AND p.Bpr_FechaDevolucion IS NULL AND e.Bti_Id = @Bti_Id);
    DECLARE @Faltan int = (SELECT COUNT(*) FROM @Alumnos);
    IF @Faltan = 0 THROW 50072, N'Todos los alumnos activos de esta sección ya tienen un ejemplar de este título.', 1;

    DECLARE @Libres TABLE (N int IDENTITY(1,1) PRIMARY KEY, Bej_Id int NOT NULL);
    INSERT INTO @Libres (Bej_Id)
    SELECT e.Bej_Id FROM app.tbBibliotecaEjemplares e WITH (UPDLOCK, HOLDLOCK)
    WHERE e.Bti_Id = @Bti_Id AND e.Bej_Estado = 'disponible'
      AND NOT EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos p WHERE p.Bej_Id = e.Bej_Id AND p.Bpr_FechaDevolucion IS NULL)
      AND NOT EXISTS (SELECT 1 FROM app.tbBibliotecaReservas r WHERE r.Bej_Id = e.Bej_Id AND r.Bre_Estado = 'apartado')
    ORDER BY e.Bej_Id;
    DECLARE @Hay int = @@ROWCOUNT;
    IF @Hay < @Faltan
    BEGIN
        SET @Msg = CONCAT(N'Solo hay ', @Hay, N' ejemplar(es) disponible(s) para ', @Faltan, N' alumno(s). No se prestó ninguno.');
        THROW 50073, @Msg, 1;
    END

    DECLARE @Vence date = (SELECT Ani_FechaFin FROM app.tbAnioLectivo WHERE Ani_Id = @Ani);
    IF @Vence IS NULL OR @Vence <= @Hoy
        SET @Vence = DATEADD(DAY, ISNULL((SELECT Brg_DiasAlumno FROM app.tbBibliotecaReglas WHERE Brg_Id = 1), 14), @Hoy);

    -- Numerar en el mismo orden alumnos y ejemplares.
    ;WITH al AS (SELECT Alu_Id, ROW_NUMBER() OVER (ORDER BY N) AS R FROM @Alumnos),
          ej AS (SELECT Bej_Id, ROW_NUMBER() OVER (ORDER BY N) AS R FROM @Libres)
    INSERT INTO app.tbBibliotecaPrestamos (Bej_Id, Alu_Id, Bpr_FechaPrestamo, Bpr_FechaVence, Sea_Id, Bpr_UsuarioPresta)
    SELECT ej.Bej_Id, al.Alu_Id, @Hoy, @Vence, @Sea_Id, @Usuario
    FROM al JOIN ej ON ej.R = al.R;

    UPDATE r SET Bre_Estado = 'retirado', Bre_FechaCierre = @Hoy, Bre_UsuarioCierra = @Usuario, Bej_Id = NULL
    FROM app.tbBibliotecaReservas r JOIN @Alumnos x ON x.Alu_Id = r.Alu_Id
    WHERE r.Bti_Id = @Bti_Id AND r.Bre_Estado IN ('espera', 'apartado');
    COMMIT;

    SELECT @Bti_Id AS Id, CAST('prestados' AS varchar(20)) AS Estado,
           CAST(CASE WHEN @Total > @Faltan THEN CONCAT(@Total - @Faltan, N' alumno(s) ya lo tenían.') END AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, @Vence AS Fecha, @Faltan AS Cantidad;
END
GO

-- Poner a alguien en la cola de un título. Si hay un ejemplar libre, se le aparta de una vez.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_Reservar
    @Bti_Id  int,
    @Alu_Id  int = NULL,
    @Emp_Id  int = NULL,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF @Alu_Id = 0 SET @Alu_Id = NULL;
    IF @Emp_Id = 0 SET @Emp_Id = NULL;
    IF (@Alu_Id IS NULL AND @Emp_Id IS NULL) OR (@Alu_Id IS NOT NULL AND @Emp_Id IS NOT NULL)
        THROW 50058, N'Elija quién espera el libro.', 1;
    DECLARE @Lector varchar(10) = CASE WHEN @Alu_Id IS NOT NULL THEN 'alumno' ELSE 'empleado' END;
    DECLARE @LectorId int = ISNULL(@Alu_Id, @Emp_Id);
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Msg nvarchar(400);

    BEGIN TRAN;
    IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaTitulos WITH (UPDLOCK, HOLDLOCK) WHERE Bti_Id = @Bti_Id AND Bti_EsEliminado = 0)
        THROW 50046, N'Ese título no existe.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaEjemplares WHERE Bti_Id = @Bti_Id AND Bej_Estado IN ('disponible', 'danado'))
        THROW 50074, N'Este título no tiene ejemplares en la biblioteca.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.vwBibliotecaLectores WHERE Tipo = @Lector AND Id = @LectorId AND EsActivo = 1)
        THROW 50061, N'Esta persona no está activa en el colegio.', 1;
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaReservas WHERE Bti_Id = @Bti_Id AND Bre_Lector = @Lector AND Bre_LectorId = @LectorId
               AND Bre_Estado IN ('espera', 'apartado'))
        THROW 50075, N'Esta persona ya está en la cola de este título.', 1;
    IF EXISTS (SELECT 1 FROM app.tbBibliotecaPrestamos p JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
               WHERE p.Bpr_Lector = @Lector AND p.Bpr_LectorId = @LectorId AND p.Bpr_FechaDevolucion IS NULL AND e.Bti_Id = @Bti_Id)
        THROW 50063, N'Esta persona ya tiene un ejemplar de este título.', 1;

    DECLARE @Max int = (SELECT CASE WHEN @Lector = 'alumno' THEN Brg_MaxAlumno ELSE Brg_MaxEmpleado END FROM app.tbBibliotecaReglas WHERE Brg_Id = 1);
    DECLARE @Espera int = (SELECT COUNT(*) FROM app.tbBibliotecaReservas WHERE Bre_Lector = @Lector AND Bre_LectorId = @LectorId
                           AND Bre_Estado IN ('espera', 'apartado'));
    IF @Espera >= ISNULL(@Max, 3)
    BEGIN
        SET @Msg = CONCAT(N'Esta persona ya espera ', @Espera, N' título(s): es el máximo de libros que se presta a la vez.');
        THROW 50076, @Msg, 1;
    END

    INSERT INTO app.tbBibliotecaReservas (Bti_Id, Alu_Id, Emp_Id, Bre_FechaReserva, Bre_UsuarioRegistra)
    VALUES (@Bti_Id, @Alu_Id, @Emp_Id, @Hoy, @Usuario);
    DECLARE @Id int = SCOPE_IDENTITY();

    EXEC app.PR_Biblioteca_ApartarSiguiente @Bti_Id;
    COMMIT;

    SELECT r.Bre_Id AS Id, CAST(r.Bre_Estado AS varchar(20)) AS Estado, CAST(e.Bej_Codigo AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, r.Bre_ApartadoHasta AS Fecha,
           CASE WHEN r.Bre_Estado = 'espera'
                THEN (SELECT COUNT(*) FROM app.tbBibliotecaReservas q WHERE q.Bti_Id = r.Bti_Id AND q.Bre_Estado = 'espera' AND q.Bre_Id <= r.Bre_Id) END AS Cantidad
    FROM app.tbBibliotecaReservas r
    LEFT JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = r.Bej_Id
    WHERE r.Bre_Id = @Id;
END
GO

-- Quitar a alguien de la cola. Si tenía un ejemplar apartado, pasa al siguiente.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_ReservaCancelar
    @Bre_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRAN;
    DECLARE @Bti int, @Estado varchar(10);
    SELECT @Bti = Bti_Id, @Estado = Bre_Estado FROM app.tbBibliotecaReservas WITH (UPDLOCK, HOLDLOCK) WHERE Bre_Id = @Bre_Id;
    IF @Bti IS NULL THROW 50077, N'Esa reserva no existe.', 1;
    IF @Estado NOT IN ('espera', 'apartado') THROW 50078, N'Esta reserva ya terminó.', 1;

    UPDATE app.tbBibliotecaReservas
       SET Bre_Estado = 'cancelado', Bej_Id = NULL, Bre_FechaCierre = app.FN_Biblioteca_Hoy(), Bre_UsuarioCierra = @Usuario
     WHERE Bre_Id = @Bre_Id;
    IF @Estado = 'apartado' EXEC app.PR_Biblioteca_ApartarSiguiente @Bti;
    COMMIT;

    SELECT @Bre_Id AS Id, CAST('cancelado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

-- Cargar una multa pendiente a la cuenta del alumno (concepto «Multa de biblioteca»).
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_MultaCargar
    @Bpr_Id  int,
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @Hoy date = app.FN_Biblioteca_Hoy();
    DECLARE @Usu int = ISNULL(NULLIF(@Usuario, 0), 1);

    BEGIN TRAN;
    DECLARE @Alu int, @Multa decimal(10,2), @Estado varchar(10), @Dias int, @Titulo nvarchar(255), @Existe bit = 0;
    SELECT @Existe = 1, @Alu = p.Alu_Id, @Multa = p.Bpr_Multa, @Estado = p.Bpr_MultaEstado, @Dias = p.Bpr_DiasAtraso, @Titulo = t.Bti_Titulo
    FROM app.tbBibliotecaPrestamos p WITH (UPDLOCK, HOLDLOCK)
    JOIN app.tbBibliotecaEjemplares e ON e.Bej_Id = p.Bej_Id
    JOIN app.tbBibliotecaTitulos t ON t.Bti_Id = e.Bti_Id
    WHERE p.Bpr_Id = @Bpr_Id;
    IF @Existe = 0 THROW 50066, N'Ese préstamo no existe.', 1;
    IF @Alu IS NULL THROW 50079, N'Solo las multas de alumnos se cargan a una cuenta.', 1;
    IF ISNULL(@Estado, '') <> 'pendiente' OR ISNULL(@Multa, 0) <= 0 THROW 50080, N'Esta multa ya se decidió.', 1;

    DECLARE @Cpa int = (SELECT TOP (1) Cpa_Id FROM finanza.tbConceptosPago
                        WHERE Cpa_Descripcion = N'Multa de biblioteca' AND Cpa_EsEliminado = 0 ORDER BY Cpa_Id);
    IF @Cpa IS NULL THROW 50081, N'Falta el concepto de pago «Multa de biblioteca».', 1;

    DECLARE @Texto nvarchar(300) = CONCAT(N'Multa de biblioteca: ', LEFT(@Titulo, 150), N' (', @Dias, N' día(s) de atraso)');
    DECLARE @Mes tinyint = MONTH(@Hoy), @Anio smallint = YEAR(@Hoy), @Cco int = NULL;

    -- 1) Cargo de multa pendiente del mes: la multa se suma ahí.
    SELECT TOP (1) @Cco = Cco_Id FROM finanza.tbCuentasCobrar WITH (UPDLOCK, HOLDLOCK)
    WHERE Alu_Id = @Alu AND Cpa_Id = @Cpa AND Cco_EsEliminado = 0 AND Cco_Mes = @Mes AND Cco_Anio = @Anio
      AND Epa_Id IN (1, 3) AND Cco_MontoPendiente > 0;

    -- 2) El mes ya tiene un cargo de multa pagado o cancelado: otro cargo de multa pendiente del alumno.
    IF @Cco IS NULL AND EXISTS (SELECT 1 FROM finanza.tbCuentasCobrar WHERE Alu_Id = @Alu AND Cpa_Id = @Cpa AND Cco_EsEliminado = 0
                                AND Cco_Mes = @Mes AND Cco_Anio = @Anio)
    BEGIN
        SELECT TOP (1) @Cco = Cco_Id FROM finanza.tbCuentasCobrar WITH (UPDLOCK, HOLDLOCK)
        WHERE Alu_Id = @Alu AND Cpa_Id = @Cpa AND Cco_EsEliminado = 0 AND Epa_Id IN (1, 3) AND Cco_MontoPendiente > 0
        ORDER BY Cco_Id DESC;

        -- 3) Si no hay, el siguiente mes libre.
        IF @Cco IS NULL
        BEGIN
            DECLARE @i int = 0;
            WHILE @i < 36 AND EXISTS (SELECT 1 FROM finanza.tbCuentasCobrar WHERE Alu_Id = @Alu AND Cpa_Id = @Cpa AND Cco_EsEliminado = 0
                                      AND Cco_Mes = @Mes AND Cco_Anio = @Anio)
            BEGIN
                SET @i += 1;
                SET @Mes = MONTH(DATEADD(MONTH, @i, @Hoy));
                SET @Anio = YEAR(DATEADD(MONTH, @i, @Hoy));
            END
        END
    END

    IF @Cco IS NOT NULL
    BEGIN
        UPDATE finanza.tbCuentasCobrar
           SET Cco_MontoOriginal = Cco_MontoOriginal + @Multa, Cco_MontoTotal = Cco_MontoTotal + @Multa,
               Cco_MontoPendiente = Cco_MontoPendiente + @Multa,
               Cco_Observaciones = LEFT(CONCAT(Cco_Observaciones, CASE WHEN Cco_Observaciones IS NULL THEN N'' ELSE N'; ' END, @Texto), 300),
               Cco_UsuarioModifica = @Usu, Cco_FechaModifica = GETDATE()
         WHERE Cco_Id = @Cco;
        INSERT INTO finanza.tbCuentasCobrarHistorial (Cco_Id, Cgh_Accion, Cgh_Detalle, Cgh_Fecha, Cgh_Usuario)
        VALUES (@Cco, N'Multa agregada', LEFT(CONCAT(N'Se sumaron ', FORMAT(@Multa, 'N2'), N'. ', @Texto), 400), GETDATE(), @Usu);
    END
    ELSE
    BEGIN
        INSERT INTO finanza.tbCuentasCobrar (Alu_Id, Cpa_Id, Tar_Id, Cco_MontoOriginal, Cco_MontoDescuento, Cco_MontoMora,
                                             Cco_MontoTotal, Cco_MontoPendiente, Cco_FechaEmision, Cco_FechaVencimiento,
                                             Epa_Id, Cco_Observaciones, Cco_UsuarioRegistra, Cco_Mes, Cco_Anio)
        VALUES (@Alu, @Cpa, NULL, @Multa, 0, 0, @Multa, @Multa, @Hoy, DATEADD(DAY, 30, @Hoy), 1, @Texto, @Usu, @Mes, @Anio);
        SET @Cco = SCOPE_IDENTITY();
        INSERT INTO finanza.tbCuentasCobrarHistorial (Cco_Id, Cgh_Accion, Cgh_Detalle, Cgh_Fecha, Cgh_Usuario)
        VALUES (@Cco, N'Creado', LEFT(@Texto, 400), GETDATE(), @Usu);
    END

    UPDATE app.tbBibliotecaPrestamos
       SET Bpr_MultaEstado = 'cargada', Cco_Id = @Cco, Bpr_MultaUsuario = @Usuario, Bpr_MultaFecha = GETDATE()
     WHERE Bpr_Id = @Bpr_Id;
    COMMIT;

    SELECT @Bpr_Id AS Id, CAST('cargada' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           @Multa AS Monto, CAST(NULL AS date) AS Fecha, @Cco AS Cantidad;
END
GO

-- Condonar (perdonar) una multa pendiente, con motivo.
CREATE OR ALTER PROCEDURE app.PR_Biblioteca_MultaCondonar
    @Bpr_Id  int,
    @Motivo  nvarchar(400),
    @Usuario int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF @Motivo IS NULL THROW 50082, N'Escriba el motivo por el que se condona la multa.', 1;
    IF LEN(@Motivo) > 300 THROW 50083, N'El motivo admite hasta 300 caracteres.', 1;

    BEGIN TRAN;
    DECLARE @Estado varchar(10), @Multa decimal(10,2), @Existe bit = 0;
    SELECT @Existe = 1, @Estado = Bpr_MultaEstado, @Multa = Bpr_Multa FROM app.tbBibliotecaPrestamos WITH (UPDLOCK, HOLDLOCK) WHERE Bpr_Id = @Bpr_Id;
    IF @Existe = 0 THROW 50066, N'Ese préstamo no existe.', 1;
    IF ISNULL(@Estado, '') <> 'pendiente' THROW 50080, N'Esta multa ya se decidió.', 1;
    UPDATE app.tbBibliotecaPrestamos
       SET Bpr_MultaEstado = 'condonada', Bpr_MultaMotivo = @Motivo, Bpr_MultaUsuario = @Usuario, Bpr_MultaFecha = GETDATE()
     WHERE Bpr_Id = @Bpr_Id;
    COMMIT;

    SELECT @Bpr_Id AS Id, CAST('condonada' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           @Multa AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Biblioteca_ReglasGuardar
    @DiasAlumno           int,
    @DiasEmpleado         int,
    @RenovacionesAlumno   int,
    @RenovacionesEmpleado int,
    @MaxAlumno            int,
    @MaxEmpleado          int,
    @DiasApartado         int,
    @MultaDia             decimal(10,2),
    @TopeMulta            decimal(10,2) = NULL,
    @Usuario              int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @DiasAlumno NOT BETWEEN 1 AND 365 OR @DiasEmpleado NOT BETWEEN 1 AND 365
        THROW 50084, N'Los días de préstamo van de 1 a 365.', 1;
    IF @RenovacionesAlumno NOT BETWEEN 0 AND 10 OR @RenovacionesEmpleado NOT BETWEEN 0 AND 10
        THROW 50085, N'Las renovaciones van de 0 a 10.', 1;
    IF @MaxAlumno NOT BETWEEN 1 AND 100 OR @MaxEmpleado NOT BETWEEN 1 AND 200
        THROW 50086, N'El máximo de libros a la vez va de 1 a 100 para alumnos y de 1 a 200 para empleados.', 1;
    IF @DiasApartado NOT BETWEEN 1 AND 30 THROW 50087, N'Los días para retirar un apartado van de 1 a 30.', 1;
    IF @MultaDia IS NULL OR @MultaDia < 0 OR @MultaDia > 10000 THROW 50088, N'La multa por día va de 0 a 10,000.', 1;
    IF @TopeMulta IS NOT NULL AND (@TopeMulta <= 0 OR @TopeMulta > 100000) THROW 50089, N'El tope de la multa debe ser mayor que cero (o déjelo vacío).', 1;

    UPDATE app.tbBibliotecaReglas
       SET Brg_DiasAlumno = @DiasAlumno, Brg_DiasEmpleado = @DiasEmpleado,
           Brg_RenovacionesAlumno = @RenovacionesAlumno, Brg_RenovacionesEmpleado = @RenovacionesEmpleado,
           Brg_MaxAlumno = @MaxAlumno, Brg_MaxEmpleado = @MaxEmpleado, Brg_DiasApartado = @DiasApartado,
           Brg_MultaDia = @MultaDia, Brg_TopeMulta = @TopeMulta, Brg_UsuarioModifica = @Usuario, Brg_FechaModifica = GETDATE()
     WHERE Brg_Id = 1;

    SELECT 1 AS Id, CAST('guardado' AS varchar(20)) AS Estado, CAST(NULL AS nvarchar(400)) AS Detalle,
           CAST(NULL AS decimal(10,2)) AS Monto, CAST(NULL AS date) AS Fecha, CAST(NULL AS int) AS Cantidad;
END
GO

/* ---------------------------------------------------------------- Concepto de pago de las multas */
IF NOT EXISTS (SELECT 1 FROM finanza.tbConceptosPago WHERE Cpa_Descripcion = N'Multa de biblioteca' AND Cpa_EsEliminado = 0)
    INSERT INTO finanza.tbConceptosPago (Cpa_Descripcion, Cpa_EsRecurrente, Cpa_EsObligatorio, Cpa_EsActivo, Cpa_EsEliminado, Cpa_UsuarioRegistra)
    VALUES (N'Multa de biblioteca', 0, 0, 1, 0, 1);
GO

/* ---------------------------------------------------------------- Permisos
   Catálogo de biblioteca  = ver catálogo y ejemplares (admin, secretaria, director, docente)
   Administrar biblioteca  = títulos, ejemplares y reglas (admin, secretaria)
   Mostrador de biblioteca = prestar, devolver, renovar, reservas y multas (admin, secretaria)
   No hay rol de bibliotecario: la biblioteca la atiende Secretaría. */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Catálogo de biblioteca',  N'|admin|secretaria|director|docente|'),
    (N'Administrar biblioteca',  N'|admin|secretaria|'),
    (N'Mostrador de biblioteca', N'|admin|secretaria|');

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

/* ---------------------------------------------------------------- Datos de demostración («PRUEBA …») */
IF NOT EXISTS (SELECT 1 FROM app.tbBibliotecaTitulos WHERE Bti_Titulo LIKE N'PRUEBA %')
BEGIN
    DECLARE @Mat int = (SELECT TOP (1) Mat_Id FROM app.tbMaterias WHERE Mat_Nombre = N'Matemáticas' AND ISNULL(Mat_EsEliminado, 0) = 0);
    DECLARE @Esp int = (SELECT TOP (1) Mat_Id FROM app.tbMaterias WHERE Mat_Nombre = N'Español' AND ISNULL(Mat_EsEliminado, 0) = 0);
    DECLARE @T TABLE (Clave varchar(10), Titulo nvarchar(255), Autores nvarchar(255), Editorial nvarchar(120), Anio smallint,
                      Mat int, Categoria nvarchar(80), Tipo varchar(10), Prefijo nvarchar(20), Copias int, Ubicacion nvarchar(60));
    INSERT INTO @T VALUES
        ('CAS', N'PRUEBA Cien años de soledad', N'Gabriel García Márquez', N'Sudamericana', 1967, NULL, N'Literatura', 'biblioteca', N'PRB-CAS', 3, N'Estante A-1'),
        ('PRI', N'PRUEBA El principito', N'Antoine de Saint-Exupéry', N'Salamandra', 1943, NULL, N'Literatura infantil', 'biblioteca', N'PRB-PRI', 2, N'Estante A-2'),
        ('HIS', N'PRUEBA Historia de Honduras', N'Varios autores', N'Guaymuras', 2015, NULL, N'Historia', 'biblioteca', N'PRB-HIS', 1, N'Estante B-1'),
        ('MAT', N'PRUEBA Matemáticas 7.º grado', N'Secretaría de Educación', N'SEDUC', 2024, @Mat, NULL, 'texto', N'PRB-MAT7', 45, N'Bodega de textos'),
        ('ESP', N'PRUEBA Español 7.º grado', N'Secretaría de Educación', N'SEDUC', 2024, @Esp, NULL, 'texto', N'PRB-ESP7', 5, N'Bodega de textos');

    INSERT INTO app.tbBibliotecaTitulos (Bti_Titulo, Bti_Autores, Bti_Editorial, Bti_AnioPublicacion, Mat_Id, Bti_Categoria, Bti_Tipo, Bti_UsuarioRegistra)
    SELECT Titulo, Autores, Editorial, Anio, Mat, Categoria, Tipo, 1 FROM @T;

    INSERT INTO app.tbBibliotecaEjemplares (Bti_Id, Bej_Codigo, Bej_Ubicacion, Bej_UsuarioRegistra)
    SELECT b.Bti_Id, CONCAT(x.Prefijo, N'-', RIGHT(CONCAT(N'00', n.N), 2)), x.Ubicacion, 1
    FROM @T x
    JOIN app.tbBibliotecaTitulos b ON b.Bti_Titulo = x.Titulo AND b.Bti_EsEliminado = 0
    CROSS APPLY (SELECT TOP (x.Copias) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS N FROM sys.all_objects) n;
END
GO
