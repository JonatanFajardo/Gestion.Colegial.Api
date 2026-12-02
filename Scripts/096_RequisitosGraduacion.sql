/* =============================================================================
   096 · Requisitos de graduación por carrera (planes de graduación)
   (requiere los scripts 082 y 090)

   Espejo de Skuul (GraduationPlan / GraduationRequirement / GraduationExemption / GraduationProgress):
   un plan por carrera (o general, para todas las carreras que gradúan) con requisitos en árbol:
     - un plan o etapa dice cómo se cuentan sus elementos: todos · al menos uno · al menos N ·
       al menos N créditos; puede pedir además un mínimo de créditos; una etapa puede ir negada (NO);
     - requisitos: materia aprobada (nota final del cierre del año o promedio de los parciales
       publicados, igual que ve la familia), horas acumuladas de un tipo (Trabajo Educativo Social,
       práctica profesional…), documento entregado en el expediente del alumno, o requisito manual
       que marca Secretaría; cada uno con créditos, obligatorio u opcional, y negación;
     - exención con motivo de un alumno en un requisito (cuenta como cumplido).
   Un plan o etapa sin requisitos nunca queda completo; un plan nuevo nace inactivo y solo se activa
   con al menos un requisito. Sin plan activo para su carrera, la graduación sigue igual que antes.

   Tablas: app.tbPlanesGraduacion (Pgr_), app.tbConceptosHorasGraduacion (Chg_),
           app.tbRequisitosGraduacion (Rqg_), app.tbHorasGraduacion (Hrg_),
           app.tbCumplimientosGraduacion (Cmg_), app.tbExencionesGraduacion (Exg_),
           app.tbPlanesGraduacionHistorial (Pgh_).
   Cálculo: app.FN_Graduacion_Evaluar (una fila por alumno, plan, etapa y requisito).
   Cambia:  app.spGraduarAlumno (misma firma y mismo comportamiento del script 090) además rechaza al
            alumno que no completa los planes activos de su carrera, salvo los requisitos eximidos.
   Permisos:
     Planes de graduación         = ver los planes (admin, director, secretaria)
     Editar planes de graduación  = crear, cambiar, copiar, activar y quitar planes, etapas, requisitos
                                    y tipos de horas; eximir a un alumno (admin, director)
     Avance de graduación         = ver a quién le falta qué; registrar horas y marcar requisitos
                                    manuales (admin, director, secretaria)
     El encargado ve el avance de su hijo en el portal (Portal de padres).
   Errores de validación: 50096. Idempotente: se puede correr varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ───────────────────────────── Tablas ───────────────────────────── */
IF OBJECT_ID(N'app.tbPlanesGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbPlanesGraduacion
    (
        Pgr_Id                 int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPlanesGraduacion PRIMARY KEY,
        Pgr_PadreId            int            NULL CONSTRAINT FK_tbPlanesGraduacion_Padre REFERENCES app.tbPlanesGraduacion (Pgr_Id),
        Cur_Id                 int            NULL CONSTRAINT FK_tbPlanesGraduacion_Curso REFERENCES app.tbCursos (Cur_Id),
        Pgr_Nombre             nvarchar(100)  NOT NULL,
        Pgr_Descripcion        nvarchar(1000) NULL,
        Pgr_Operador           varchar(20)    NOT NULL CONSTRAINT DF_tbPlanesGraduacion_Operador DEFAULT ('todos'),
        Pgr_Cantidad           int            NULL,
        Pgr_UsaCreditos        bit            NOT NULL CONSTRAINT DF_tbPlanesGraduacion_UsaCreditos DEFAULT (0),
        Pgr_CreditosRequeridos int            NULL,
        Pgr_EsNegado           bit            NOT NULL CONSTRAINT DF_tbPlanesGraduacion_EsNegado DEFAULT (0),
        Pgr_Orden              int            NOT NULL CONSTRAINT DF_tbPlanesGraduacion_Orden DEFAULT (0),
        Pgr_EsActivo           bit            NOT NULL CONSTRAINT DF_tbPlanesGraduacion_EsActivo DEFAULT (1),
        Pgr_EsEliminado        bit            NOT NULL CONSTRAINT DF_tbPlanesGraduacion_EsEliminado DEFAULT (0),
        Pgr_UsuarioRegistra    int            NULL,
        Pgr_FechaRegistra      datetime       NOT NULL CONSTRAINT DF_tbPlanesGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Pgr_UsuarioModifica    int            NULL,
        Pgr_FechaModifica      datetime       NULL,
        CONSTRAINT CK_tbPlanesGraduacion_Operador CHECK (Pgr_Operador IN ('todos', 'alguno', 'al_menos', 'al_menos_creditos')),
        CONSTRAINT CK_tbPlanesGraduacion_Cantidad CHECK (Pgr_Cantidad IS NULL OR Pgr_Cantidad BETWEEN 1 AND 1000),
        CONSTRAINT CK_tbPlanesGraduacion_Creditos CHECK (Pgr_CreditosRequeridos IS NULL OR Pgr_CreditosRequeridos BETWEEN 1 AND 1000)
    );
    CREATE INDEX IX_tbPlanesGraduacion_Padre ON app.tbPlanesGraduacion (Pgr_PadreId);
END
GO
-- El nombre de un plan (no de una etapa) no se repite entre los planes vigentes.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_tbPlanesGraduacion_Nombre' AND object_id = OBJECT_ID(N'app.tbPlanesGraduacion'))
    CREATE UNIQUE INDEX UX_tbPlanesGraduacion_Nombre ON app.tbPlanesGraduacion (Pgr_Nombre)
    WHERE Pgr_PadreId IS NULL AND Pgr_EsEliminado = 0;
GO

IF OBJECT_ID(N'app.tbConceptosHorasGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbConceptosHorasGraduacion
    (
        Chg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbConceptosHorasGraduacion PRIMARY KEY,
        Chg_Nombre          nvarchar(100) NOT NULL,
        Chg_EsActivo        bit           NOT NULL CONSTRAINT DF_tbConceptosHorasGraduacion_EsActivo DEFAULT (1),
        Chg_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbConceptosHorasGraduacion_EsEliminado DEFAULT (0),
        Chg_UsuarioRegistra int           NULL,
        Chg_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbConceptosHorasGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Chg_UsuarioModifica int           NULL,
        Chg_FechaModifica   datetime      NULL
    );
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_tbConceptosHorasGraduacion_Nombre' AND object_id = OBJECT_ID(N'app.tbConceptosHorasGraduacion'))
    CREATE UNIQUE INDEX UX_tbConceptosHorasGraduacion_Nombre ON app.tbConceptosHorasGraduacion (Chg_Nombre)
    WHERE Chg_EsEliminado = 0;
GO
-- Tipos de horas habituales en los bachilleratos técnicos.
INSERT INTO app.tbConceptosHorasGraduacion (Chg_Nombre)
SELECT x.Nombre
FROM (VALUES (N'Trabajo Educativo Social (TES)'), (N'Práctica profesional')) x (Nombre)
WHERE NOT EXISTS (SELECT 1 FROM app.tbConceptosHorasGraduacion c WHERE c.Chg_Nombre = x.Nombre AND c.Chg_EsEliminado = 0);
GO

IF OBJECT_ID(N'app.tbRequisitosGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbRequisitosGraduacion
    (
        Rqg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbRequisitosGraduacion PRIMARY KEY,
        Pgr_Id              int           NOT NULL CONSTRAINT FK_tbRequisitosGraduacion_Plan REFERENCES app.tbPlanesGraduacion (Pgr_Id),
        Rqg_Tipo            varchar(12)   NOT NULL,
        Rqg_Descripcion     nvarchar(255) NOT NULL,
        Mat_Id              int           NULL CONSTRAINT FK_tbRequisitosGraduacion_Materia REFERENCES app.tbMaterias (Mat_Id),
        Rqg_NotaMinima      decimal(5,2)  NULL,
        Chg_Id              int           NULL CONSTRAINT FK_tbRequisitosGraduacion_Concepto REFERENCES app.tbConceptosHorasGraduacion (Chg_Id),
        Rqg_HorasRequeridas decimal(7,2)  NULL,
        TDoc_Id             int           NULL CONSTRAINT FK_tbRequisitosGraduacion_Documento REFERENCES app.tbTiposDocumento (TDoc_Id),
        Rqg_Creditos        int           NOT NULL CONSTRAINT DF_tbRequisitosGraduacion_Creditos DEFAULT (1),
        Rqg_EsObligatorio   bit           NOT NULL CONSTRAINT DF_tbRequisitosGraduacion_EsObligatorio DEFAULT (1),
        Rqg_EsNegado        bit           NOT NULL CONSTRAINT DF_tbRequisitosGraduacion_EsNegado DEFAULT (0),
        Rqg_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbRequisitosGraduacion_EsEliminado DEFAULT (0),
        Rqg_UsuarioRegistra int           NULL,
        Rqg_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbRequisitosGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Rqg_UsuarioModifica int           NULL,
        Rqg_FechaModifica   datetime      NULL,
        CONSTRAINT CK_tbRequisitosGraduacion_Tipo CHECK (
            (Rqg_Tipo = 'materia' AND Mat_Id IS NOT NULL)
         OR (Rqg_Tipo = 'horas' AND Chg_Id IS NOT NULL AND Rqg_HorasRequeridas > 0)
         OR (Rqg_Tipo = 'documento' AND TDoc_Id IS NOT NULL)
         OR (Rqg_Tipo = 'manual')),
        CONSTRAINT CK_tbRequisitosGraduacion_Nota CHECK (Rqg_NotaMinima IS NULL OR Rqg_NotaMinima BETWEEN 0 AND 100),
        CONSTRAINT CK_tbRequisitosGraduacion_Creditos CHECK (Rqg_Creditos BETWEEN 0 AND 100)
    );
    CREATE INDEX IX_tbRequisitosGraduacion_Plan ON app.tbRequisitosGraduacion (Pgr_Id);
END
GO

IF OBJECT_ID(N'app.tbHorasGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbHorasGraduacion
    (
        Hrg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbHorasGraduacion PRIMARY KEY,
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbHorasGraduacion_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Chg_Id              int           NOT NULL CONSTRAINT FK_tbHorasGraduacion_Concepto REFERENCES app.tbConceptosHorasGraduacion (Chg_Id),
        Hrg_Fecha           date          NOT NULL,
        Hrg_Horas           decimal(7,2)  NOT NULL,
        Hrg_Detalle         nvarchar(300) NOT NULL,
        Hrg_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbHorasGraduacion_EsEliminado DEFAULT (0),
        Hrg_UsuarioRegistra int           NULL,
        Hrg_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbHorasGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Hrg_UsuarioModifica int           NULL,
        Hrg_FechaModifica   datetime      NULL,
        CONSTRAINT CK_tbHorasGraduacion_Horas CHECK (Hrg_Horas > 0 AND Hrg_Horas <= 500)
    );
    CREATE INDEX IX_tbHorasGraduacion_Alumno ON app.tbHorasGraduacion (Alu_Id, Chg_Id);
END
GO

IF OBJECT_ID(N'app.tbCumplimientosGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbCumplimientosGraduacion
    (
        Cmg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbCumplimientosGraduacion PRIMARY KEY,
        Rqg_Id              int           NOT NULL CONSTRAINT FK_tbCumplimientosGraduacion_Requisito REFERENCES app.tbRequisitosGraduacion (Rqg_Id),
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbCumplimientosGraduacion_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Cmg_Fecha           date          NOT NULL,
        Cmg_Observacion     nvarchar(500) NULL,
        Cmg_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbCumplimientosGraduacion_EsEliminado DEFAULT (0),
        Cmg_UsuarioRegistra int           NULL,
        Cmg_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbCumplimientosGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Cmg_UsuarioModifica int           NULL,
        Cmg_FechaModifica   datetime      NULL
    );
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_tbCumplimientosGraduacion' AND object_id = OBJECT_ID(N'app.tbCumplimientosGraduacion'))
    CREATE UNIQUE INDEX UX_tbCumplimientosGraduacion ON app.tbCumplimientosGraduacion (Rqg_Id, Alu_Id)
    WHERE Cmg_EsEliminado = 0;
GO

IF OBJECT_ID(N'app.tbExencionesGraduacion', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbExencionesGraduacion
    (
        Exg_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbExencionesGraduacion PRIMARY KEY,
        Rqg_Id              int           NOT NULL CONSTRAINT FK_tbExencionesGraduacion_Requisito REFERENCES app.tbRequisitosGraduacion (Rqg_Id),
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbExencionesGraduacion_Alumno REFERENCES app.tbAlumnos (Alu_Id),
        Exg_Motivo          nvarchar(500) NOT NULL,
        Exg_EsEliminado     bit           NOT NULL CONSTRAINT DF_tbExencionesGraduacion_EsEliminado DEFAULT (0),
        Exg_UsuarioRegistra int           NULL,
        Exg_FechaRegistra   datetime      NOT NULL CONSTRAINT DF_tbExencionesGraduacion_FechaRegistra DEFAULT (GETDATE()),
        Exg_UsuarioModifica int           NULL,
        Exg_FechaModifica   datetime      NULL
    );
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_tbExencionesGraduacion' AND object_id = OBJECT_ID(N'app.tbExencionesGraduacion'))
    CREATE UNIQUE INDEX UX_tbExencionesGraduacion ON app.tbExencionesGraduacion (Rqg_Id, Alu_Id)
    WHERE Exg_EsEliminado = 0;
GO

-- Historial de cambios de los planes y del avance de cada alumno.
IF OBJECT_ID(N'app.tbPlanesGraduacionHistorial', N'U') IS NULL
BEGIN
    CREATE TABLE app.tbPlanesGraduacionHistorial
    (
        Pgh_Id      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbPlanesGraduacionHistorial PRIMARY KEY,
        Pgr_Id      int           NULL,
        Alu_Id      int           NULL,
        Pgh_Accion  nvarchar(40)  NOT NULL,
        Pgh_Detalle nvarchar(500) NULL,
        Usu_Id      int           NULL,
        Pgh_Fecha   datetime      NOT NULL CONSTRAINT DF_tbPlanesGraduacionHistorial_Fecha DEFAULT (GETDATE())
    );
    CREATE INDEX IX_tbPlanesGraduacionHistorial_Plan ON app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Fecha);
    CREATE INDEX IX_tbPlanesGraduacionHistorial_Alumno ON app.tbPlanesGraduacionHistorial (Alu_Id, Pgh_Fecha);
END
GO

/* ───────────────────────────── Funciones ───────────────────────────── */
-- 1 si la carrera termina en un grado en que el alumno se gradúa (BTP: Duodécimo). Los ciclos de
-- básica no: después de Noveno sigue Décimo (app.FN_CierreAnio_EsUltimoGrado del script 090).
CREATE OR ALTER FUNCTION app.FN_Graduacion_CarreraGradua (@Cur_Id int)
RETURNS bit
AS
BEGIN
    DECLARE @Niv int = (SELECT Niv_Id FROM app.tbCursos WHERE Cur_Id = @Cur_Id AND Cur_EsEliminado = 0);
    IF @Niv IS NULL RETURN 0;
    RETURN CASE WHEN EXISTS (
        SELECT 1 FROM app.tbCursosNiveles c
        WHERE c.Cun_EsEliminado = 0 AND c.Niv_Id = @Niv
          AND (NOT EXISTS (SELECT 1 FROM app.tbCursos_tbCursosNiveles x WHERE x.Cur_Id = @Cur_Id)
               OR EXISTS (SELECT 1 FROM app.tbCursos_tbCursosNiveles x WHERE x.Cur_Id = @Cur_Id AND x.Cun_Id = c.Cun_Id))
          AND app.FN_CierreAnio_EsUltimoGrado(c.Cun_Id, @Cur_Id) = 1) THEN 1 ELSE 0 END;
END
GO

-- Plan raíz de un plan o etapa.
CREATE OR ALTER FUNCTION app.FN_Graduacion_Raiz (@Pgr_Id int)
RETURNS int
AS
BEGIN
    DECLARE @Actual int = @Pgr_Id, @Padre int, @Vueltas int = 0;
    WHILE @Vueltas < 50
    BEGIN
        SELECT @Padre = Pgr_PadreId FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Actual;
        IF @Padre IS NULL BREAK;
        SET @Actual = @Padre;
        SET @Vueltas += 1;
    END
    RETURN @Actual;
END
GO

-- Número sin ceros de más ("40", "12.5").
CREATE OR ALTER FUNCTION app.FN_Graduacion_Numero (@Valor decimal(9,2))
RETURNS nvarchar(20)
AS
BEGIN
    IF @Valor IS NULL RETURN NULL;
    DECLARE @t nvarchar(20) = CONVERT(nvarchar(20), @Valor);
    IF @t LIKE N'%.00' RETURN LEFT(@t, LEN(@t) - 3);
    IF @t LIKE N'%.%0' RETURN LEFT(@t, LEN(@t) - 1);
    RETURN @t;
END
GO

/* app.FN_Graduacion_Evaluar: dónde está cada alumno en los planes que le aplican (GraduationProgress de
   Skuul). Una fila "alumno" por alumno (aunque no tenga plan) y, por cada plan activo de su carrera o
   general, una fila "plan", una por "etapa" activa y una por "requisito".
     @Alu_Id          un alumno (en cualquier estado) o NULL = alumnos activos según los filtros.
     @SoloCandidatos  1 = solo alumnos activos en el último grado de su carrera.
     @Pgr_Id          NULL = planes activos; un plan = solo ese plan aunque esté inactivo (vista previa).
   Requisito: Estado cumple · no_cumple · sin_nota · pendiente · exento; Cumple = cuenta a favor de su
   plan o etapa (con la negación aplicada). Plan o etapa: Estado completo · incompleto; Cumple = completo.
   Alumno: Estado sin_plan · completo · incompleto; Faltante = lo que le falta, separado por "; ". */
CREATE OR ALTER FUNCTION app.FN_Graduacion_Evaluar
(
    @Alu_Id int,
    @Cur_Id int,
    @Cun_Id int,
    @Sec_Id int,
    @SoloCandidatos bit,
    @Pgr_Id int
)
RETURNS @r TABLE
(
    Alu_Id             int            NOT NULL,
    Linea              varchar(10)    NOT NULL,
    Id                 int            NOT NULL,
    PadreId            int            NULL,
    RaizId             int            NULL,
    Nivel              int            NOT NULL,
    Orden              int            NOT NULL,
    Nombre             nvarchar(255)  NOT NULL,
    Descripcion        nvarchar(1000) NULL,
    Operador           varchar(20)    NULL,
    Cantidad           int            NULL,
    CreditosRequeridos int            NULL,
    EsNegado           bit            NOT NULL,
    EsObligatorio      bit            NOT NULL,
    Tipo               varchar(12)    NULL,
    RefId              int            NULL,
    Creditos           int            NULL,
    Estado             varchar(12)    NOT NULL,
    Cumple             bit            NOT NULL,
    Valor              decimal(9,2)   NULL,
    Meta               decimal(9,2)   NULL,
    Detalle            nvarchar(80)   NULL,
    Logrados           int            NULL,
    Total              int            NULL,
    CreditosGanados    int            NULL,
    Motivo             nvarchar(500)  NULL,
    Faltante           nvarchar(max)  NULL
)
AS
BEGIN
    DECLARE @NotaMinima decimal(5,2) = ISNULL((SELECT TOP (1) TRY_CAST(Con_Valor AS decimal(5,2))
                                              FROM app.tbConfiguracion WHERE Con_Clave = 'nota_minima_aprobacion'), 70);

    DECLARE @car TABLE (Cur_Id int PRIMARY KEY);
    INSERT @car SELECT Cur_Id FROM app.tbCursos WHERE Cur_EsEliminado = 0 AND app.FN_Graduacion_CarreraGradua(Cur_Id) = 1;

    DECLARE @alu TABLE (Alu_Id int PRIMARY KEY, Cur_Id int NOT NULL);
    INSERT @alu
    SELECT a.Alu_Id, a.Cur_Id
    FROM app.tbAlumnos a
    WHERE a.Cur_Id IN (SELECT Cur_Id FROM @car)
      AND (@Alu_Id IS NULL OR a.Alu_Id = @Alu_Id)
      AND (@Alu_Id IS NOT NULL OR a.Est_Id = 1)
      AND (@Cur_Id IS NULL OR a.Cur_Id = @Cur_Id)
      AND (@Cun_Id IS NULL OR a.Cun_Id = @Cun_Id)
      AND (@Sec_Id IS NULL OR a.Sec_Id = @Sec_Id)
      AND (ISNULL(@SoloCandidatos, 0) = 0 OR (a.Est_Id = 1 AND app.FN_CierreAnio_EsUltimoGrado(a.Cun_Id, a.Cur_Id) = 1));

    -- Estructura de los planes (las etapas inactivas o quitadas no cuentan, con todo lo que tienen debajo).
    DECLARE @plan TABLE (Pgr_Id int PRIMARY KEY, PadreId int NULL, RaizId int NOT NULL, Nivel int NOT NULL, Cur_Id int NULL,
                         Nombre nvarchar(100) NOT NULL, Descripcion nvarchar(1000) NULL, Operador varchar(20) NOT NULL,
                         Cantidad int NULL, UsaCreditos bit NOT NULL, CredReq int NULL, EsNegado bit NOT NULL, Orden int NOT NULL);
    WITH arbol AS
    (
        SELECT p.Pgr_Id, p.Pgr_PadreId, p.Pgr_Id AS RaizId, 0 AS Nivel, p.Cur_Id
        FROM app.tbPlanesGraduacion p
        WHERE p.Pgr_PadreId IS NULL AND p.Pgr_EsEliminado = 0
          AND ((@Pgr_Id IS NULL AND p.Pgr_EsActivo = 1) OR p.Pgr_Id = @Pgr_Id)
        UNION ALL
        SELECT h.Pgr_Id, h.Pgr_PadreId, a.RaizId, a.Nivel + 1, a.Cur_Id
        FROM app.tbPlanesGraduacion h
        INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId
        WHERE h.Pgr_EsEliminado = 0 AND h.Pgr_EsActivo = 1
    )
    INSERT @plan
    SELECT a.Pgr_Id, a.Pgr_PadreId, a.RaizId, a.Nivel, a.Cur_Id, p.Pgr_Nombre, p.Pgr_Descripcion, p.Pgr_Operador,
           p.Pgr_Cantidad, p.Pgr_UsaCreditos, p.Pgr_CreditosRequeridos, p.Pgr_EsNegado, p.Pgr_Orden
    FROM arbol a
    INNER JOIN app.tbPlanesGraduacion p ON p.Pgr_Id = a.Pgr_Id;

    DECLARE @nodo TABLE
    (
        Alu_Id int NOT NULL, Pgr_Id int NOT NULL, PadreId int NULL, Nivel int NOT NULL,
        Ganados int NOT NULL DEFAULT 0, Logrados int NOT NULL DEFAULT 0, Total int NOT NULL DEFAULT 0, Items int NOT NULL DEFAULT 0,
        Completo bit NULL, Cond bit NULL, Expandido bit NOT NULL DEFAULT 0,
        PRIMARY KEY (Alu_Id, Pgr_Id),
        INDEX IX_Padre (Alu_Id, PadreId)
    );
    INSERT @nodo (Alu_Id, Pgr_Id, PadreId, Nivel)
    SELECT u.Alu_Id, p.Pgr_Id, p.PadreId, p.Nivel
    FROM @alu u
    INNER JOIN @plan p ON p.Cur_Id IS NULL OR p.Cur_Id = u.Cur_Id;

    DECLARE @rq TABLE (Rqg_Id int PRIMARY KEY, Pgr_Id int NOT NULL, Tipo varchar(12) NOT NULL, Descripcion nvarchar(255) NOT NULL,
                       Mat_Id int NULL, NotaMinima decimal(5,2) NULL, Chg_Id int NULL, Horas decimal(7,2) NULL, TDoc_Id int NULL,
                       Creditos int NOT NULL, EsObligatorio bit NOT NULL, EsNegado bit NOT NULL);
    INSERT @rq
    SELECT r.Rqg_Id, r.Pgr_Id, r.Rqg_Tipo, r.Rqg_Descripcion, r.Mat_Id, r.Rqg_NotaMinima, r.Chg_Id, r.Rqg_HorasRequeridas,
           r.TDoc_Id, r.Rqg_Creditos, r.Rqg_EsObligatorio, r.Rqg_EsNegado
    FROM app.tbRequisitosGraduacion r
    WHERE r.Rqg_EsEliminado = 0 AND r.Pgr_Id IN (SELECT Pgr_Id FROM @plan);

    -- Notas que cuentan (solo resultados publicados, como en Skuul y en el portal): la nota final del
    -- cierre del año más reciente (año en cierre, cerrado o archivado); si no hay, el promedio de los
    -- parciales publicados.
    DECLARE @nota TABLE (Alu_Id int NOT NULL, Mat_Id int NOT NULL, Nota decimal(5,2) NULL, Aprobado bit NULL, Fuente nvarchar(80) NULL,
                         PRIMARY KEY (Alu_Id, Mat_Id));
    IF EXISTS (SELECT 1 FROM @rq WHERE Tipo = 'materia') AND EXISTS (SELECT 1 FROM @nodo)
    BEGIN
        INSERT @nota
        SELECT x.Alu_Id, x.Mat_Id, x.Rea_NotaFinal, CASE WHEN x.Rea_Resultado = 'aprobado' THEN 1 ELSE 0 END,
               CONCAT(N'Nota final ', x.Ani_Anio, N' (cierre del año)')
        FROM (
            SELECT r.Alu_Id, r.Mat_Id, r.Rea_NotaFinal, r.Rea_Resultado, an.Ani_Anio,
                   ROW_NUMBER() OVER (PARTITION BY r.Alu_Id, r.Mat_Id ORDER BY an.Ani_Anio DESC) AS rn
            FROM app.tbResultadosAnio r
            INNER JOIN app.tbAnioLectivo an ON an.Ani_Id = r.Ani_Id
            WHERE r.Rea_EsEliminado = 0 AND r.Rea_NotaFinal IS NOT NULL
              AND an.Ani_EsEliminado = 0 AND an.Ani_Estado IN (4, 5, 6)
              AND r.Alu_Id IN (SELECT Alu_Id FROM @alu)
              AND r.Mat_Id IN (SELECT Mat_Id FROM @rq WHERE Tipo = 'materia')
        ) x
        WHERE x.rn = 1;

        INSERT @nota
        SELECT n.Alu_Id, n.Mat_Id, CAST(AVG(CAST(n.Not_Nota AS decimal(9,2))) AS decimal(5,2)), NULL, N'Promedio de parciales publicados'
        FROM app.tbNotas n
        WHERE n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
          AND n.Alu_Id IN (SELECT Alu_Id FROM @alu)
          AND n.Mat_Id IN (SELECT Mat_Id FROM @rq WHERE Tipo = 'materia')
          AND EXISTS (SELECT 1 FROM app.tbCierresParcial cp
                      WHERE cp.Cpa_Anio = YEAR(n.[Not_Año]) AND cp.Sem_Id = n.Sem_Id
                        AND cp.Pac_Id = n.Pac_Id AND cp.Cpa_Publicado = 1)
          AND NOT EXISTS (SELECT 1 FROM @nota z WHERE z.Alu_Id = n.Alu_Id AND z.Mat_Id = n.Mat_Id)
        GROUP BY n.Alu_Id, n.Mat_Id;
    END

    DECLARE @lin TABLE
    (
        Alu_Id int NOT NULL, Rqg_Id int NOT NULL, Pgr_Id int NOT NULL,
        Estado varchar(12) NOT NULL, Cumplido bit NOT NULL, Cond bit NOT NULL,
        Valor decimal(9,2) NULL, Meta decimal(9,2) NULL, Detalle nvarchar(80) NULL, Motivo nvarchar(500) NULL,
        PRIMARY KEY (Alu_Id, Pgr_Id, Rqg_Id)
    );
    INSERT @lin (Alu_Id, Rqg_Id, Pgr_Id, Estado, Cumplido, Cond, Valor, Meta, Detalle, Motivo)
    SELECT n.Alu_Id, r.Rqg_Id, r.Pgr_Id, e.Estado, c.Cumplido,
           CASE WHEN r.EsNegado = 1 THEN 1 - c.Cumplido ELSE c.Cumplido END,
           CASE r.Tipo WHEN 'materia' THEN CAST(nt.Nota AS decimal(9,2))
                       WHEN 'horas'   THEN CAST(ISNULL(hr.Horas, 0) AS decimal(9,2)) END,
           CASE r.Tipo WHEN 'materia' THEN CASE WHEN r.NotaMinima IS NULL AND nt.Aprobado IS NOT NULL THEN NULL
                                                ELSE ISNULL(r.NotaMinima, @NotaMinima) END
                       WHEN 'horas'   THEN r.Horas END,
           CASE r.Tipo WHEN 'materia'   THEN nt.Fuente
                       WHEN 'documento' THEN CASE WHEN dc.Si = 1
                                                  THEN N'Entregado' + ISNULL(N' el ' + CONVERT(nvarchar(10), dc.Fecha, 103), N'')
                                                  ELSE N'No consta en el expediente' END
                       WHEN 'manual'    THEN CASE WHEN cm.Cmg_Id IS NOT NULL
                                                  THEN N'Marcado el ' + CONVERT(nvarchar(10), cm.Cmg_Fecha, 103) END END,
           ex.Exg_Motivo
    FROM @nodo n
    INNER JOIN @rq r ON r.Pgr_Id = n.Pgr_Id
    LEFT JOIN @nota nt ON r.Tipo = 'materia' AND nt.Alu_Id = n.Alu_Id AND nt.Mat_Id = r.Mat_Id
    OUTER APPLY (SELECT SUM(h.Hrg_Horas) AS Horas FROM app.tbHorasGraduacion h
                 WHERE r.Tipo = 'horas' AND h.Alu_Id = n.Alu_Id AND h.Chg_Id = r.Chg_Id AND h.Hrg_EsEliminado = 0) hr
    OUTER APPLY (SELECT TOP (1) 1 AS Si, d.Doa_FechaEntrega AS Fecha FROM app.tbDocumentosAlumno d
                 WHERE r.Tipo = 'documento' AND d.Alu_Id = n.Alu_Id AND d.TDoc_Id = r.TDoc_Id
                   AND d.Doa_EsEliminado = 0 AND d.Doa_EsEntregado = 1
                 ORDER BY d.Doa_FechaEntrega DESC) dc
    OUTER APPLY (SELECT TOP (1) x.Cmg_Id, x.Cmg_Fecha FROM app.tbCumplimientosGraduacion x
                 WHERE r.Tipo = 'manual' AND x.Rqg_Id = r.Rqg_Id AND x.Alu_Id = n.Alu_Id AND x.Cmg_EsEliminado = 0) cm
    OUTER APPLY (SELECT TOP (1) x.Exg_Motivo FROM app.tbExencionesGraduacion x
                 WHERE x.Rqg_Id = r.Rqg_Id AND x.Alu_Id = n.Alu_Id AND x.Exg_EsEliminado = 0) ex
    CROSS APPLY (SELECT CASE
        WHEN ex.Exg_Motivo IS NOT NULL THEN 'exento'
        WHEN r.Tipo = 'materia' THEN
            CASE WHEN nt.Nota IS NULL THEN 'sin_nota'
                 WHEN r.NotaMinima IS NULL AND nt.Aprobado IS NOT NULL
                      THEN CASE WHEN nt.Aprobado = 1 THEN 'cumple' ELSE 'no_cumple' END
                 WHEN nt.Nota >= ISNULL(r.NotaMinima, @NotaMinima) THEN 'cumple'
                 ELSE 'no_cumple' END
        WHEN r.Tipo = 'horas' THEN CASE WHEN ISNULL(hr.Horas, 0) >= r.Horas THEN 'cumple' ELSE 'pendiente' END
        WHEN r.Tipo = 'documento' THEN CASE WHEN dc.Si = 1 THEN 'cumple' ELSE 'pendiente' END
        ELSE CASE WHEN cm.Cmg_Id IS NOT NULL THEN 'cumple' ELSE 'pendiente' END
    END AS Estado) e
    CROSS APPLY (SELECT CAST(CASE WHEN e.Estado IN ('cumple', 'exento') THEN 1 ELSE 0 END AS bit) AS Cumplido) c;

    -- De abajo hacia arriba: cada etapa con su regla, sus requisitos obligatorios y sus etapas hijas.
    DECLARE @Nivel int = (SELECT MAX(Nivel) FROM @nodo);
    WHILE @Nivel >= 0
    BEGIN
        UPDATE n
        SET Ganados  = ISNULL(rq.Ganados, 0) + ISNULL(ch.Ganados, 0),
            Logrados = ISNULL(rq.Logrados, 0) + ISNULL(ch.Logrados, 0),
            Total    = ISNULL(rq.Total, 0) + ISNULL(ch.Total, 0),
            Items    = ISNULL(rq.Items, 0) + ISNULL(ch.Total, 0)
        FROM @nodo n
        OUTER APPLY (SELECT SUM(CASE WHEN l.Cumplido = 1 THEN r.Creditos ELSE 0 END) AS Ganados,
                            SUM(CASE WHEN r.EsObligatorio = 1 AND l.Cond = 1 THEN 1 ELSE 0 END) AS Logrados,
                            SUM(CASE WHEN r.EsObligatorio = 1 THEN 1 ELSE 0 END) AS Total,
                            COUNT(*) AS Items
                     FROM @lin l INNER JOIN @rq r ON r.Rqg_Id = l.Rqg_Id
                     WHERE l.Alu_Id = n.Alu_Id AND l.Pgr_Id = n.Pgr_Id) rq
        OUTER APPLY (SELECT SUM(c.Ganados) AS Ganados,
                            SUM(CASE WHEN c.Cond = 1 THEN 1 ELSE 0 END) AS Logrados,
                            COUNT(*) AS Total
                     FROM @nodo c WHERE c.Alu_Id = n.Alu_Id AND c.PadreId = n.Pgr_Id) ch
        WHERE n.Nivel = @Nivel;

        UPDATE n
        SET Completo = CASE
                WHEN n.Items = 0 THEN 0
                WHEN (p.UsaCreditos = 1 OR p.Operador = 'al_menos_creditos') AND p.CredReq IS NOT NULL AND n.Ganados < p.CredReq THEN 0
                WHEN p.Operador = 'al_menos_creditos' THEN CASE WHEN n.Ganados >= ISNULL(p.CredReq, 1) THEN 1 ELSE 0 END
                WHEN n.Total = 0 THEN 1
                WHEN p.Operador = 'alguno'   THEN CASE WHEN n.Logrados >= 1 THEN 1 ELSE 0 END
                WHEN p.Operador = 'al_menos' THEN CASE WHEN n.Logrados >= ISNULL(p.Cantidad, 1) THEN 1 ELSE 0 END
                ELSE CASE WHEN n.Logrados = n.Total THEN 1 ELSE 0 END END
        FROM @nodo n
        INNER JOIN @plan p ON p.Pgr_Id = n.Pgr_Id
        WHERE n.Nivel = @Nivel;

        UPDATE n
        SET Cond = CASE WHEN n.Nivel > 0 AND p.EsNegado = 1 THEN 1 - n.Completo ELSE n.Completo END
        FROM @nodo n
        INNER JOIN @plan p ON p.Pgr_Id = n.Pgr_Id
        WHERE n.Nivel = @Nivel;

        SET @Nivel -= 1;
    END

    -- De arriba hacia abajo: "lo que falta" se detalla dentro de los planes y etapas incompletos que
    -- piden todo; una etapa "al menos" se resume en una línea.
    UPDATE @nodo SET Expandido = 1 WHERE Nivel = 0;
    DECLARE @Max int = ISNULL((SELECT MAX(Nivel) FROM @nodo), 0);
    SET @Nivel = 1;
    WHILE @Nivel <= @Max
    BEGIN
        UPDATE c
        SET Expandido = CASE WHEN f.Expandido = 1 AND pp.Operador = 'todos' AND f.Completo = 0 THEN 1 ELSE 0 END
        FROM @nodo c
        INNER JOIN @nodo f ON f.Alu_Id = c.Alu_Id AND f.Pgr_Id = c.PadreId
        INNER JOIN @plan pp ON pp.Pgr_Id = f.Pgr_Id
        WHERE c.Nivel = @Nivel;
        SET @Nivel += 1;
    END

    -- Planes y etapas.
    INSERT @r (Alu_Id, Linea, Id, PadreId, RaizId, Nivel, Orden, Nombre, Descripcion, Operador, Cantidad, CreditosRequeridos,
               EsNegado, EsObligatorio, Tipo, RefId, Creditos, Estado, Cumple, Valor, Meta, Detalle, Logrados, Total,
               CreditosGanados, Motivo, Faltante)
    SELECT n.Alu_Id, CASE WHEN n.Nivel = 0 THEN 'plan' ELSE 'etapa' END, n.Pgr_Id, n.PadreId, p.RaizId, n.Nivel, p.Orden,
           p.Nombre, p.Descripcion, p.Operador, p.Cantidad, p.CredReq, p.EsNegado, 1, NULL, NULL, NULL,
           CASE WHEN n.Completo = 1 THEN 'completo' ELSE 'incompleto' END, ISNULL(n.Completo, 0), NULL, NULL, NULL,
           n.Logrados, n.Total, n.Ganados, NULL,
           CASE
               WHEN n.Expandido = 0 OR n.Cond = 1 THEN NULL
               WHEN n.Items = 0 THEN p.Nombre + N': todavía no tiene requisitos'
               WHEN n.Nivel > 0 AND p.EsNegado = 1 THEN p.Nombre + N': no debe cumplirse'
               WHEN p.Operador = 'alguno' THEN p.Nombre + N': cumplir al menos uno'
               WHEN p.Operador = 'al_menos' THEN CONCAT(p.Nombre, N': ', n.Logrados, N' de ', p.Cantidad)
               WHEN p.Operador = 'al_menos_creditos' OR (p.UsaCreditos = 1 AND p.CredReq IS NOT NULL AND n.Ganados < p.CredReq)
                    THEN CONCAT(p.Nombre, N': ', n.Ganados, N' de ', ISNULL(p.CredReq, 1), N' créditos')
           END
    FROM @nodo n
    INNER JOIN @plan p ON p.Pgr_Id = n.Pgr_Id;

    -- Requisitos.
    INSERT @r (Alu_Id, Linea, Id, PadreId, RaizId, Nivel, Orden, Nombre, Descripcion, Operador, Cantidad, CreditosRequeridos,
               EsNegado, EsObligatorio, Tipo, RefId, Creditos, Estado, Cumple, Valor, Meta, Detalle, Logrados, Total,
               CreditosGanados, Motivo, Faltante)
    SELECT l.Alu_Id, 'requisito', r.Rqg_Id, r.Pgr_Id, p.RaizId, p.Nivel + 1, r.Rqg_Id, r.Descripcion, NULL, NULL, NULL, NULL,
           r.EsNegado, r.EsObligatorio, r.Tipo,
           CASE r.Tipo WHEN 'materia' THEN r.Mat_Id WHEN 'horas' THEN r.Chg_Id WHEN 'documento' THEN r.TDoc_Id END,
           r.Creditos, l.Estado, l.Cond, l.Valor, l.Meta, l.Detalle, NULL, NULL, NULL, l.Motivo,
           CASE
               WHEN n.Expandido = 1 AND p.Operador = 'todos' AND n.Completo = 0 AND r.EsObligatorio = 1 AND l.Cond = 0 THEN
                   CASE WHEN r.EsNegado = 1 THEN r.Descripcion + N' (no debe cumplirse)'
                        WHEN r.Tipo = 'materia' THEN r.Descripcion + CASE WHEN l.Estado = 'sin_nota' THEN N' (sin nota publicada)'
                                                                         ELSE N' (nota ' + app.FN_Graduacion_Numero(l.Valor) + N')' END
                        WHEN r.Tipo = 'horas' THEN r.Descripcion + N' (' + app.FN_Graduacion_Numero(ISNULL(l.Valor, 0)) + N' de '
                                                   + app.FN_Graduacion_Numero(r.Horas) + N' h)'
                        ELSE r.Descripcion END
           END
    FROM @lin l
    INNER JOIN @rq r ON r.Rqg_Id = l.Rqg_Id
    INNER JOIN @plan p ON p.Pgr_Id = l.Pgr_Id
    INNER JOIN @nodo n ON n.Alu_Id = l.Alu_Id AND n.Pgr_Id = l.Pgr_Id;

    -- Una fila por alumno, con o sin plan.
    INSERT @r (Alu_Id, Linea, Id, PadreId, RaizId, Nivel, Orden, Nombre, EsNegado, EsObligatorio, Estado, Cumple, Logrados, Total, Faltante)
    SELECT u.Alu_Id, 'alumno', u.Alu_Id, NULL, NULL, -1, 0, N'', 0, 1,
           CASE WHEN pl.Planes = 0 THEN 'sin_plan' WHEN pl.Completos = pl.Planes THEN 'completo' ELSE 'incompleto' END,
           CASE WHEN pl.Completos = pl.Planes THEN 1 ELSE 0 END,
           pl.Completos, pl.Planes,
           (SELECT STRING_AGG(x.Faltante, N'; ') WITHIN GROUP (ORDER BY x.RaizId, x.Nivel, x.Orden)
            FROM @r x WHERE x.Alu_Id = u.Alu_Id AND x.Faltante IS NOT NULL)
    FROM @alu u
    CROSS APPLY (SELECT COUNT(*) AS Planes, ISNULL(SUM(CASE WHEN n.Completo = 1 THEN 1 ELSE 0 END), 0) AS Completos
                 FROM @nodo n WHERE n.Alu_Id = u.Alu_Id AND n.Nivel = 0) pl;

    RETURN;
END
GO

/* ───────────────────────────── Lecturas ───────────────────────────── */
-- Planes (sin etapas) con cuántos requisitos y etapas tienen, y cuántos candidatos lo cumplen hoy.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Planes
AS
BEGIN
    SET NOCOUNT ON;
    WITH arbol AS
    (
        SELECT p.Pgr_Id AS RaizId, p.Pgr_Id FROM app.tbPlanesGraduacion p WHERE p.Pgr_PadreId IS NULL AND p.Pgr_EsEliminado = 0
        UNION ALL
        SELECT a.RaizId, h.Pgr_Id FROM app.tbPlanesGraduacion h INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId WHERE h.Pgr_EsEliminado = 0
    )
    SELECT p.Pgr_Id, p.Pgr_PadreId, p.Cur_Id,
           ISNULL(LTRIM(RTRIM(REPLACE(REPLACE(c.Cur_Nombre, CHAR(13), N''), CHAR(10), N''))), N'Todas las carreras') AS Cur_Nombre,
           p.Pgr_Nombre, p.Pgr_Descripcion, p.Pgr_Operador, p.Pgr_Cantidad, p.Pgr_UsaCreditos, p.Pgr_CreditosRequeridos,
           p.Pgr_EsNegado, p.Pgr_Orden, p.Pgr_EsActivo, 0 AS Nivel,
           (SELECT COUNT(*) FROM arbol a INNER JOIN app.tbRequisitosGraduacion r ON r.Pgr_Id = a.Pgr_Id AND r.Rqg_EsEliminado = 0
            WHERE a.RaizId = p.Pgr_Id) AS Requisitos,
           (SELECT COUNT(*) FROM arbol a WHERE a.RaizId = p.Pgr_Id AND a.Pgr_Id <> p.Pgr_Id) AS Etapas,
           ev.Candidatos, ev.Cumplen,
           p.Pgr_FechaModifica, p.Pgr_FechaRegistra
    FROM app.tbPlanesGraduacion p
    LEFT JOIN app.tbCursos c ON c.Cur_Id = p.Cur_Id
    CROSS APPLY (SELECT COUNT(*) AS Candidatos, ISNULL(SUM(CASE WHEN e.Cumple = 1 THEN 1 ELSE 0 END), 0) AS Cumplen
                 FROM app.FN_Graduacion_Evaluar(NULL, NULL, NULL, NULL, 1, p.Pgr_Id) e
                 WHERE e.Linea = 'plan') ev
    WHERE p.Pgr_PadreId IS NULL AND p.Pgr_EsEliminado = 0
    ORDER BY p.Pgr_EsActivo DESC, p.Pgr_Nombre;
END
GO

-- Un plan con todas sus etapas (también las inactivas), en orden de árbol.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_PlanNodos
    @Pgr_Id int
AS
BEGIN
    SET NOCOUNT ON;
    WITH arbol AS
    (
        SELECT p.Pgr_Id, 0 AS Nivel, CAST(RIGHT(CONCAT('00000', p.Pgr_Orden), 5) + RIGHT(CONCAT('0000000000', p.Pgr_Id), 10) AS varchar(900)) AS Ruta
        FROM app.tbPlanesGraduacion p WHERE p.Pgr_Id = @Pgr_Id AND p.Pgr_PadreId IS NULL AND p.Pgr_EsEliminado = 0
        UNION ALL
        SELECT h.Pgr_Id, a.Nivel + 1, CAST(a.Ruta + RIGHT(CONCAT('00000', h.Pgr_Orden), 5) + RIGHT(CONCAT('0000000000', h.Pgr_Id), 10) AS varchar(900))
        FROM app.tbPlanesGraduacion h INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId WHERE h.Pgr_EsEliminado = 0
    )
    SELECT p.Pgr_Id, p.Pgr_PadreId, p.Cur_Id,
           ISNULL(LTRIM(RTRIM(REPLACE(REPLACE(c.Cur_Nombre, CHAR(13), N''), CHAR(10), N''))), N'Todas las carreras') AS Cur_Nombre,
           p.Pgr_Nombre, p.Pgr_Descripcion, p.Pgr_Operador, p.Pgr_Cantidad, p.Pgr_UsaCreditos, p.Pgr_CreditosRequeridos,
           p.Pgr_EsNegado, p.Pgr_Orden, p.Pgr_EsActivo, a.Nivel,
           (SELECT COUNT(*) FROM app.tbRequisitosGraduacion r WHERE r.Pgr_Id = p.Pgr_Id AND r.Rqg_EsEliminado = 0) AS Requisitos,
           (SELECT COUNT(*) FROM app.tbPlanesGraduacion h WHERE h.Pgr_PadreId = p.Pgr_Id AND h.Pgr_EsEliminado = 0 AND h.Pgr_EsActivo = 1) AS Etapas,
           CAST(NULL AS int) AS Candidatos, CAST(NULL AS int) AS Cumplen,
           p.Pgr_FechaModifica, p.Pgr_FechaRegistra
    FROM arbol a
    INNER JOIN app.tbPlanesGraduacion p ON p.Pgr_Id = a.Pgr_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = p.Cur_Id
    ORDER BY a.Ruta;
END
GO

-- Requisitos de un plan y de todas sus etapas.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_PlanRequisitos
    @Pgr_Id int
AS
BEGIN
    SET NOCOUNT ON;
    WITH arbol AS
    (
        SELECT p.Pgr_Id FROM app.tbPlanesGraduacion p WHERE p.Pgr_Id = @Pgr_Id AND p.Pgr_EsEliminado = 0
        UNION ALL
        SELECT h.Pgr_Id FROM app.tbPlanesGraduacion h INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId WHERE h.Pgr_EsEliminado = 0
    )
    SELECT r.Rqg_Id, r.Pgr_Id, r.Rqg_Tipo, r.Rqg_Descripcion, r.Mat_Id, m.Mat_Nombre, r.Rqg_NotaMinima,
           r.Chg_Id, ch.Chg_Nombre, r.Rqg_HorasRequeridas, r.TDoc_Id, td.TDoc_Descripcion,
           r.Rqg_Creditos, r.Rqg_EsObligatorio, r.Rqg_EsNegado,
           (SELECT COUNT(*) FROM app.tbExencionesGraduacion x WHERE x.Rqg_Id = r.Rqg_Id AND x.Exg_EsEliminado = 0) AS Exenciones
    FROM app.tbRequisitosGraduacion r
    INNER JOIN arbol a ON a.Pgr_Id = r.Pgr_Id
    LEFT JOIN app.tbMaterias m ON m.Mat_Id = r.Mat_Id
    LEFT JOIN app.tbConceptosHorasGraduacion ch ON ch.Chg_Id = r.Chg_Id
    LEFT JOIN app.tbTiposDocumento td ON td.TDoc_Id = r.TDoc_Id
    WHERE r.Rqg_EsEliminado = 0
    ORDER BY r.Pgr_Id, r.Rqg_Id;
END
GO

-- Tipos de horas (TES, práctica…) con su uso.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Conceptos
AS
BEGIN
    SET NOCOUNT ON;
    SELECT c.Chg_Id, c.Chg_Nombre, c.Chg_EsActivo,
           (SELECT COUNT(*) FROM app.tbRequisitosGraduacion r WHERE r.Chg_Id = c.Chg_Id AND r.Rqg_EsEliminado = 0) AS Requisitos,
           (SELECT COUNT(DISTINCT h.Alu_Id) FROM app.tbHorasGraduacion h WHERE h.Chg_Id = c.Chg_Id AND h.Hrg_EsEliminado = 0) AS Alumnos
    FROM app.tbConceptosHorasGraduacion c
    WHERE c.Chg_EsEliminado = 0
    ORDER BY c.Chg_EsActivo DESC, c.Chg_Nombre;
END
GO

-- Opciones de las listas: carreras (que gradúan), grados y secciones de una carrera (en cascada),
-- materias (de la carrera si se indica), documentos del expediente y tipos de horas activos.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Opciones
    @Tipo   varchar(12),
    @Cur_Id int = NULL,
    @Cun_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Tipo = 'carreras'
        SELECT c.Cur_Id AS Id, LTRIM(RTRIM(REPLACE(REPLACE(c.Cur_Nombre, CHAR(13), N''), CHAR(10), N''))) AS Texto
        FROM app.tbCursos c
        WHERE c.Cur_EsEliminado = 0 AND app.FN_Graduacion_CarreraGradua(c.Cur_Id) = 1
        ORDER BY Texto;
    ELSE IF @Tipo = 'grados'
        SELECT cn.Cun_Id AS Id, cn.Cun_Descripcion AS Texto
        FROM app.tbCursosNiveles cn
        WHERE cn.Cun_EsEliminado = 0
          AND EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Cur_Id = @Cur_Id AND a.Cun_Id = cn.Cun_Id AND a.Est_Id = 1)
        ORDER BY cn.Cun_Orden;
    ELSE IF @Tipo = 'secciones'
        SELECT s.Sec_Id AS Id, s.Sec_Descripcion AS Texto
        FROM app.tbSecciones s
        WHERE EXISTS (SELECT 1 FROM app.tbAlumnos a WHERE a.Cur_Id = @Cur_Id AND a.Cun_Id = @Cun_Id AND a.Sec_Id = s.Sec_Id AND a.Est_Id = 1)
        ORDER BY s.Sec_Descripcion;
    ELSE IF @Tipo = 'materias'
        SELECT m.Mat_Id AS Id, m.Mat_Nombre AS Texto
        FROM app.tbMaterias m
        WHERE m.Mat_EsEliminado = 0
          AND (@Cur_Id IS NULL OR EXISTS (SELECT 1 FROM app.tbCursos_tbMaterias x WHERE x.Cur_Id = @Cur_Id AND x.Mat_Id = m.Mat_Id))
        ORDER BY m.Mat_Nombre;
    ELSE IF @Tipo = 'documentos'
        SELECT t.TDoc_Id AS Id, t.TDoc_Descripcion AS Texto
        FROM app.tbTiposDocumento t
        WHERE t.TDoc_EsEliminado = 0 AND t.TDoc_EsActivo = 1
        ORDER BY t.TDoc_Descripcion;
    ELSE IF @Tipo = 'conceptos'
        SELECT c.Chg_Id AS Id, c.Chg_Nombre AS Texto
        FROM app.tbConceptosHorasGraduacion c
        WHERE c.Chg_EsEliminado = 0 AND c.Chg_EsActivo = 1
        ORDER BY c.Chg_Nombre;
    ELSE
        SELECT CAST(NULL AS int) AS Id, CAST(NULL AS nvarchar(200)) AS Texto WHERE 1 = 0;
END
GO

-- A quién le falta qué: una fila por alumno (activo) de una carrera que gradúa.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Avance
    @Cur_Id         int = NULL,
    @Cun_Id         int = NULL,
    @Sec_Id         int = NULL,
    @SoloCandidatos bit = 1,
    @Alu_Id         int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @e TABLE (Alu_Id int NOT NULL, Linea varchar(10) NOT NULL, Estado varchar(12) NOT NULL, Cumple bit NOT NULL,
                      EsObligatorio bit NOT NULL, Logrados int NULL, Total int NULL, Faltante nvarchar(max) NULL);
    INSERT @e
    SELECT Alu_Id, Linea, Estado, Cumple, EsObligatorio, Logrados, Total, Faltante
    FROM app.FN_Graduacion_Evaluar(@Alu_Id, @Cur_Id, @Cun_Id, @Sec_Id, CASE WHEN @Alu_Id IS NULL THEN @SoloCandidatos ELSE 0 END, NULL);

    SELECT a.Alu_Id, app.FN_Portal_NombrePersona(a.Per_Id) AS Alumno, p.Per_Identidad,
           a.Cur_Id, LTRIM(RTRIM(REPLACE(REPLACE(c.Cur_Nombre, CHAR(13), N''), CHAR(10), N''))) AS Carrera,
           a.Cun_Id, cn.Cun_Descripcion AS Grado, a.Sec_Id, s.Sec_Descripcion AS Seccion,
           a.Est_Id, es.Est_Descripcion,
           CAST(CASE WHEN a.Est_Id = 1 AND app.FN_CierreAnio_EsUltimoGrado(a.Cun_Id, a.Cur_Id) = 1 THEN 1 ELSE 0 END AS bit) AS EsCandidato,
           CAST(CASE WHEN al.Alu_Id IS NULL THEN 0 ELSE 1 END AS bit) AS CarreraGradua,
           ISNULL(al.Estado, 'no_aplica') AS Estado,
           ISNULL(al.Total, 0) AS Planes,
           ISNULL(al.Logrados, 0) AS PlanesCompletos,
           (SELECT COUNT(*) FROM @e x WHERE x.Alu_Id = a.Alu_Id AND x.Linea = 'requisito' AND x.EsObligatorio = 1) AS Requisitos,
           (SELECT COUNT(*) FROM @e x WHERE x.Alu_Id = a.Alu_Id AND x.Linea = 'requisito' AND x.EsObligatorio = 1 AND x.Cumple = 1) AS Cumplidos,
           (SELECT COUNT(*) FROM @e x WHERE x.Alu_Id = a.Alu_Id AND x.Linea = 'requisito' AND x.Estado = 'exento') AS Exenciones,
           al.Faltante AS Faltantes
    FROM app.tbAlumnos a
    LEFT JOIN @e al ON al.Alu_Id = a.Alu_Id AND al.Linea = 'alumno'
    LEFT JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbCursos c ON c.Cur_Id = a.Cur_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = a.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = a.Sec_Id
    LEFT JOIN app.tbEstados es ON es.Est_Id = a.Est_Id
    WHERE (@Alu_Id IS NOT NULL AND a.Alu_Id = @Alu_Id)
       OR (@Alu_Id IS NULL AND al.Alu_Id IS NOT NULL)
    ORDER BY Carrera, cn.Cun_Orden, Seccion, Alumno;
END
GO

-- Avance de un alumno: planes, etapas y requisitos con su estado.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_AvanceAlumno
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.*
    FROM app.FN_Graduacion_Evaluar(@Alu_Id, NULL, NULL, NULL, 0, NULL) e
    WHERE e.Linea <> 'alumno'
    ORDER BY e.RaizId, e.Nivel, e.Orden;
END
GO

-- Horas registradas de un alumno.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Horas
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.Hrg_Id, h.Alu_Id, h.Chg_Id, c.Chg_Nombre, h.Hrg_Fecha, h.Hrg_Horas, h.Hrg_Detalle,
           u.Usu_Name AS Usuario, h.Hrg_FechaRegistra
    FROM app.tbHorasGraduacion h
    INNER JOIN app.tbConceptosHorasGraduacion c ON c.Chg_Id = h.Chg_Id
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = h.Hrg_UsuarioRegistra
    WHERE h.Alu_Id = @Alu_Id AND h.Hrg_EsEliminado = 0
    ORDER BY h.Hrg_Fecha DESC, h.Hrg_Id DESC;
END
GO

-- Historial de un plan o de un alumno (los 100 cambios más recientes).
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Historial
    @Pgr_Id int = NULL,
    @Alu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT TOP (100) h.Pgh_Id, h.Pgr_Id, pl.Pgr_Nombre, h.Alu_Id,
           CASE WHEN h.Alu_Id IS NULL THEN NULL ELSE app.FN_Portal_NombrePersona(a.Per_Id) END AS Alumno,
           h.Pgh_Accion, h.Pgh_Detalle, u.Usu_Name AS Usuario, h.Pgh_Fecha
    FROM app.tbPlanesGraduacionHistorial h
    LEFT JOIN app.tbPlanesGraduacion pl ON pl.Pgr_Id = h.Pgr_Id
    LEFT JOIN app.tbAlumnos a ON a.Alu_Id = h.Alu_Id
    LEFT JOIN seguridad.tbUsuarios u ON u.Usu_Id = h.Usu_Id
    WHERE (@Pgr_Id IS NOT NULL OR @Alu_Id IS NOT NULL)
      AND (@Pgr_Id IS NULL OR h.Pgr_Id = @Pgr_Id)
      AND (@Alu_Id IS NULL OR h.Alu_Id = @Alu_Id)
    ORDER BY h.Pgh_Fecha DESC, h.Pgh_Id DESC;
END
GO

-- Portal: avance del hijo (solo si el alumno está ligado al encargado del usuario).
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Portal
    @Usuario int,
    @Alu_Id  int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.*
    FROM app.FN_Graduacion_Evaluar(@Alu_Id, NULL, NULL, NULL, 0, NULL) e
    WHERE app.FN_Portal_PuedeVer(@Usuario, @Alu_Id) = 1
      AND e.Linea <> 'alumno'
    ORDER BY e.RaizId, e.Nivel, e.Orden;
END
GO

/* ───────────────────────────── Escrituras ─────────────────────────────
   Todas responden una fila (Id, Mensaje). Las de planes, requisitos, tipos de horas y exenciones piden
   @PuedeEditar ("Editar planes de graduación"); las de horas y requisitos manuales, @PuedeAvance
   ("Avance de graduación"). La API pone el usuario y los permisos con el usuario firmado. */

-- Valida que el alumno exista, esté activo y su carrera gradúe; devuelve su carrera.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_ValidarAlumno
    @Alu_Id int,
    @Cur_Id int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Est int;
    SELECT @Cur_Id = Cur_Id, @Est = Est_Id FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id;
    IF @Est IS NULL THROW 50096, N'El alumno no existe.', 1;
    IF @Est <> 1 THROW 50096, N'Solo se registra el avance de alumnos activos.', 1;
    IF app.FN_Graduacion_CarreraGradua(@Cur_Id) = 0 THROW 50096, N'La carrera del alumno no termina en un grado de graduación.', 1;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Graduacion_GuardarPlan
    @Pgr_Id             int = 0,
    @PadreId            int = NULL,
    @Cur_Id             int = NULL,
    @Nombre             nvarchar(100) = NULL,
    @Descripcion        nvarchar(1000) = NULL,
    @Operador           varchar(20) = 'todos',
    @Cantidad           int = NULL,
    @UsaCreditos        bit = 0,
    @CreditosRequeridos int = NULL,
    @EsNegado           bit = 0,
    @Usuario            int = NULL,
    @PuedeEditar        bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;

    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Pgr_Id = ISNULL(@Pgr_Id, 0);
    SET @UsaCreditos = ISNULL(@UsaCreditos, 0);
    SET @EsNegado = ISNULL(@EsNegado, 0);
    IF @Nombre IS NULL THROW 50096, N'Escriba el nombre.', 1;
    IF ISNULL(@Operador, '') NOT IN ('todos', 'alguno', 'al_menos', 'al_menos_creditos')
        THROW 50096, N'Elija cómo se cuentan los requisitos.', 1;
    -- Solo se guardan los números que lee la regla elegida (settleTheRule de Skuul).
    IF @Operador = 'al_menos_creditos' SET @UsaCreditos = 1;
    IF @Operador <> 'al_menos' SET @Cantidad = NULL;
    ELSE IF @Cantidad IS NULL OR @Cantidad < 1 OR @Cantidad > 1000
        THROW 50096, N'Diga cuántos requisitos hacen falta (de 1 a 1000).', 1;
    IF @UsaCreditos = 0 SET @CreditosRequeridos = NULL;
    ELSE IF @CreditosRequeridos IS NULL OR @CreditosRequeridos < 1 OR @CreditosRequeridos > 1000
        THROW 50096, N'Un plan que cuenta créditos debe decir cuántos hacen falta (de 1 a 1000).', 1;

    BEGIN TRANSACTION;
    DECLARE @EsRaiz bit, @Raiz int, @Accion nvarchar(40);
    IF @Pgr_Id > 0
    BEGIN
        SELECT @EsRaiz = CASE WHEN Pgr_PadreId IS NULL THEN 1 ELSE 0 END
        FROM app.tbPlanesGraduacion WITH (UPDLOCK, HOLDLOCK)
        WHERE Pgr_Id = @Pgr_Id AND Pgr_EsEliminado = 0;
        IF @EsRaiz IS NULL THROW 50096, N'El plan o la etapa ya no existe.', 1;
    END
    ELSE
    BEGIN
        SET @EsRaiz = CASE WHEN @PadreId IS NULL THEN 1 ELSE 0 END;
        IF @EsRaiz = 0 AND NOT EXISTS (SELECT 1 FROM app.tbPlanesGraduacion WHERE Pgr_Id = @PadreId AND Pgr_EsEliminado = 0)
            THROW 50096, N'El plan donde va la etapa ya no existe.', 1;
    END

    IF @EsRaiz = 1
    BEGIN
        SET @EsNegado = 0;
        IF @Cur_Id IS NOT NULL AND app.FN_Graduacion_CarreraGradua(@Cur_Id) = 0
            THROW 50096, N'Esa carrera no termina en un grado de graduación.', 1;
        IF EXISTS (SELECT 1 FROM app.tbPlanesGraduacion WITH (UPDLOCK, HOLDLOCK)
                   WHERE Pgr_PadreId IS NULL AND Pgr_EsEliminado = 0 AND Pgr_Nombre = @Nombre AND Pgr_Id <> @Pgr_Id)
            THROW 50096, N'Ya hay un plan con ese nombre.', 1;
    END
    ELSE SET @Cur_Id = NULL;

    IF @Pgr_Id > 0
    BEGIN
        UPDATE app.tbPlanesGraduacion
        SET Pgr_Nombre = @Nombre, Pgr_Descripcion = @Descripcion, Pgr_Operador = @Operador, Pgr_Cantidad = @Cantidad,
            Pgr_UsaCreditos = @UsaCreditos, Pgr_CreditosRequeridos = @CreditosRequeridos, Pgr_EsNegado = @EsNegado,
            Cur_Id = CASE WHEN @EsRaiz = 1 THEN @Cur_Id ELSE NULL END,
            Pgr_UsuarioModifica = @Usuario, Pgr_FechaModifica = GETDATE()
        WHERE Pgr_Id = @Pgr_Id;
        SET @Accion = CASE WHEN @EsRaiz = 1 THEN N'Plan cambiado' ELSE N'Etapa cambiada' END;
    END
    ELSE
    BEGIN
        INSERT INTO app.tbPlanesGraduacion (Pgr_PadreId, Cur_Id, Pgr_Nombre, Pgr_Descripcion, Pgr_Operador, Pgr_Cantidad,
                                            Pgr_UsaCreditos, Pgr_CreditosRequeridos, Pgr_EsNegado, Pgr_Orden, Pgr_EsActivo,
                                            Pgr_UsuarioRegistra)
        VALUES (@PadreId, @Cur_Id, @Nombre, @Descripcion, @Operador, @Cantidad, @UsaCreditos, @CreditosRequeridos, @EsNegado,
                CASE WHEN @PadreId IS NULL THEN 0
                     ELSE ISNULL((SELECT MAX(Pgr_Orden) FROM app.tbPlanesGraduacion WHERE Pgr_PadreId = @PadreId), -1) + 1 END,
                -- Un plan nace inactivo (no cuenta hasta que tenga requisitos y se active); una etapa nace activa.
                CASE WHEN @PadreId IS NULL THEN 0 ELSE 1 END,
                @Usuario);
        SET @Pgr_Id = SCOPE_IDENTITY();
        SET @Accion = CASE WHEN @EsRaiz = 1 THEN N'Plan creado' ELSE N'Etapa agregada' END;
    END

    SET @Raiz = app.FN_Graduacion_Raiz(@Pgr_Id);
    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Raiz, @Accion, @Nombre, @Usuario);
    COMMIT TRANSACTION;

    SELECT @Pgr_Id AS Id, CASE WHEN @Accion IN (N'Plan creado') THEN N'El plan quedó creado e inactivo: agregue sus requisitos y actívelo.'
                               WHEN @Accion = N'Etapa agregada' THEN N'La etapa quedó agregada.'
                               ELSE N'Los cambios quedaron guardados.' END AS Mensaje;
END
GO

-- Activa o desactiva un plan o una etapa. Un plan solo se activa si pide algo.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_EstadoPlan
    @Pgr_Id      int,
    @Activo      bit,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;

    BEGIN TRANSACTION;
    DECLARE @EsRaiz bit, @Nombre nvarchar(100);
    SELECT @EsRaiz = CASE WHEN Pgr_PadreId IS NULL THEN 1 ELSE 0 END, @Nombre = Pgr_Nombre
    FROM app.tbPlanesGraduacion WITH (UPDLOCK, HOLDLOCK)
    WHERE Pgr_Id = @Pgr_Id AND Pgr_EsEliminado = 0;
    IF @EsRaiz IS NULL THROW 50096, N'El plan o la etapa ya no existe.', 1;

    IF @Activo = 1 AND @EsRaiz = 1
    BEGIN
        DECLARE @Requisitos int;
        WITH arbol AS
        (
            SELECT Pgr_Id FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id
            UNION ALL
            SELECT h.Pgr_Id FROM app.tbPlanesGraduacion h INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId
            WHERE h.Pgr_EsEliminado = 0 AND h.Pgr_EsActivo = 1
        )
        SELECT @Requisitos = COUNT(*) FROM app.tbRequisitosGraduacion r INNER JOIN arbol a ON a.Pgr_Id = r.Pgr_Id
        WHERE r.Rqg_EsEliminado = 0;
        IF @Requisitos = 0
            THROW 50096, N'El plan todavía no pide nada: agregue al menos un requisito antes de activarlo.', 1;
    END

    UPDATE app.tbPlanesGraduacion
    SET Pgr_EsActivo = @Activo, Pgr_UsuarioModifica = @Usuario, Pgr_FechaModifica = GETDATE()
    WHERE Pgr_Id = @Pgr_Id;

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (app.FN_Graduacion_Raiz(@Pgr_Id),
            CASE WHEN @EsRaiz = 1 THEN CASE WHEN @Activo = 1 THEN N'Plan activado' ELSE N'Plan desactivado' END
                 ELSE CASE WHEN @Activo = 1 THEN N'Etapa activada' ELSE N'Etapa desactivada' END END,
            @Nombre, @Usuario);
    COMMIT TRANSACTION;

    SELECT @Pgr_Id AS Id,
           CASE WHEN @EsRaiz = 1 AND @Activo = 1 THEN N'El plan quedó activo: ahora cuenta para graduar.'
                WHEN @EsRaiz = 1 THEN N'El plan quedó inactivo: ya no cuenta para graduar.'
                WHEN @Activo = 1 THEN N'La etapa vuelve a contar.'
                ELSE N'La etapa dejó de contar.' END AS Mensaje;
END
GO

-- Copia un plan con sus etapas y requisitos (sin avance ni exenciones); la copia nace inactiva.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_CopiarPlan
    @Pgr_Id      int,
    @Cur_Id      int = NULL,
    @Nombre      nvarchar(100) = NULL,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;
    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    IF @Nombre IS NULL THROW 50096, N'Escriba el nombre de la copia.', 1;
    IF @Cur_Id IS NOT NULL AND app.FN_Graduacion_CarreraGradua(@Cur_Id) = 0
        THROW 50096, N'Esa carrera no termina en un grado de graduación.', 1;

    BEGIN TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id AND Pgr_PadreId IS NULL AND Pgr_EsEliminado = 0)
        THROW 50096, N'El plan ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbPlanesGraduacion WITH (UPDLOCK, HOLDLOCK)
               WHERE Pgr_PadreId IS NULL AND Pgr_EsEliminado = 0 AND Pgr_Nombre = @Nombre)
        THROW 50096, N'Ya hay un plan con ese nombre.', 1;

    DECLARE @map TABLE (Viejo int PRIMARY KEY, Nuevo int NOT NULL);
    DECLARE @nuevos TABLE (Viejo int, Nuevo int);
    DECLARE @Nuevo int;

    INSERT INTO app.tbPlanesGraduacion (Pgr_PadreId, Cur_Id, Pgr_Nombre, Pgr_Descripcion, Pgr_Operador, Pgr_Cantidad,
                                        Pgr_UsaCreditos, Pgr_CreditosRequeridos, Pgr_EsNegado, Pgr_Orden, Pgr_EsActivo, Pgr_UsuarioRegistra)
    SELECT NULL, @Cur_Id, @Nombre, Pgr_Descripcion, Pgr_Operador, Pgr_Cantidad, Pgr_UsaCreditos, Pgr_CreditosRequeridos,
           0, 0, 0, @Usuario
    FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id;
    SET @Nuevo = SCOPE_IDENTITY();
    INSERT @map VALUES (@Pgr_Id, @Nuevo);

    -- Etapas, nivel por nivel.
    WHILE 1 = 1
    BEGIN
        DELETE @nuevos;
        MERGE app.tbPlanesGraduacion AS t
        USING (SELECT h.Pgr_Id, m.Nuevo AS NuevoPadre, h.Pgr_Nombre, h.Pgr_Descripcion, h.Pgr_Operador, h.Pgr_Cantidad,
                      h.Pgr_UsaCreditos, h.Pgr_CreditosRequeridos, h.Pgr_EsNegado, h.Pgr_Orden, h.Pgr_EsActivo
               FROM app.tbPlanesGraduacion h
               INNER JOIN @map m ON m.Viejo = h.Pgr_PadreId
               WHERE h.Pgr_EsEliminado = 0 AND NOT EXISTS (SELECT 1 FROM @map x WHERE x.Viejo = h.Pgr_Id)) AS s
        ON 1 = 0
        WHEN NOT MATCHED THEN
            INSERT (Pgr_PadreId, Cur_Id, Pgr_Nombre, Pgr_Descripcion, Pgr_Operador, Pgr_Cantidad, Pgr_UsaCreditos,
                    Pgr_CreditosRequeridos, Pgr_EsNegado, Pgr_Orden, Pgr_EsActivo, Pgr_UsuarioRegistra)
            VALUES (s.NuevoPadre, NULL, s.Pgr_Nombre, s.Pgr_Descripcion, s.Pgr_Operador, s.Pgr_Cantidad, s.Pgr_UsaCreditos,
                    s.Pgr_CreditosRequeridos, s.Pgr_EsNegado, s.Pgr_Orden, s.Pgr_EsActivo, @Usuario)
        OUTPUT s.Pgr_Id, inserted.Pgr_Id INTO @nuevos (Viejo, Nuevo);
        IF NOT EXISTS (SELECT 1 FROM @nuevos) BREAK;
        INSERT @map SELECT Viejo, Nuevo FROM @nuevos;
    END

    INSERT INTO app.tbRequisitosGraduacion (Pgr_Id, Rqg_Tipo, Rqg_Descripcion, Mat_Id, Rqg_NotaMinima, Chg_Id, Rqg_HorasRequeridas,
                                            TDoc_Id, Rqg_Creditos, Rqg_EsObligatorio, Rqg_EsNegado, Rqg_UsuarioRegistra)
    SELECT m.Nuevo, r.Rqg_Tipo, r.Rqg_Descripcion, r.Mat_Id, r.Rqg_NotaMinima, r.Chg_Id, r.Rqg_HorasRequeridas,
           r.TDoc_Id, r.Rqg_Creditos, r.Rqg_EsObligatorio, r.Rqg_EsNegado, @Usuario
    FROM app.tbRequisitosGraduacion r
    INNER JOIN @map m ON m.Viejo = r.Pgr_Id
    WHERE r.Rqg_EsEliminado = 0
    ORDER BY r.Rqg_Id;

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Nuevo, N'Plan copiado', CONCAT(N'Copia de «', (SELECT Pgr_Nombre FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id), N'»'), @Usuario);
    COMMIT TRANSACTION;

    SELECT @Nuevo AS Id, N'La copia quedó creada e inactiva. Revise las materias: la otra carrera puede tener otras.' AS Mensaje;
END
GO

-- Quita un plan (solo inactivo) o una etapa, con todo lo que tiene debajo.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_EliminarPlan
    @Pgr_Id      int,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;

    BEGIN TRANSACTION;
    DECLARE @EsRaiz bit, @Activo bit, @Nombre nvarchar(100), @Raiz int;
    SELECT @EsRaiz = CASE WHEN Pgr_PadreId IS NULL THEN 1 ELSE 0 END, @Activo = Pgr_EsActivo, @Nombre = Pgr_Nombre
    FROM app.tbPlanesGraduacion WITH (UPDLOCK, HOLDLOCK)
    WHERE Pgr_Id = @Pgr_Id AND Pgr_EsEliminado = 0;
    IF @EsRaiz IS NULL THROW 50096, N'El plan o la etapa ya no existe.', 1;
    IF @EsRaiz = 1 AND @Activo = 1 THROW 50096, N'Desactive el plan antes de quitarlo.', 1;
    SET @Raiz = app.FN_Graduacion_Raiz(@Pgr_Id);

    DECLARE @arbol TABLE (Pgr_Id int PRIMARY KEY);
    WITH arbol AS
    (
        SELECT Pgr_Id FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id
        UNION ALL
        SELECT h.Pgr_Id FROM app.tbPlanesGraduacion h INNER JOIN arbol a ON a.Pgr_Id = h.Pgr_PadreId WHERE h.Pgr_EsEliminado = 0
    )
    INSERT @arbol SELECT Pgr_Id FROM arbol;

    DECLARE @Exenciones int;
    UPDATE x SET Exg_EsEliminado = 1, Exg_UsuarioModifica = @Usuario, Exg_FechaModifica = GETDATE()
    FROM app.tbExencionesGraduacion x
    INNER JOIN app.tbRequisitosGraduacion r ON r.Rqg_Id = x.Rqg_Id
    WHERE r.Pgr_Id IN (SELECT Pgr_Id FROM @arbol) AND x.Exg_EsEliminado = 0;
    SET @Exenciones = @@ROWCOUNT;

    UPDATE c SET Cmg_EsEliminado = 1, Cmg_UsuarioModifica = @Usuario, Cmg_FechaModifica = GETDATE()
    FROM app.tbCumplimientosGraduacion c
    INNER JOIN app.tbRequisitosGraduacion r ON r.Rqg_Id = c.Rqg_Id
    WHERE r.Pgr_Id IN (SELECT Pgr_Id FROM @arbol) AND c.Cmg_EsEliminado = 0;

    UPDATE app.tbRequisitosGraduacion SET Rqg_EsEliminado = 1, Rqg_UsuarioModifica = @Usuario, Rqg_FechaModifica = GETDATE()
    WHERE Pgr_Id IN (SELECT Pgr_Id FROM @arbol) AND Rqg_EsEliminado = 0;

    UPDATE app.tbPlanesGraduacion SET Pgr_EsEliminado = 1, Pgr_UsuarioModifica = @Usuario, Pgr_FechaModifica = GETDATE()
    WHERE Pgr_Id IN (SELECT Pgr_Id FROM @arbol);

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Raiz, CASE WHEN @EsRaiz = 1 THEN N'Plan quitado' ELSE N'Etapa quitada' END,
            CONCAT(@Nombre, CASE WHEN @Exenciones > 0 THEN CONCAT(N' (exenciones quitadas: ', @Exenciones, N')') ELSE N'' END), @Usuario);
    COMMIT TRANSACTION;

    SELECT @Pgr_Id AS Id, CASE WHEN @EsRaiz = 1 THEN N'El plan quedó quitado.' ELSE N'La etapa quedó quitada.' END AS Mensaje;
END
GO

-- Agrega requisitos (varias materias a la vez: uno por materia) o cambia uno.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_GuardarRequisito
    @Rqg_Id        int = 0,
    @Pgr_Id        int = NULL,
    @Tipo          varchar(12) = NULL,
    @Descripcion   nvarchar(255) = NULL,
    @Materias      varchar(max) = NULL,
    @NotaMinima    decimal(5,2) = NULL,
    @Chg_Id        int = NULL,
    @Horas         decimal(7,2) = NULL,
    @TDoc_Id       int = NULL,
    @Creditos      int = 1,
    @EsObligatorio bit = 1,
    @EsNegado      bit = 0,
    @Usuario       int = NULL,
    @PuedeEditar   bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;
    SET @Descripcion = NULLIF(LTRIM(RTRIM(@Descripcion)), N'');
    SET @Creditos = ISNULL(@Creditos, 1);
    SET @EsObligatorio = ISNULL(@EsObligatorio, 1);
    SET @EsNegado = ISNULL(@EsNegado, 0);
    IF @Creditos < 0 OR @Creditos > 100 THROW 50096, N'Los créditos van de 0 a 100.', 1;
    IF @NotaMinima IS NOT NULL AND (@NotaMinima < 0 OR @NotaMinima > 100) THROW 50096, N'La nota mínima va de 0 a 100.', 1;

    BEGIN TRANSACTION;
    DECLARE @Cuantos int = 0, @Detalle nvarchar(500);

    IF ISNULL(@Rqg_Id, 0) > 0
    BEGIN
        SELECT @Tipo = Rqg_Tipo, @Pgr_Id = Pgr_Id FROM app.tbRequisitosGraduacion WITH (UPDLOCK, HOLDLOCK)
        WHERE Rqg_Id = @Rqg_Id AND Rqg_EsEliminado = 0;
        IF @Pgr_Id IS NULL THROW 50096, N'El requisito ya no existe.', 1;
        IF @Descripcion IS NULL THROW 50096, N'Escriba qué pide el requisito.', 1;
        IF @Tipo = 'horas' AND (@Horas IS NULL OR @Horas <= 0 OR @Horas > 5000)
            THROW 50096, N'Diga cuántas horas pide (más de 0 y hasta 5000).', 1;
        UPDATE app.tbRequisitosGraduacion
        SET Rqg_Descripcion = @Descripcion,
            Rqg_NotaMinima = CASE WHEN @Tipo = 'materia' THEN @NotaMinima END,
            Rqg_HorasRequeridas = CASE WHEN @Tipo = 'horas' THEN @Horas END,
            Rqg_Creditos = @Creditos, Rqg_EsObligatorio = @EsObligatorio, Rqg_EsNegado = @EsNegado,
            Rqg_UsuarioModifica = @Usuario, Rqg_FechaModifica = GETDATE()
        WHERE Rqg_Id = @Rqg_Id;
        SET @Cuantos = 1;
        SET @Detalle = @Descripcion;
    END
    ELSE
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Pgr_Id AND Pgr_EsEliminado = 0)
            THROW 50096, N'El plan o la etapa ya no existe.', 1;
        IF ISNULL(@Tipo, '') NOT IN ('materia', 'horas', 'documento', 'manual')
            THROW 50096, N'Elija el tipo de requisito.', 1;

        IF @Tipo = 'materia'
        BEGIN
            DECLARE @mat TABLE (Mat_Id int PRIMARY KEY, Mat_Nombre nvarchar(200));
            INSERT @mat
            SELECT DISTINCT m.Mat_Id, m.Mat_Nombre
            FROM STRING_SPLIT(ISNULL(@Materias, ''), ',') s
            INNER JOIN app.tbMaterias m ON m.Mat_Id = TRY_CAST(LTRIM(RTRIM(s.value)) AS int) AND m.Mat_EsEliminado = 0;
            IF NOT EXISTS (SELECT 1 FROM @mat) THROW 50096, N'Elija al menos una materia.', 1;
            INSERT INTO app.tbRequisitosGraduacion (Pgr_Id, Rqg_Tipo, Rqg_Descripcion, Mat_Id, Rqg_NotaMinima, Rqg_Creditos,
                                                    Rqg_EsObligatorio, Rqg_EsNegado, Rqg_UsuarioRegistra)
            SELECT @Pgr_Id, 'materia',
                   CASE WHEN @Descripcion IS NOT NULL AND (SELECT COUNT(*) FROM @mat) = 1 THEN @Descripcion ELSE LEFT(N'Aprobar ' + m.Mat_Nombre, 255) END,
                   m.Mat_Id, @NotaMinima, @Creditos, @EsObligatorio, @EsNegado, @Usuario
            FROM @mat m
            WHERE NOT EXISTS (SELECT 1 FROM app.tbRequisitosGraduacion r
                              WHERE r.Pgr_Id = @Pgr_Id AND r.Rqg_EsEliminado = 0 AND r.Rqg_Tipo = 'materia' AND r.Mat_Id = m.Mat_Id)
            ORDER BY m.Mat_Nombre;
            SET @Cuantos = @@ROWCOUNT;
            IF @Cuantos = 0 THROW 50096, N'Esas materias ya están en esta parte del plan.', 1;
            SET @Detalle = LEFT((SELECT STRING_AGG(Mat_Nombre, N', ') FROM @mat), 500);
        END
        ELSE IF @Tipo = 'horas'
        BEGIN
            DECLARE @Concepto nvarchar(100) = (SELECT Chg_Nombre FROM app.tbConceptosHorasGraduacion
                                              WHERE Chg_Id = @Chg_Id AND Chg_EsEliminado = 0 AND Chg_EsActivo = 1);
            IF @Concepto IS NULL THROW 50096, N'Elija el tipo de horas.', 1;
            IF @Horas IS NULL OR @Horas <= 0 OR @Horas > 5000 THROW 50096, N'Diga cuántas horas pide (más de 0 y hasta 5000).', 1;
            SET @Descripcion = ISNULL(@Descripcion, LEFT(CONCAT(@Concepto, N': ', app.FN_Graduacion_Numero(@Horas), N' horas'), 255));
            INSERT INTO app.tbRequisitosGraduacion (Pgr_Id, Rqg_Tipo, Rqg_Descripcion, Chg_Id, Rqg_HorasRequeridas, Rqg_Creditos,
                                                    Rqg_EsObligatorio, Rqg_EsNegado, Rqg_UsuarioRegistra)
            VALUES (@Pgr_Id, 'horas', @Descripcion, @Chg_Id, @Horas, @Creditos, @EsObligatorio, @EsNegado, @Usuario);
            SET @Cuantos = 1;
            SET @Detalle = @Descripcion;
        END
        ELSE IF @Tipo = 'documento'
        BEGIN
            DECLARE @Documento nvarchar(200) = (SELECT TDoc_Descripcion FROM app.tbTiposDocumento
                                               WHERE TDoc_Id = @TDoc_Id AND TDoc_EsEliminado = 0 AND TDoc_EsActivo = 1);
            IF @Documento IS NULL THROW 50096, N'Elija el documento.', 1;
            SET @Descripcion = ISNULL(@Descripcion, LEFT(N'Entregar ' + @Documento, 255));
            INSERT INTO app.tbRequisitosGraduacion (Pgr_Id, Rqg_Tipo, Rqg_Descripcion, TDoc_Id, Rqg_Creditos,
                                                    Rqg_EsObligatorio, Rqg_EsNegado, Rqg_UsuarioRegistra)
            VALUES (@Pgr_Id, 'documento', @Descripcion, @TDoc_Id, @Creditos, @EsObligatorio, @EsNegado, @Usuario);
            SET @Cuantos = 1;
            SET @Detalle = @Descripcion;
        END
        ELSE
        BEGIN
            IF @Descripcion IS NULL THROW 50096, N'Escriba qué pide el requisito.', 1;
            INSERT INTO app.tbRequisitosGraduacion (Pgr_Id, Rqg_Tipo, Rqg_Descripcion, Rqg_Creditos,
                                                    Rqg_EsObligatorio, Rqg_EsNegado, Rqg_UsuarioRegistra)
            VALUES (@Pgr_Id, 'manual', @Descripcion, @Creditos, @EsObligatorio, @EsNegado, @Usuario);
            SET @Cuantos = 1;
            SET @Detalle = @Descripcion;
        END
    END

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (app.FN_Graduacion_Raiz(@Pgr_Id), CASE WHEN ISNULL(@Rqg_Id, 0) > 0 THEN N'Requisito cambiado' ELSE N'Requisito agregado' END,
            @Detalle, @Usuario);
    COMMIT TRANSACTION;

    SELECT @Cuantos AS Id,
           CASE WHEN ISNULL(@Rqg_Id, 0) > 0 THEN N'El requisito quedó guardado.'
                WHEN @Cuantos = 1 THEN N'El requisito quedó agregado.'
                ELSE CONCAT(@Cuantos, N' requisitos quedaron agregados.') END AS Mensaje;
END
GO

-- Quita un requisito; quien estaba eximido o marcado en él lo pierde (como en Skuul).
CREATE OR ALTER PROCEDURE app.PR_Graduacion_QuitarRequisito
    @Rqg_Id      int,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;

    BEGIN TRANSACTION;
    DECLARE @Pgr int, @Desc nvarchar(255), @Exenciones int;
    SELECT @Pgr = Pgr_Id, @Desc = Rqg_Descripcion FROM app.tbRequisitosGraduacion WITH (UPDLOCK, HOLDLOCK)
    WHERE Rqg_Id = @Rqg_Id AND Rqg_EsEliminado = 0;
    IF @Pgr IS NULL THROW 50096, N'El requisito ya no existe.', 1;

    UPDATE app.tbExencionesGraduacion SET Exg_EsEliminado = 1, Exg_UsuarioModifica = @Usuario, Exg_FechaModifica = GETDATE()
    WHERE Rqg_Id = @Rqg_Id AND Exg_EsEliminado = 0;
    SET @Exenciones = @@ROWCOUNT;
    UPDATE app.tbCumplimientosGraduacion SET Cmg_EsEliminado = 1, Cmg_UsuarioModifica = @Usuario, Cmg_FechaModifica = GETDATE()
    WHERE Rqg_Id = @Rqg_Id AND Cmg_EsEliminado = 0;
    UPDATE app.tbRequisitosGraduacion SET Rqg_EsEliminado = 1, Rqg_UsuarioModifica = @Usuario, Rqg_FechaModifica = GETDATE()
    WHERE Rqg_Id = @Rqg_Id;

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (app.FN_Graduacion_Raiz(@Pgr), N'Requisito quitado',
            CONCAT(@Desc, CASE WHEN @Exenciones > 0 THEN CONCAT(N' (exenciones quitadas: ', @Exenciones, N')') ELSE N'' END), @Usuario);
    COMMIT TRANSACTION;

    SELECT @Rqg_Id AS Id, N'El requisito quedó quitado.' AS Mensaje;
END
GO

-- Crea o cambia un tipo de horas.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_GuardarConcepto
    @Chg_Id      int = 0,
    @Nombre      nvarchar(100) = NULL,
    @Activo      bit = 1,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para cambiar los planes de graduación.', 1;
    SET @Nombre = NULLIF(LTRIM(RTRIM(@Nombre)), N'');
    IF @Nombre IS NULL THROW 50096, N'Escriba el nombre del tipo de horas.', 1;

    BEGIN TRANSACTION;
    IF EXISTS (SELECT 1 FROM app.tbConceptosHorasGraduacion WITH (UPDLOCK, HOLDLOCK)
               WHERE Chg_EsEliminado = 0 AND Chg_Nombre = @Nombre AND Chg_Id <> ISNULL(@Chg_Id, 0))
        THROW 50096, N'Ya hay un tipo de horas con ese nombre.', 1;
    IF ISNULL(@Chg_Id, 0) > 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM app.tbConceptosHorasGraduacion WHERE Chg_Id = @Chg_Id AND Chg_EsEliminado = 0)
            THROW 50096, N'El tipo de horas ya no existe.', 1;
        UPDATE app.tbConceptosHorasGraduacion
        SET Chg_Nombre = @Nombre, Chg_EsActivo = ISNULL(@Activo, 1), Chg_UsuarioModifica = @Usuario, Chg_FechaModifica = GETDATE()
        WHERE Chg_Id = @Chg_Id;
    END
    ELSE
    BEGIN
        INSERT INTO app.tbConceptosHorasGraduacion (Chg_Nombre, Chg_EsActivo, Chg_UsuarioRegistra)
        VALUES (@Nombre, ISNULL(@Activo, 1), @Usuario);
        SET @Chg_Id = SCOPE_IDENTITY();
    END
    COMMIT TRANSACTION;
    SELECT @Chg_Id AS Id, N'El tipo de horas quedó guardado.' AS Mensaje;
END
GO

-- Registra horas de un alumno (TES, práctica…).
CREATE OR ALTER PROCEDURE app.PR_Graduacion_RegistrarHoras
    @Alu_Id      int,
    @Chg_Id      int,
    @Fecha       date = NULL,
    @Horas       decimal(7,2) = NULL,
    @Detalle     nvarchar(300) = NULL,
    @Usuario     int = NULL,
    @PuedeAvance bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeAvance, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para registrar el avance de graduación.', 1;
    DECLARE @Cur int;
    EXEC app.PR_Graduacion_ValidarAlumno @Alu_Id, @Cur OUTPUT;
    SET @Detalle = NULLIF(LTRIM(RTRIM(@Detalle)), N'');
    DECLARE @Concepto nvarchar(100) = (SELECT Chg_Nombre FROM app.tbConceptosHorasGraduacion WHERE Chg_Id = @Chg_Id AND Chg_EsEliminado = 0 AND Chg_EsActivo = 1);
    IF @Concepto IS NULL THROW 50096, N'Elija el tipo de horas.', 1;
    IF @Fecha IS NULL THROW 50096, N'Indique la fecha.', 1;
    IF @Fecha > CAST(GETDATE() AS date) THROW 50096, N'La fecha no puede ser futura.', 1;
    IF @Fecha < '2000-01-01' THROW 50096, N'Revise la fecha.', 1;
    IF @Horas IS NULL OR @Horas <= 0 OR @Horas > 500 THROW 50096, N'Las horas van de más de 0 hasta 500 por registro.', 1;
    IF @Detalle IS NULL THROW 50096, N'Escriba la actividad o el lugar.', 1;

    BEGIN TRANSACTION;
    INSERT INTO app.tbHorasGraduacion (Alu_Id, Chg_Id, Hrg_Fecha, Hrg_Horas, Hrg_Detalle, Hrg_UsuarioRegistra)
    VALUES (@Alu_Id, @Chg_Id, @Fecha, @Horas, @Detalle, @Usuario);
    DECLARE @Id int = SCOPE_IDENTITY();
    INSERT INTO app.tbPlanesGraduacionHistorial (Alu_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Alu_Id, N'Horas registradas', LEFT(CONCAT(@Concepto, N': ', app.FN_Graduacion_Numero(@Horas), N' h · ', @Detalle), 500), @Usuario);
    COMMIT TRANSACTION;
    SELECT @Id AS Id, N'Las horas quedaron registradas.' AS Mensaje;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Graduacion_QuitarHoras
    @Hrg_Id      int,
    @Usuario     int = NULL,
    @PuedeAvance bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeAvance, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para registrar el avance de graduación.', 1;
    DECLARE @Alu int, @Cur int, @Det nvarchar(500);
    SELECT @Alu = h.Alu_Id, @Det = LEFT(CONCAT(c.Chg_Nombre, N': ', app.FN_Graduacion_Numero(h.Hrg_Horas), N' h · ', h.Hrg_Detalle), 500)
    FROM app.tbHorasGraduacion h INNER JOIN app.tbConceptosHorasGraduacion c ON c.Chg_Id = h.Chg_Id
    WHERE h.Hrg_Id = @Hrg_Id AND h.Hrg_EsEliminado = 0;
    IF @Alu IS NULL THROW 50096, N'El registro de horas ya no existe.', 1;
    EXEC app.PR_Graduacion_ValidarAlumno @Alu, @Cur OUTPUT;

    BEGIN TRANSACTION;
    UPDATE app.tbHorasGraduacion SET Hrg_EsEliminado = 1, Hrg_UsuarioModifica = @Usuario, Hrg_FechaModifica = GETDATE()
    WHERE Hrg_Id = @Hrg_Id;
    INSERT INTO app.tbPlanesGraduacionHistorial (Alu_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Alu, N'Horas quitadas', @Det, @Usuario);
    COMMIT TRANSACTION;
    SELECT @Hrg_Id AS Id, N'El registro de horas quedó quitado.' AS Mensaje;
END
GO

-- Requisito del plan que le aplica al alumno (su carrera o general); devuelve el plan raíz y la descripción.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_ValidarRequisitoAlumno
    @Rqg_Id int,
    @Alu_Id int,
    @Tipo   varchar(12) OUTPUT,
    @Raiz   int OUTPUT,
    @Desc   nvarchar(255) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Cur int, @Pgr int, @CurPlan int;
    EXEC app.PR_Graduacion_ValidarAlumno @Alu_Id, @Cur OUTPUT;
    SELECT @Pgr = Pgr_Id, @Tipo = Rqg_Tipo, @Desc = Rqg_Descripcion FROM app.tbRequisitosGraduacion WHERE Rqg_Id = @Rqg_Id AND Rqg_EsEliminado = 0;
    IF @Pgr IS NULL THROW 50096, N'El requisito ya no existe.', 1;
    SET @Raiz = app.FN_Graduacion_Raiz(@Pgr);
    SELECT @CurPlan = Cur_Id FROM app.tbPlanesGraduacion WHERE Pgr_Id = @Raiz AND Pgr_EsEliminado = 0;
    IF @CurPlan IS NOT NULL AND @CurPlan <> @Cur THROW 50096, N'Ese requisito es de un plan de otra carrera.', 1;
END
GO

-- Marca (o quita la marca de) un requisito manual cumplido.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_MarcarCumplido
    @Alu_Id      int,
    @Rqg_Id      int,
    @Cumplido    bit = 1,
    @Fecha       date = NULL,
    @Observacion nvarchar(500) = NULL,
    @Usuario     int = NULL,
    @PuedeAvance bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeAvance, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para registrar el avance de graduación.', 1;
    DECLARE @Tipo varchar(12), @Raiz int, @Desc nvarchar(255);
    EXEC app.PR_Graduacion_ValidarRequisitoAlumno @Rqg_Id, @Alu_Id, @Tipo OUTPUT, @Raiz OUTPUT, @Desc OUTPUT;
    IF @Tipo <> 'manual' THROW 50096, N'Solo los requisitos manuales se marcan a mano.', 1;
    SET @Observacion = NULLIF(LTRIM(RTRIM(@Observacion)), N'');
    SET @Fecha = ISNULL(@Fecha, CAST(GETDATE() AS date));
    IF @Fecha > CAST(GETDATE() AS date) THROW 50096, N'La fecha no puede ser futura.', 1;

    BEGIN TRANSACTION;
    IF ISNULL(@Cumplido, 1) = 1
    BEGIN
        UPDATE app.tbCumplimientosGraduacion WITH (UPDLOCK, HOLDLOCK)
        SET Cmg_Fecha = @Fecha, Cmg_Observacion = @Observacion, Cmg_UsuarioModifica = @Usuario, Cmg_FechaModifica = GETDATE()
        WHERE Rqg_Id = @Rqg_Id AND Alu_Id = @Alu_Id AND Cmg_EsEliminado = 0;
        IF @@ROWCOUNT = 0
            INSERT INTO app.tbCumplimientosGraduacion (Rqg_Id, Alu_Id, Cmg_Fecha, Cmg_Observacion, Cmg_UsuarioRegistra)
            VALUES (@Rqg_Id, @Alu_Id, @Fecha, @Observacion, @Usuario);
    END
    ELSE
        UPDATE app.tbCumplimientosGraduacion SET Cmg_EsEliminado = 1, Cmg_UsuarioModifica = @Usuario, Cmg_FechaModifica = GETDATE()
        WHERE Rqg_Id = @Rqg_Id AND Alu_Id = @Alu_Id AND Cmg_EsEliminado = 0;

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Alu_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Raiz, @Alu_Id, CASE WHEN ISNULL(@Cumplido, 1) = 1 THEN N'Requisito marcado' ELSE N'Marca quitada' END,
            LEFT(CONCAT(@Desc, CASE WHEN @Observacion IS NOT NULL THEN N' · ' + @Observacion ELSE N'' END), 500), @Usuario);
    COMMIT TRANSACTION;
    SELECT @Rqg_Id AS Id, CASE WHEN ISNULL(@Cumplido, 1) = 1 THEN N'El requisito quedó marcado como cumplido.' ELSE N'La marca quedó quitada.' END AS Mensaje;
END
GO

-- Exime a un alumno de un requisito con motivo (o le da un motivo nuevo), o retira la exención.
CREATE OR ALTER PROCEDURE app.PR_Graduacion_Eximir
    @Alu_Id      int,
    @Rqg_Id      int,
    @Eximir      bit = 1,
    @Motivo      nvarchar(500) = NULL,
    @Usuario     int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 OR ISNULL(@Usuario, 0) <= 0
        THROW 50096, N'No tiene permiso para eximir de un requisito de graduación.', 1;
    DECLARE @Tipo varchar(12), @Raiz int, @Desc nvarchar(255);
    EXEC app.PR_Graduacion_ValidarRequisitoAlumno @Rqg_Id, @Alu_Id, @Tipo OUTPUT, @Raiz OUTPUT, @Desc OUTPUT;
    SET @Motivo = NULLIF(LTRIM(RTRIM(@Motivo)), N'');
    IF ISNULL(@Eximir, 1) = 1 AND @Motivo IS NULL THROW 50096, N'Escriba el motivo de la exención.', 1;

    BEGIN TRANSACTION;
    IF ISNULL(@Eximir, 1) = 1
    BEGIN
        UPDATE app.tbExencionesGraduacion WITH (UPDLOCK, HOLDLOCK)
        SET Exg_Motivo = @Motivo, Exg_UsuarioModifica = @Usuario, Exg_FechaModifica = GETDATE()
        WHERE Rqg_Id = @Rqg_Id AND Alu_Id = @Alu_Id AND Exg_EsEliminado = 0;
        IF @@ROWCOUNT = 0
            INSERT INTO app.tbExencionesGraduacion (Rqg_Id, Alu_Id, Exg_Motivo, Exg_UsuarioRegistra)
            VALUES (@Rqg_Id, @Alu_Id, @Motivo, @Usuario);
    END
    ELSE
    BEGIN
        UPDATE app.tbExencionesGraduacion SET Exg_EsEliminado = 1, Exg_UsuarioModifica = @Usuario, Exg_FechaModifica = GETDATE()
        WHERE Rqg_Id = @Rqg_Id AND Alu_Id = @Alu_Id AND Exg_EsEliminado = 0;
        IF @@ROWCOUNT = 0 THROW 50096, N'El alumno no estaba eximido de ese requisito.', 1;
    END

    INSERT INTO app.tbPlanesGraduacionHistorial (Pgr_Id, Alu_Id, Pgh_Accion, Pgh_Detalle, Usu_Id)
    VALUES (@Raiz, @Alu_Id, CASE WHEN ISNULL(@Eximir, 1) = 1 THEN N'Exención dada' ELSE N'Exención retirada' END,
            LEFT(CONCAT(@Desc, CASE WHEN @Motivo IS NOT NULL THEN N' · ' + @Motivo ELSE N'' END), 500), @Usuario);
    COMMIT TRANSACTION;
    SELECT @Rqg_Id AS Id, CASE WHEN ISNULL(@Eximir, 1) = 1 THEN N'El alumno quedó eximido de ese requisito.' ELSE N'La exención quedó retirada.' END AS Mensaje;
END
GO

/* ───────────────────────────── Graduación ─────────────────────────────
   app.spGraduarAlumno: misma firma y mismo comportamiento que en el script 090; además, después de
   validar notas y deuda, rechaza al alumno que no completa los planes de graduación activos de su
   carrera (o generales), salvo los requisitos de los que está eximido. Sin plan, igual que antes. */
CREATE OR ALTER PROCEDURE app.spGraduarAlumno
    @Alu_Id               INT,
    @UsuarioId            INT,
    @NotaMinimaAprobacion DECIMAL(5,2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Nota mínima de aprobación: si no se pasa, leer de configuración.
    -- Fallback final = 70 si tampoco existe la fila en app.tbConfiguracion.
    IF @NotaMinimaAprobacion IS NULL
        SELECT @NotaMinimaAprobacion = TRY_CAST(Con_Valor AS DECIMAL(5,2))
        FROM   app.tbConfiguracion
        WHERE  Con_Clave = 'nota_minima_aprobacion';

    IF @NotaMinimaAprobacion IS NULL
        SET @NotaMinimaAprobacion = 70;

    DECLARE @AluGrad_Id        INT;
    DECLARE @Per_Id            INT;
    DECLARE @Per_Identidad     VARCHAR(20);
    DECLARE @NombreCompleto    NVARCHAR(200);
    DECLARE @FechaNac          DATE;
    DECLARE @Sexo              CHAR(1);
    DECLARE @Correo            NVARCHAR(150);
    DECLARE @Telefono          NVARCHAR(20);
    DECLARE @Niv_Id            INT;
    DECLARE @Niv_Descripcion   NVARCHAR(100);
    DECLARE @Cun_Id            INT;
    DECLARE @Cun_Descripcion   NVARCHAR(100);
    DECLARE @Sec_Id            INT;
    DECLARE @Sec_Descripcion   NVARCHAR(50);
    DECLARE @TituloObtenido    NVARCHAR(150);
    DECLARE @AnioIngreso       INT = NULL;            -- TODO: ver TODO arriba
    DECLARE @AnioGrad          INT = YEAR(GETDATE());
    DECLARE @AniGrad           INT;
    DECLARE @TotalPagado       DECIMAL(18,2);
    DECLARE @EncargadosJson    NVARCHAR(MAX);
    DECLARE @MotivosBloqueo    NVARCHAR(500);
    DECLARE @EstadoValid       NVARCHAR(50);
    DECLARE @Filas             INT;
    DECLARE @Quitadas          INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        ----------------------------------------------------------------------
        -- 1. VALIDACIONES
        ----------------------------------------------------------------------
        IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id)
        BEGIN
            RAISERROR('El alumno con Id %d no existe.', 16, 1, @Alu_Id);
        END

        IF NOT EXISTS (SELECT 1 FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id AND Est_Id = 1)
        BEGIN
            RAISERROR('El alumno %d no se encuentra Activo y no puede graduarse.', 16, 1, @Alu_Id);
        END

        SELECT  @EstadoValid    = v.EstadoValidacion,
                @MotivosBloqueo = v.MotivosBloqueo
        FROM    app.vCandidatosGraduacion v
        WHERE   v.Alu_Id = @Alu_Id;

        IF @EstadoValid IS NULL
        BEGIN
            RAISERROR('El alumno %d no figura como candidato (no cursa el último curso de su nivel).', 16, 1, @Alu_Id);
        END

        IF @EstadoValid <> N'Cumple'
        BEGIN
            DECLARE @msg NVARCHAR(600) =
                CONCAT('El alumno ', @Alu_Id, ' no cumple los requisitos: ', @MotivosBloqueo);
            RAISERROR(@msg, 16, 1);
        END

        -- Requisitos de graduación (script 096): debe completar los planes activos de su carrera (o
        -- generales); un requisito eximido cuenta como cumplido. Sin plan que le aplique, igual que antes.
        DECLARE @Requisitos TABLE (Estado VARCHAR(12), Faltante NVARCHAR(MAX));
        INSERT INTO @Requisitos (Estado, Faltante)
        SELECT e.Estado, e.Faltante
        FROM   app.FN_Graduacion_Evaluar(@Alu_Id, NULL, NULL, NULL, 0, NULL) e
        WHERE  e.Linea = 'alumno';

        IF EXISTS (SELECT 1 FROM @Requisitos WHERE Estado = 'incompleto')
        BEGIN
            DECLARE @msgReq NVARCHAR(2000) =
                CONCAT(N'El alumno ', @Alu_Id, N' no cumple los requisitos de graduación de su carrera. Le falta: ',
                       LEFT(ISNULL((SELECT TOP (1) Faltante FROM @Requisitos), N'revisar su avance'), 1500));
            RAISERROR(N'%s', 16, 1, @msgReq);
        END


        -- Año en que se gradúa: el del cierre que lo decidió (confirmado) o, si no hay, el año activo.
        SELECT TOP (1) @AniGrad = pr.Ani_Id
        FROM   app.tbPromocionesAnio pr
        INNER JOIN app.tbAnioLectivo an ON an.Ani_Id = pr.Ani_Id
        WHERE  pr.Alu_Id = @Alu_Id AND pr.Pra_Confirmada = 1 AND pr.Pra_EsEliminado = 0
          AND  ISNULL(pr.Pra_Decision, pr.Pra_Propuesta) = 'gradua' AND an.Ani_EsEliminado = 0
        ORDER BY an.Ani_Anio DESC;
        IF @AniGrad IS NULL
            SET @AniGrad = (SELECT Ani_Id FROM app.tbAnioLectivo
                            WHERE Ani_EsEliminado = 0
                              AND Ani_Id = TRY_CONVERT(INT, (SELECT TOP (1) Con_Valor FROM app.tbConfiguracion
                                                             WHERE Con_Clave = 'anio_lectivo_activo_id')));
        IF @AniGrad IS NOT NULL
            SELECT @AnioGrad = Ani_Anio FROM app.tbAnioLectivo WHERE Ani_Id = @AniGrad;

        ----------------------------------------------------------------------
        -- 2. CONSTRUIR SNAPSHOT (alumno + persona)
        ----------------------------------------------------------------------
        SELECT
            @Per_Id          = a.Per_Id,
            @Per_Identidad   = p.Per_Identidad,
            @NombreCompleto  = LTRIM(RTRIM(
                                  ISNULL(p.Per_PrimerNombre,'')   + ' ' +
                                  ISNULL(p.Per_SegundoNombre,'')  + ' ' +
                                  ISNULL(p.Per_ApellidoPaterno,'')+ ' ' +
                                  ISNULL(p.Per_ApellidoMaterno,'')
                               )),
            @FechaNac        = p.Per_FechaNacimiento,
            @Sexo            = p.Per_Sexo,
            @Correo          = p.Per_CorreoElectronico,
            @Telefono        = p.Per_Telefono,
            @Niv_Id          = a.Niv_Id,
            @Niv_Descripcion = n.Niv_Descripcion,
            @Cun_Id          = a.Cun_Id,
            @Cun_Descripcion = cn.Cun_Descripcion,
            @Sec_Id          = a.Sec_Id,
            @Sec_Descripcion = s.Sec_Descripcion
        FROM   app.tbAlumnos            a
        INNER JOIN app.tbPersonas       p  ON p.Per_Id  = a.Per_Id
        INNER JOIN app.tbNivelesEducativos n ON n.Niv_Id = a.Niv_Id
        INNER JOIN app.tbCursosNiveles  cn ON cn.Cun_Id = a.Cun_Id
        LEFT  JOIN app.tbSecciones      s  ON s.Sec_Id  = a.Sec_Id
        WHERE  a.Alu_Id = @Alu_Id;

        -- TODO: AluGrad_TituloObtenido: aproximación temporal.
        SET @TituloObtenido = LTRIM(RTRIM(
                                ISNULL(@Niv_Descripcion,'') + ' - ' +
                                ISNULL(@Cun_Descripcion,'')
                              ));

        -- AGGREGATE: total pagado por el alumno (pagos no eliminados).
        SELECT @TotalPagado = ISNULL(SUM(pg.Pag_MontoTotal), 0)
        FROM   finanza.tbPagos pg
        WHERE  pg.Alu_Id = @Alu_Id AND pg.Pag_EsEliminado = 0;

        -- MIGRATE: encargados serializados como JSON.
        SET @EncargadosJson = (
            SELECT  ea.Enc_Id           AS encargadoId,
                    e.Per_Id            AS personaId,
                    pe.Per_Identidad    AS identidad,
                    LTRIM(RTRIM(
                        ISNULL(pe.Per_PrimerNombre,'')   + ' ' +
                        ISNULL(pe.Per_ApellidoPaterno,'')
                    ))                  AS nombre,
                    pe.Per_Telefono     AS telefono,
                    pe.Per_CorreoElectronico AS correo,
                    par.Par_Descripcion AS parentesco
            FROM    app.tbEncargados_tbAlumnos ea
            INNER JOIN app.tbEncargados        e   ON e.Enc_Id  = ea.Enc_Id
            INNER JOIN app.tbPersonas          pe  ON pe.Per_Id = e.Per_Id
            LEFT  JOIN app.tbParentescos       par ON par.Par_Id = ea.Par_Id
            WHERE   ea.Alu_Id = @Alu_Id
            FOR JSON PATH
        );

        ----------------------------------------------------------------------
        -- 3. INSERT EN app.tbAlumnosGraduados (snapshot)
        ----------------------------------------------------------------------
        INSERT INTO app.tbAlumnosGraduados
            (AluGrad_Identidad, AluGrad_NombreCompleto, AluGrad_FechaNacimiento,
             AluGrad_Sexo, AluGrad_Correo, AluGrad_Telefono,
             AluGrad_NivelEducativo, AluGrad_TituloObtenido,
             AluGrad_AnioIngreso, AluGrad_AnioGraduacion,
             AluGrad_TotalPagado, AluGrad_EncargadosJson,
             AluGrad_AluIdOriginal, AluGrad_UsuarioArchivo)
        VALUES
            (@Per_Identidad, @NombreCompleto, @FechaNac,
             @Sexo, @Correo, @Telefono,
             @Niv_Descripcion, @TituloObtenido,
             @AnioIngreso, @AnioGrad,
             @TotalPagado, @EncargadosJson,
             @Alu_Id, @UsuarioId);

        SET @AluGrad_Id = SCOPE_IDENTITY();

        ----------------------------------------------------------------------
        -- 4. AGGREGATE: consolidar notas en app.tbBoletinesGraduados
        --    PIVOT por (Mat_Id, YEAR(Not_Año)) sobre Pac_Id 1..4.
        --    TODO: confirmar que Pac_Id 1..4 son los parciales reales.
        ----------------------------------------------------------------------
        ;WITH NotasPivot AS
        (
            SELECT  n.Mat_Id,
                    YEAR(n.Not_Año) AS Anio,
                    n.Pac_Id,
                    AVG(CAST(n.Not_Nota AS DECIMAL(5,2))) AS Nota
            FROM    app.tbNotas n
            WHERE   n.Alu_Id = @Alu_Id
              AND   n.Not_EsEliminado = 0
            GROUP BY n.Mat_Id, YEAR(n.Not_Año), n.Pac_Id
        )
        INSERT INTO app.tbBoletinesGraduados
            (AluGrad_Id, BolGrad_Anio, BolGrad_NivelEducativo,
             BolGrad_Grado, BolGrad_Seccion, BolGrad_Materia,
             BolGrad_NotaParcial1, BolGrad_NotaParcial2,
             BolGrad_NotaParcial3, BolGrad_NotaParcial4,
             BolGrad_NotaFinal, BolGrad_Observaciones)
        SELECT
            @AluGrad_Id,
            piv.Anio,
            @Niv_Descripcion,
            @Cun_Descripcion,
            @Sec_Descripcion,
            m.Mat_Nombre,
            MAX(CASE WHEN piv.Pac_Id = 1 THEN piv.Nota END) AS P1,
            MAX(CASE WHEN piv.Pac_Id = 2 THEN piv.Nota END) AS P2,
            MAX(CASE WHEN piv.Pac_Id = 3 THEN piv.Nota END) AS P3,
            MAX(CASE WHEN piv.Pac_Id = 4 THEN piv.Nota END) AS P4,
            AVG(piv.Nota) AS NotaFinal,
            NULL
        FROM   NotasPivot piv
        LEFT  JOIN app.tbMaterias m ON m.Mat_Id = piv.Mat_Id
        GROUP BY piv.Mat_Id, piv.Anio, m.Mat_Nombre;

        SET @Filas = @@ROWCOUNT;
        INSERT INTO app.tbArchivoGraduadoLog
            (LogArc_AluGrad_Id, LogArc_AluIdOriginal, LogArc_TablaAfectada,
             LogArc_Accion, LogArc_RegistrosAfectados, LogArc_Detalle, LogArc_UsuarioId)
        VALUES
            (@AluGrad_Id, @Alu_Id, 'app.tbBoletinesGraduados',
             'AGGREGATE', @Filas, N'Consolidación de notas por materia/año/parcial.', @UsuarioId);

        ----------------------------------------------------------------------
        -- 5. ESTADO: el alumno queda Graduado con todo su expediente (no se borra nada)
        ----------------------------------------------------------------------
        -- 5.1 Matrícula del año en que se gradúa: Graduado (5).
        IF @AniGrad IS NOT NULL
        BEGIN
            UPDATE app.tbMatriculaAnio
            SET    Mta_Estado = 5, Mta_UsuarioModifica = @UsuarioId, Mta_FechaModifica = GETDATE()
            WHERE  Alu_Id = @Alu_Id AND Ani_Id = @AniGrad AND Mta_EsEliminado = 0 AND Mta_Estado <> 5;
            SET @Filas = @@ROWCOUNT;

            -- 5.2 No sigue los años siguientes: se quitan sus inscripciones activas.
            UPDATE m
            SET    Mta_EsEliminado = 1, Mta_UsuarioModifica = @UsuarioId, Mta_FechaModifica = GETDATE()
            FROM   app.tbMatriculaAnio m
            INNER JOIN app.tbAnioLectivo an ON an.Ani_Id = m.Ani_Id
            WHERE  m.Alu_Id = @Alu_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado = 1 AND an.Ani_Anio > @AnioGrad;
            SET @Quitadas = @@ROWCOUNT;

            INSERT INTO app.tbArchivoGraduadoLog
                (LogArc_AluGrad_Id, LogArc_AluIdOriginal, LogArc_TablaAfectada,
                 LogArc_Accion, LogArc_RegistrosAfectados, LogArc_Detalle, LogArc_UsuarioId)
            VALUES (@AluGrad_Id, @Alu_Id, 'app.tbMatriculaAnio', 'UPDATE', @Filas + @Quitadas,
                    CONCAT(N'Matrícula de ', @AnioGrad, N' en Graduado; inscripciones de años posteriores quitadas: ', @Quitadas, N'.'), @UsuarioId);
        END

        -- 5.3 Alumno: Graduado.
        UPDATE app.tbAlumnos SET Est_Id = 3 WHERE Alu_Id = @Alu_Id;
        SET @Filas = @@ROWCOUNT;
        INSERT INTO app.tbArchivoGraduadoLog
            (LogArc_AluGrad_Id, LogArc_AluIdOriginal, LogArc_TablaAfectada,
             LogArc_Accion, LogArc_RegistrosAfectados, LogArc_Detalle, LogArc_UsuarioId)
        VALUES (@AluGrad_Id, @Alu_Id, 'app.tbAlumnos', 'UPDATE', @Filas, N'Estado Graduado; el expediente se conserva.', @UsuarioId);

        COMMIT TRANSACTION;

        SELECT @AluGrad_Id AS AluGrad_Id, 'OK' AS Resultado;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

        -- Log de error best-effort (fuera de la transacción que ya rodó back).
        BEGIN TRY
            INSERT INTO app.tbArchivoGraduadoLog
                (LogArc_AluGrad_Id, LogArc_AluIdOriginal, LogArc_TablaAfectada,
                 LogArc_Accion, LogArc_RegistrosAfectados, LogArc_Detalle, LogArc_UsuarioId)
            VALUES
                (NULL, @Alu_Id, '(error)', 'SKIP', 0,
                 CONCAT(N'ERROR: ', ERROR_MESSAGE()), @UsuarioId);
        END TRY
        BEGIN CATCH
            -- Si el log también falla, lo ignoramos para no enmascarar el error original.
        END CATCH;

        THROW;
    END CATCH;
END;
GO

/* ───────────────────────────── Permisos ─────────────────────────────
   Planes de graduación         = ver los planes, sus etapas y requisitos (admin, director, secretaria)
   Editar planes de graduación  = crear, cambiar, copiar, activar y quitar planes; eximir a un alumno
                                  (admin, director; en Skuul eximir también pide administrar el plan)
   Avance de graduación         = ver a quién le falta qué; registrar horas y marcar requisitos
                                  manuales (admin, director, secretaria) */
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Planes de graduación',        N'|admin|director|secretaria|'),
    (N'Editar planes de graduación', N'|admin|director|'),
    (N'Avance de graduación',        N'|admin|director|secretaria|');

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
