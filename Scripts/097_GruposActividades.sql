/* =============================================================================
   097 · Grupos y actividades  (espejo de Skuul: cohorts / cohort_members y de
         RosarioSIS: módulo Eligibility, actividades y lista de no elegibles)

   - Dirección lleva qué clubes, equipos, bandas y comités tiene el colegio cada año, quién los
     dirige, quién participa y si un alumno puede salir a una actividad (p. ej. un torneo).
   - Grupo (app.tbGruposActividades): pertenece a un año lectivo; tipo (club, deporte, arte,
     comité, otro); responsable (empleado); días/hora y lugar en texto; cupo; abierto o
     restringido; activo. Nunca se borra con miembros: se cierra (activo = 0) y queda el historial.
   - Restringido = reservado (como la lista de vigilancia de Skuul): solo lo ven quien tiene
     "Ver grupos restringidos" (admin, dirección) y su responsable.
   - Miembro (app.tbGruposMiembros): alumno con papel (miembro, capitán, suplente, otro) y fechas
     de alta y baja. Una baja no borra: queda en el historial. Un alumno solo tiene una
     membresía abierta por grupo (índice filtrado); si vuelve, se crea otra fila.
   - Elegibilidad (RosarioSIS): reglas opcionales por grupo: sin materias reprobadas en el último
     parcial PUBLICADO del año del grupo (app.tbCierresParcial.Cpa_Publicado = 1, nota mínima = la
     más baja de la escala que aprueba), promedio mínimo (de los parciales publicados del año) y
     sin casos de disciplina abiertos como "implicado" (app.tbCasosDisciplina, script 062:
     reportado, en_revision, derivado, con_medidas). Sin parcial publicado las reglas de notas no
     se pueden evaluar y se avisa.
   - Alcance (lo calcula la API con el usuario firmado; aquí se vuelve a validar):
       @PuedeEditar     "Editar grupos y actividades"   crear/editar/cerrar/copiar grupos
       @PuedeMiembros   "Gestionar miembros de grupos"  agregar/quitar miembros de cualquier grupo
       @VerRestringidos "Ver grupos restringidos"       leer grupos reservados
       @EmpId           empleado de la sesión: el docente responsable ve y gestiona SUS grupos.
     Sin ninguna bandera y sin ser responsable no se ve el grupo.
   - Prefijos: Gru_ (grupo), Gmi_ (miembro).

   Solo agrega objetos nuevos; se puede ejecutar varias veces.
   Crear SIEMPRE con QUOTED_IDENTIFIER ON (índices filtrados).
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ---------------------------------------------------------------- Tablas */
IF OBJECT_ID('app.tbGruposActividades') IS NULL
BEGIN
    CREATE TABLE app.tbGruposActividades
    (
        Gru_Id                int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbGruposActividades PRIMARY KEY,
        Ani_Id                int            NOT NULL CONSTRAINT FK_tbGruposActividades_tbAnioLectivo REFERENCES app.tbAnioLectivo (Ani_Id),
        Gru_Tipo              varchar(10)    NOT NULL,
        Gru_Nombre            nvarchar(100)  NOT NULL,
        Gru_Descripcion       nvarchar(500)  NULL,
        Emp_Id                int            NULL CONSTRAINT FK_tbGruposActividades_tbEmpleados REFERENCES app.tbEmpleados (Emp_Id),
        Gru_Horario           nvarchar(150)  NULL,
        Gru_Lugar             nvarchar(100)  NULL,
        Gru_Cupo              int            NULL,
        Gru_Restringido       bit            NOT NULL CONSTRAINT DF_tbGruposActividades_Restringido DEFAULT (0),
        Gru_EsActivo          bit            NOT NULL CONSTRAINT DF_tbGruposActividades_EsActivo DEFAULT (1),
        Gru_ReglaReprobadas   bit            NOT NULL CONSTRAINT DF_tbGruposActividades_ReglaRep DEFAULT (0),
        Gru_ReglaPromedioMin  decimal(5,2)   NULL,
        Gru_ReglaDisciplina   bit            NOT NULL CONSTRAINT DF_tbGruposActividades_ReglaDis DEFAULT (0),
        Gru_EsEliminado       bit            NOT NULL CONSTRAINT DF_tbGruposActividades_EsEliminado DEFAULT (0),
        Gru_UsuarioRegistra   int            NULL,
        Gru_FechaRegistra     datetime2(0)   NOT NULL CONSTRAINT DF_tbGruposActividades_FechaRegistra DEFAULT (SYSDATETIME()),
        Gru_UsuarioModifica   int            NULL,
        Gru_FechaModifica     datetime2(0)   NULL,
        CONSTRAINT CK_tbGruposActividades_Tipo   CHECK (Gru_Tipo IN ('club','deporte','arte','comite','otro')),
        CONSTRAINT CK_tbGruposActividades_Cupo   CHECK (Gru_Cupo IS NULL OR Gru_Cupo > 0),
        CONSTRAINT CK_tbGruposActividades_Promedio CHECK (Gru_ReglaPromedioMin IS NULL OR (Gru_ReglaPromedioMin > 0 AND Gru_ReglaPromedioMin <= 100))
    );
    -- Un nombre por año (sin distinguir mayúsculas: la intercalación de la base ya no las distingue).
    CREATE UNIQUE INDEX UX_tbGruposActividades_Nombre ON app.tbGruposActividades (Ani_Id, Gru_Nombre) WHERE Gru_EsEliminado = 0;
    CREATE INDEX IX_tbGruposActividades_Emp ON app.tbGruposActividades (Emp_Id) INCLUDE (Ani_Id, Gru_EsActivo) WHERE Gru_EsEliminado = 0;
END
GO

IF OBJECT_ID('app.tbGruposMiembros') IS NULL
BEGIN
    CREATE TABLE app.tbGruposMiembros
    (
        Gmi_Id              int IDENTITY(1,1) NOT NULL CONSTRAINT PK_tbGruposMiembros PRIMARY KEY,
        Gru_Id              int           NOT NULL CONSTRAINT FK_tbGruposMiembros_tbGruposActividades REFERENCES app.tbGruposActividades (Gru_Id),
        Alu_Id              int           NOT NULL CONSTRAINT FK_tbGruposMiembros_tbAlumnos REFERENCES app.tbAlumnos (Alu_Id),
        Gmi_Papel           varchar(10)   NOT NULL CONSTRAINT DF_tbGruposMiembros_Papel DEFAULT ('miembro'),
        Gmi_FechaAlta       date          NOT NULL,
        Gmi_FechaBaja       date          NULL,
        Gmi_MotivoBaja      nvarchar(300) NULL,
        Gmi_UsuarioRegistra int           NULL,
        Gmi_FechaRegistra   datetime2(0)  NOT NULL CONSTRAINT DF_tbGruposMiembros_FechaRegistra DEFAULT (SYSDATETIME()),
        Gmi_UsuarioModifica int           NULL,
        Gmi_FechaModifica   datetime2(0)  NULL,
        CONSTRAINT CK_tbGruposMiembros_Papel  CHECK (Gmi_Papel IN ('miembro','capitan','suplente','otro')),
        CONSTRAINT CK_tbGruposMiembros_Fechas CHECK (Gmi_FechaBaja IS NULL OR Gmi_FechaBaja >= Gmi_FechaAlta)
    );
    -- Una membresía abierta por alumno y grupo.
    CREATE UNIQUE INDEX UX_tbGruposMiembros_Abierta ON app.tbGruposMiembros (Gru_Id, Alu_Id) WHERE Gmi_FechaBaja IS NULL;
    CREATE INDEX IX_tbGruposMiembros_Alumno ON app.tbGruposMiembros (Alu_Id) INCLUDE (Gru_Id, Gmi_Papel, Gmi_FechaAlta, Gmi_FechaBaja);
END
GO

/* ---------------------------------------------------------------- Funciones */

-- Nombre corto de una persona.
CREATE OR ALTER FUNCTION app.FN_Grupos_Nombre (@Per_Id int)
RETURNS nvarchar(200)
AS
BEGIN
    RETURN (SELECT CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                                        NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(200))
            FROM app.tbPersonas p WHERE p.Per_Id = @Per_Id);
END
GO

-- Qué puede hacer la persona con un grupo: 0 = no lo ve · 1 = solo lo ve · 2 = gestiona miembros
-- (admin/dirección/secretaría o el responsable) · 3 = además edita el grupo.
CREATE OR ALTER FUNCTION app.FN_Grupos_Alcance
(
    @Gru_Id int, @EmpId int, @PuedeEditar bit, @PuedeMiembros bit, @VerRestringidos bit
)
RETURNS tinyint
AS
BEGIN
    DECLARE @Resp bit, @Restringido bit, @Existe bit = 0;
    SELECT @Existe = 1, @Restringido = g.Gru_Restringido,
           @Resp = CASE WHEN @EmpId IS NOT NULL AND @EmpId > 0 AND g.Emp_Id = @EmpId THEN 1 ELSE 0 END
    FROM app.tbGruposActividades g
    WHERE g.Gru_Id = @Gru_Id AND g.Gru_EsEliminado = 0;
    IF @Existe = 0 RETURN 0;

    DECLARE @Ve bit = CASE
        WHEN @Resp = 1 THEN 1
        WHEN @Restringido = 1 THEN ISNULL(@VerRestringidos, 0)
        WHEN ISNULL(@PuedeEditar, 0) = 1 OR ISNULL(@PuedeMiembros, 0) = 1 THEN 1
        ELSE 0 END;
    IF @Ve = 0 RETURN 0;
    IF ISNULL(@PuedeEditar, 0) = 1 RETURN 3;
    IF ISNULL(@PuedeMiembros, 0) = 1 OR @Resp = 1 RETURN 2;
    RETURN 1;
END
GO

-- Elegibilidad de los miembros ACTIVOS de un grupo según sus reglas.
CREATE OR ALTER FUNCTION app.FN_Grupos_Elegibilidad (@Gru_Id int)
RETURNS TABLE
AS
RETURN
    WITH g AS (
        SELECT g.Gru_Id, a.Ani_Anio AS Anio, g.Gru_ReglaReprobadas AS RegRep, g.Gru_ReglaPromedioMin AS RegProm, g.Gru_ReglaDisciplina AS RegDis
        FROM app.tbGruposActividades g
        JOIN app.tbAnioLectivo a ON a.Ani_Id = g.Ani_Id
        WHERE g.Gru_Id = @Gru_Id
    ),
    ult AS (
        SELECT TOP (1) cp.Sem_Id, cp.Pac_Id
        FROM app.tbCierresParcial cp
        JOIN g ON cp.Cpa_Anio = g.Anio
        WHERE cp.Cpa_Publicado = 1
        ORDER BY cp.Sem_Id DESC, cp.Pac_Id DESC
    ),
    nm AS (
        SELECT ISNULL(MIN(e.Esc_NotaDesde), 70) AS NotaMin
        FROM app.tbEscalaNotas e WHERE e.Esc_EsEliminado = 0 AND e.Esc_Aprueba = 1
    ),
    x AS (
        SELECT m.Gmi_Id, m.Alu_Id, g.RegRep, g.RegProm, g.RegDis, nm.NotaMin,
               CAST(CASE WHEN EXISTS (SELECT 1 FROM ult) THEN 1 ELSE 0 END AS bit) AS HayParcial,
               (SELECT COUNT(*) FROM app.tbNotas n JOIN ult ON n.Sem_Id = ult.Sem_Id AND n.Pac_Id = ult.Pac_Id
                WHERE n.Alu_Id = m.Alu_Id AND YEAR(n.[Not_Año]) = g.Anio AND n.Not_EsActivo = 1 AND n.Not_EsEliminado = 0
                  AND n.Not_Nota < nm.NotaMin) AS Reprobadas,
               (SELECT CAST(AVG(CAST(n.Not_Nota AS decimal(6,2))) AS decimal(5,1))
                FROM app.tbNotas n
                JOIN app.tbCierresParcial cp ON cp.Cpa_Anio = g.Anio AND cp.Sem_Id = n.Sem_Id AND cp.Pac_Id = n.Pac_Id AND cp.Cpa_Publicado = 1
                WHERE n.Alu_Id = m.Alu_Id AND YEAR(n.[Not_Año]) = g.Anio AND n.Not_EsActivo = 1 AND n.Not_EsEliminado = 0) AS Promedio,
               (SELECT COUNT(DISTINCT c.Cas_Id) FROM app.tbCasosDisciplinaPersonas p
                JOIN app.tbCasosDisciplina c ON c.Cas_Id = p.Cas_Id
                WHERE p.Alu_Id = m.Alu_Id AND p.Cpe_Papel = 'implicado'
                  AND c.Cas_Estado IN ('reportado','en_revision','derivado','con_medidas')) AS CasosAbiertos
        FROM app.tbGruposMiembros m
        CROSS JOIN g
        CROSS JOIN nm
        WHERE m.Gru_Id = @Gru_Id AND m.Gmi_FechaBaja IS NULL
    )
    SELECT x.Gmi_Id, x.Alu_Id, x.Reprobadas, x.Promedio, x.CasosAbiertos, x.NotaMin, x.HayParcial,
           CAST(CASE WHEN x.RegRep = 1 AND x.HayParcial = 1 AND x.Reprobadas > 0 THEN 0
                     WHEN x.RegProm IS NOT NULL AND x.Promedio IS NOT NULL AND x.Promedio < x.RegProm THEN 0
                     WHEN x.RegDis = 1 AND x.CasosAbiertos > 0 THEN 0
                     ELSE 1 END AS bit) AS Elegible,
           CAST(CONCAT_WS(N'; ',
                CASE WHEN x.RegRep = 1 AND x.HayParcial = 1 AND x.Reprobadas > 0
                     THEN CONCAT(x.Reprobadas, CASE WHEN x.Reprobadas = 1 THEN N' materia reprobada' ELSE N' materias reprobadas' END, N' en el último parcial publicado') END,
                CASE WHEN x.RegProm IS NOT NULL AND x.Promedio IS NOT NULL AND x.Promedio < x.RegProm
                     THEN CONCAT(N'Promedio ', FORMAT(x.Promedio, N'0.0'), N' (mínimo ', FORMAT(x.RegProm, N'0.#'), N')') END,
                CASE WHEN x.RegDis = 1 AND x.CasosAbiertos > 0
                     THEN CONCAT(x.CasosAbiertos, CASE WHEN x.CasosAbiertos = 1 THEN N' caso de disciplina abierto' ELSE N' casos de disciplina abiertos' END) END
           ) AS nvarchar(400)) AS Motivo,
           CAST(CASE WHEN (x.RegRep = 1 OR x.RegProm IS NOT NULL) AND x.HayParcial = 0
                     THEN N'Sin parciales publicados: no se evaluaron las notas.' END AS nvarchar(100)) AS Aviso
    FROM x;
GO

/* ---------------------------------------------------------------- Lecturas */

CREATE OR ALTER PROCEDURE app.PR_Grupos_Anios
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Activo int = (SELECT TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = 'anio_lectivo_activo_id');
    SELECT a.Ani_Id, a.Ani_Anio, a.Ani_Nombre, a.Ani_Estado,
           CAST(CASE WHEN a.Ani_Id = @Activo THEN 1 ELSE 0 END AS bit) AS EsActivo
    FROM app.tbAnioLectivo a
    WHERE a.Ani_EsEliminado = 0
    ORDER BY a.Ani_Anio;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Grupos_Empleados
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.Emp_Id, app.FN_Grupos_Nombre(e.Per_Id) AS Nombre, LTRIM(RTRIM(c.Car_Descripcion)) AS Cargo
    FROM app.tbEmpleados e
    JOIN app.tbPersonas p    ON p.Per_Id = e.Per_Id AND ISNULL(p.Per_EsActivo, 1) = 1 AND ISNULL(p.Per_EsEliminado, 0) = 0
    LEFT JOIN app.tbCargos c ON c.Car_Id = e.Car_Id
    ORDER BY app.FN_Grupos_Nombre(e.Per_Id);
END
GO

-- Grupos de un año que la persona puede ver. @SoloMios = solo los que dirige el empleado de la sesión.
CREATE OR ALTER PROCEDURE app.PR_Grupos_List
    @Ani_Id          int,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0,
    @SoloMios        bit = 0,
    @Tipo            varchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT g.Gru_Id, g.Ani_Id, g.Gru_Tipo, g.Gru_Nombre, g.Gru_Descripcion, g.Emp_Id,
           ISNULL(app.FN_Grupos_Nombre(e.Per_Id), N'Sin responsable') AS Responsable,
           g.Gru_Horario, g.Gru_Lugar, g.Gru_Cupo, g.Gru_Restringido, g.Gru_EsActivo,
           g.Gru_ReglaReprobadas, g.Gru_ReglaPromedioMin, g.Gru_ReglaDisciplina,
           (SELECT COUNT(*) FROM app.tbGruposMiembros m WHERE m.Gru_Id = g.Gru_Id AND m.Gmi_FechaBaja IS NULL) AS Miembros,
           (SELECT COUNT(*) FROM app.FN_Grupos_Elegibilidad(g.Gru_Id) z WHERE z.Elegible = 0) AS NoElegibles,
           CAST(a.Alcance AS tinyint) AS Nivel
    FROM app.tbGruposActividades g
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = g.Emp_Id
    CROSS APPLY (SELECT app.FN_Grupos_Alcance(g.Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) AS Alcance) a
    WHERE g.Gru_EsEliminado = 0 AND g.Ani_Id = @Ani_Id AND a.Alcance > 0
      AND (@Tipo IS NULL OR g.Gru_Tipo = @Tipo)
      AND (ISNULL(@SoloMios, 0) = 0 OR (@EmpId IS NOT NULL AND g.Emp_Id = @EmpId))
    ORDER BY g.Gru_EsActivo DESC, g.Gru_Tipo, g.Gru_Nombre;
END
GO

-- Un grupo con sus reglas y el parcial que usa la elegibilidad. Sin filas si no existe o no lo puede ver.
CREATE OR ALTER PROCEDURE app.PR_Grupos_Find
    @Gru_Id          int,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Nivel tinyint = app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos);
    IF @Nivel = 0 RETURN;

    SELECT g.Gru_Id, g.Ani_Id, a.Ani_Anio, a.Ani_Estado, g.Gru_Tipo, g.Gru_Nombre, g.Gru_Descripcion, g.Emp_Id,
           ISNULL(app.FN_Grupos_Nombre(e.Per_Id), N'Sin responsable') AS Responsable,
           g.Gru_Horario, g.Gru_Lugar, g.Gru_Cupo, g.Gru_Restringido, g.Gru_EsActivo,
           g.Gru_ReglaReprobadas, g.Gru_ReglaPromedioMin, g.Gru_ReglaDisciplina,
           (SELECT COUNT(*) FROM app.tbGruposMiembros m WHERE m.Gru_Id = g.Gru_Id AND m.Gmi_FechaBaja IS NULL) AS Miembros,
           CAST(@Nivel AS tinyint) AS Nivel,
           p.Texto AS ParcialTexto,
           (SELECT ISNULL(MIN(s.Esc_NotaDesde), 70) FROM app.tbEscalaNotas s WHERE s.Esc_EsEliminado = 0 AND s.Esc_Aprueba = 1) AS NotaMinima
    FROM app.tbGruposActividades g
    JOIN app.tbAnioLectivo a ON a.Ani_Id = g.Ani_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = g.Emp_Id
    OUTER APPLY (SELECT TOP (1) CAST(CONCAT(pa.Pac_Descripcion, N' parcial, ', LOWER(se.Sem_Descripcion), N' semestre') AS nvarchar(150)) AS Texto
                 FROM app.tbCierresParcial cp
                 LEFT JOIN app.tbParciales pa ON pa.Pac_Id = cp.Pac_Id
                 LEFT JOIN app.tbSemestres se ON se.Sem_Id = cp.Sem_Id
                 WHERE cp.Cpa_Anio = a.Ani_Anio AND cp.Cpa_Publicado = 1
                 ORDER BY cp.Sem_Id DESC, cp.Pac_Id DESC) p
    WHERE g.Gru_Id = @Gru_Id;
END
GO

-- Miembros de un grupo. @Historial = 1 incluye a quienes ya salieron. La elegibilidad solo existe para los activos.
CREATE OR ALTER PROCEDURE app.PR_Grupos_Miembros
    @Gru_Id          int,
    @Historial       bit = 0,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) = 0 RETURN;

    SELECT m.Gmi_Id, m.Alu_Id, app.FN_Grupos_Nombre(al.Per_Id) AS Alumno, pe.Per_Identidad AS Identidad,
           CAST(CONCAT_WS(N' ', LTRIM(RTRIM(cn.Cun_Descripcion)), LTRIM(RTRIM(s.Sec_Descripcion))) AS nvarchar(120)) AS Ubicacion,
           m.Gmi_Papel, m.Gmi_FechaAlta, m.Gmi_FechaBaja, m.Gmi_MotivoBaja,
           el.Elegible, el.Motivo, el.Reprobadas, el.Promedio, el.CasosAbiertos, el.Aviso
    FROM app.tbGruposMiembros m
    JOIN app.tbAlumnos al ON al.Alu_Id = m.Alu_Id
    LEFT JOIN app.tbPersonas pe ON pe.Per_Id = al.Per_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = al.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = al.Sec_Id
    LEFT JOIN app.FN_Grupos_Elegibilidad(@Gru_Id) el ON el.Gmi_Id = m.Gmi_Id
    WHERE m.Gru_Id = @Gru_Id AND (ISNULL(@Historial, 0) = 1 OR m.Gmi_FechaBaja IS NULL)
    ORDER BY CASE WHEN m.Gmi_FechaBaja IS NULL THEN 0 ELSE 1 END,
             CASE m.Gmi_Papel WHEN 'capitan' THEN 0 WHEN 'miembro' THEN 1 WHEN 'suplente' THEN 2 ELSE 3 END,
             app.FN_Grupos_Nombre(al.Per_Id);
END
GO

-- Buscador de alumnos para agregar a un grupo (activos o suspendidos que aún no están en él).
CREATE OR ALTER PROCEDURE app.PR_Grupos_BuscarAlumnos
    @Gru_Id          int,
    @Texto           nvarchar(100),
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) < 2 RETURN;
    SET @Texto = LTRIM(RTRIM(ISNULL(@Texto, N'')));
    IF LEN(@Texto) < 2 RETURN;

    SELECT TOP (15) al.Alu_Id, app.FN_Grupos_Nombre(al.Per_Id) AS Alumno, pe.Per_Identidad AS Identidad,
           CAST(CONCAT_WS(N' ', LTRIM(RTRIM(cn.Cun_Descripcion)), LTRIM(RTRIM(s.Sec_Descripcion))) AS nvarchar(120)) AS Ubicacion
    FROM app.tbAlumnos al
    JOIN app.tbPersonas pe ON pe.Per_Id = al.Per_Id
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = al.Cun_Id
    LEFT JOIN app.tbSecciones s ON s.Sec_Id = al.Sec_Id
    WHERE al.Est_Id IN (1, 2)
      AND ISNULL(pe.Per_EsEliminado, 0) = 0
      AND NOT EXISTS (SELECT 1 FROM app.tbGruposMiembros m WHERE m.Gru_Id = @Gru_Id AND m.Alu_Id = al.Alu_Id AND m.Gmi_FechaBaja IS NULL)
      AND (   pe.Per_Identidad LIKE @Texto + N'%'
           OR CONCAT_WS(N' ', pe.Per_PrimerNombre, pe.Per_SegundoNombre, pe.Per_ApellidoPaterno, pe.Per_ApellidoMaterno) LIKE N'%' + @Texto + N'%')
    ORDER BY app.FN_Grupos_Nombre(al.Per_Id);
END
GO

-- Grupos de un alumno (ficha 360). Respeta el alcance de quien mira; trae su elegibilidad de hoy.
CREATE OR ALTER PROCEDURE app.PR_Grupos_DeAlumno
    @Alu_Id          int,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SELECT g.Gru_Id, g.Gru_Nombre, g.Gru_Tipo, a.Ani_Anio, m.Gmi_Papel, m.Gmi_FechaAlta, m.Gmi_FechaBaja,
           ISNULL(app.FN_Grupos_Nombre(e.Per_Id), N'Sin responsable') AS Responsable,
           g.Gru_Horario, g.Gru_Lugar, g.Gru_Restringido, g.Gru_EsActivo,
           el.Elegible, el.Motivo
    FROM app.tbGruposMiembros m
    JOIN app.tbGruposActividades g ON g.Gru_Id = m.Gru_Id AND g.Gru_EsEliminado = 0
    JOIN app.tbAnioLectivo a ON a.Ani_Id = g.Ani_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = g.Emp_Id
    OUTER APPLY (SELECT z.Elegible, z.Motivo FROM app.FN_Grupos_Elegibilidad(g.Gru_Id) z WHERE z.Gmi_Id = m.Gmi_Id) el
    WHERE m.Alu_Id = @Alu_Id
      AND app.FN_Grupos_Alcance(g.Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) > 0
    ORDER BY CASE WHEN m.Gmi_FechaBaja IS NULL THEN 0 ELSE 1 END, a.Ani_Anio DESC, g.Gru_Nombre;
END
GO

-- Portal de padres: las actividades de un hijo del encargado. Los grupos reservados no se muestran.
CREATE OR ALTER PROCEDURE app.PR_Grupos_Portal
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 RETURN;

    SELECT g.Gru_Id, g.Gru_Nombre, g.Gru_Tipo, a.Ani_Anio, m.Gmi_Papel, m.Gmi_FechaAlta, m.Gmi_FechaBaja,
           ISNULL(app.FN_Grupos_Nombre(e.Per_Id), N'Sin responsable') AS Responsable,
           g.Gru_Horario, g.Gru_Lugar, g.Gru_Descripcion, g.Gru_EsActivo
    FROM app.tbGruposMiembros m
    JOIN app.tbGruposActividades g ON g.Gru_Id = m.Gru_Id AND g.Gru_EsEliminado = 0 AND g.Gru_Restringido = 0
    JOIN app.tbAnioLectivo a ON a.Ani_Id = g.Ani_Id
    LEFT JOIN app.tbEmpleados e ON e.Emp_Id = g.Emp_Id
    WHERE m.Alu_Id = @Alu_Id
    ORDER BY CASE WHEN m.Gmi_FechaBaja IS NULL THEN 0 ELSE 1 END, a.Ani_Anio DESC, g.Gru_Nombre;
END
GO

/* ---------------------------------------------------------------- Escrituras (devuelven { Id, Estado }) */

-- Crear (@Gru_Id NULL) o editar un grupo.
CREATE OR ALTER PROCEDURE app.PR_Grupos_Guardar
    @Gru_Id               int = NULL,
    @Ani_Id               int,
    @Gru_Tipo             varchar(10),
    @Gru_Nombre           nvarchar(100),
    @Gru_Descripcion      nvarchar(500) = NULL,
    @Emp_Id               int = NULL,
    @Gru_Horario          nvarchar(150) = NULL,
    @Gru_Lugar            nvarchar(100) = NULL,
    @Gru_Cupo             int = NULL,
    @Gru_Restringido      bit = 0,
    @Gru_EsActivo         bit = 1,
    @Gru_ReglaReprobadas  bit = 0,
    @Gru_ReglaPromedioMin decimal(5,2) = NULL,
    @Gru_ReglaDisciplina  bit = 0,
    @UsuId                int = NULL,
    @PuedeEditar          bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0
        THROW 50080, N'No tiene permiso para crear o editar grupos.', 1;

    SET @Gru_Nombre      = LTRIM(RTRIM(ISNULL(@Gru_Nombre, N'')));
    SET @Gru_Descripcion = NULLIF(LTRIM(RTRIM(ISNULL(@Gru_Descripcion, N''))), N'');
    SET @Gru_Horario     = NULLIF(LTRIM(RTRIM(ISNULL(@Gru_Horario, N''))), N'');
    SET @Gru_Lugar       = NULLIF(LTRIM(RTRIM(ISNULL(@Gru_Lugar, N''))), N'');
    IF @Gru_Nombre = N''                                      THROW 50081, N'Escriba el nombre del grupo.', 1;
    IF @Gru_Tipo NOT IN ('club','deporte','arte','comite','otro') THROW 50082, N'Elija el tipo de grupo.', 1;
    IF @Emp_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM app.tbEmpleados WHERE Emp_Id = @Emp_Id)
        THROW 50083, N'El responsable elegido ya no existe.', 1;
    IF @Gru_Cupo IS NOT NULL AND @Gru_Cupo <= 0 THROW 50084, N'El cupo debe ser mayor que cero (o déjelo vacío si no hay límite).', 1;
    IF @Gru_ReglaPromedioMin IS NOT NULL AND (@Gru_ReglaPromedioMin <= 0 OR @Gru_ReglaPromedioMin > 100)
        THROW 50085, N'El promedio mínimo debe estar entre 1 y 100.', 1;

    DECLARE @Estado tinyint;
    IF @Gru_Id IS NOT NULL
    BEGIN
        SELECT @Ani_Id = g.Ani_Id FROM app.tbGruposActividades g WHERE g.Gru_Id = @Gru_Id AND g.Gru_EsEliminado = 0;
        IF @@ROWCOUNT = 0 THROW 50086, N'Ese grupo ya no existe.', 1;
    END
    SELECT @Estado = a.Ani_Estado FROM app.tbAnioLectivo a WHERE a.Ani_Id = @Ani_Id AND a.Ani_EsEliminado = 0;
    IF @Estado IS NULL THROW 50087, N'Elija el año lectivo.', 1;
    IF @Estado >= 5 THROW 50088, N'Ese año lectivo ya está cerrado: no se pueden crear ni editar sus grupos.', 1;

    IF @Gru_Id IS NOT NULL AND @Gru_Cupo IS NOT NULL
       AND (SELECT COUNT(*) FROM app.tbGruposMiembros m WHERE m.Gru_Id = @Gru_Id AND m.Gmi_FechaBaja IS NULL) > @Gru_Cupo
        THROW 50084, N'El cupo es menor que los miembros que ya tiene el grupo.', 1;

    BEGIN TRY
        IF @Gru_Id IS NULL
        BEGIN
            INSERT INTO app.tbGruposActividades
                (Ani_Id, Gru_Tipo, Gru_Nombre, Gru_Descripcion, Emp_Id, Gru_Horario, Gru_Lugar, Gru_Cupo, Gru_Restringido, Gru_EsActivo,
                 Gru_ReglaReprobadas, Gru_ReglaPromedioMin, Gru_ReglaDisciplina, Gru_UsuarioRegistra)
            VALUES
                (@Ani_Id, @Gru_Tipo, @Gru_Nombre, @Gru_Descripcion, @Emp_Id, @Gru_Horario, @Gru_Lugar, @Gru_Cupo, ISNULL(@Gru_Restringido, 0), ISNULL(@Gru_EsActivo, 1),
                 ISNULL(@Gru_ReglaReprobadas, 0), @Gru_ReglaPromedioMin, ISNULL(@Gru_ReglaDisciplina, 0), @UsuId);
            SET @Gru_Id = SCOPE_IDENTITY();
        END
        ELSE
            UPDATE app.tbGruposActividades
            SET Gru_Tipo = @Gru_Tipo, Gru_Nombre = @Gru_Nombre, Gru_Descripcion = @Gru_Descripcion, Emp_Id = @Emp_Id,
                Gru_Horario = @Gru_Horario, Gru_Lugar = @Gru_Lugar, Gru_Cupo = @Gru_Cupo, Gru_Restringido = ISNULL(@Gru_Restringido, 0),
                Gru_EsActivo = ISNULL(@Gru_EsActivo, 1), Gru_ReglaReprobadas = ISNULL(@Gru_ReglaReprobadas, 0),
                Gru_ReglaPromedioMin = @Gru_ReglaPromedioMin, Gru_ReglaDisciplina = ISNULL(@Gru_ReglaDisciplina, 0),
                Gru_UsuarioModifica = @UsuId, Gru_FechaModifica = app.FN_AhoraHonduras()
            WHERE Gru_Id = @Gru_Id;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() IN (2601, 2627)
            THROW 50089, N'Ya hay un grupo con ese nombre este año.', 1;
        THROW;
    END CATCH;

    SELECT @Gru_Id AS Id, CAST('guardado' AS varchar(15)) AS Estado;
END
GO

-- Borrar un grupo: solo si nunca tuvo miembros. Con historial se cierra (activo = 0).
CREATE OR ALTER PROCEDURE app.PR_Grupos_Eliminar
    @Gru_Id      int,
    @UsuId       int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 THROW 50080, N'No tiene permiso para borrar grupos.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbGruposActividades WHERE Gru_Id = @Gru_Id AND Gru_EsEliminado = 0)
        THROW 50086, N'Ese grupo ya no existe.', 1;
    IF EXISTS (SELECT 1 FROM app.tbGruposMiembros WHERE Gru_Id = @Gru_Id)
        THROW 50091, N'Este grupo tiene o tuvo miembros. Ciérrelo (inactivo) para conservar el historial.', 1;

    UPDATE app.tbGruposActividades
    SET Gru_EsEliminado = 1, Gru_UsuarioModifica = @UsuId, Gru_FechaModifica = app.FN_AhoraHonduras()
    WHERE Gru_Id = @Gru_Id;

    SELECT @Gru_Id AS Id, CAST('borrado' AS varchar(15)) AS Estado;
END
GO

-- Copiar los grupos activos de un año al siguiente (sin miembros). Los que ya existen con ese nombre se omiten.
CREATE OR ALTER PROCEDURE app.PR_Grupos_Copiar
    @Ani_Origen  int,
    @Ani_Destino int,
    @UsuId       int = NULL,
    @PuedeEditar bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF ISNULL(@PuedeEditar, 0) = 0 THROW 50080, N'No tiene permiso para copiar grupos.', 1;
    IF @Ani_Origen = @Ani_Destino THROW 50092, N'Elija un año distinto al de origen.', 1;
    IF NOT EXISTS (SELECT 1 FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Origen AND Ani_EsEliminado = 0) THROW 50087, N'Elija el año de origen.', 1;
    DECLARE @Estado tinyint = (SELECT Ani_Estado FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Destino AND Ani_EsEliminado = 0);
    IF @Estado IS NULL THROW 50087, N'Elija el año de destino.', 1;
    IF @Estado >= 5 THROW 50088, N'El año de destino ya está cerrado.', 1;

    DECLARE @Candidatos int = (SELECT COUNT(*) FROM app.tbGruposActividades WHERE Ani_Id = @Ani_Origen AND Gru_EsEliminado = 0 AND Gru_EsActivo = 1);
    IF @Candidatos = 0 THROW 50093, N'El año de origen no tiene grupos activos para copiar.', 1;

    DECLARE @Copiados int;
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT INTO app.tbGruposActividades
            (Ani_Id, Gru_Tipo, Gru_Nombre, Gru_Descripcion, Emp_Id, Gru_Horario, Gru_Lugar, Gru_Cupo, Gru_Restringido, Gru_EsActivo,
             Gru_ReglaReprobadas, Gru_ReglaPromedioMin, Gru_ReglaDisciplina, Gru_UsuarioRegistra)
        SELECT @Ani_Destino, o.Gru_Tipo, o.Gru_Nombre, o.Gru_Descripcion, o.Emp_Id, o.Gru_Horario, o.Gru_Lugar, o.Gru_Cupo, o.Gru_Restringido, 1,
               o.Gru_ReglaReprobadas, o.Gru_ReglaPromedioMin, o.Gru_ReglaDisciplina, @UsuId
        FROM app.tbGruposActividades o
        WHERE o.Ani_Id = @Ani_Origen AND o.Gru_EsEliminado = 0 AND o.Gru_EsActivo = 1
          AND NOT EXISTS (SELECT 1 FROM app.tbGruposActividades d WHERE d.Ani_Id = @Ani_Destino AND d.Gru_EsEliminado = 0 AND d.Gru_Nombre = o.Gru_Nombre);
        SET @Copiados = @@ROWCOUNT;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @Copiados AS Id, CAST('copiados' AS varchar(15)) AS Estado, @Candidatos - @Copiados AS Omitidos;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Grupos_AgregarMiembro
    @Gru_Id          int,
    @Alu_Id          int,
    @Gmi_Papel       varchar(10) = 'miembro',
    @Gmi_FechaAlta   date = NULL,
    @UsuId           int = NULL,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    IF app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) < 2
        THROW 50090, N'No tiene permiso para agregar miembros a este grupo.', 1;
    SET @Gmi_Papel = ISNULL(@Gmi_Papel, 'miembro');
    IF @Gmi_Papel NOT IN ('miembro','capitan','suplente','otro') THROW 50094, N'Elija el papel del alumno en el grupo.', 1;

    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    SET @Gmi_FechaAlta = ISNULL(@Gmi_FechaAlta, @Hoy);
    IF @Gmi_FechaAlta > @Hoy THROW 50095, N'El alumno no puede entrar a un grupo en una fecha que todavía no llega.', 1;
    IF @Gmi_FechaAlta < '2000-01-01' THROW 50095, N'La fecha de alta no es válida.', 1;

    DECLARE @Activo bit, @Cupo int, @Estado tinyint, @Lock int;
    SELECT @Activo = g.Gru_EsActivo, @Cupo = g.Gru_Cupo, @Estado = a.Ani_Estado
    FROM app.tbGruposActividades g JOIN app.tbAnioLectivo a ON a.Ani_Id = g.Ani_Id WHERE g.Gru_Id = @Gru_Id;
    IF @Activo = 0 THROW 50096, N'Este grupo está cerrado. Ábralo de nuevo antes de agregar alumnos.', 1;
    IF @Estado >= 5 THROW 50088, N'El año de este grupo ya está cerrado.', 1;

    DECLARE @EstAlu int = (SELECT Est_Id FROM app.tbAlumnos WHERE Alu_Id = @Alu_Id);
    IF @EstAlu IS NULL THROW 50097, N'Ese alumno no existe.', 1;
    IF @EstAlu NOT IN (1, 2) THROW 50097, N'Ese alumno ya no asiste al colegio.', 1;

    DECLARE @Gmi_Id int;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC @Lock = sp_getapplock @Resource = N'grupo-miembros', @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 10000;
        IF @Lock < 0 THROW 50098, N'Otra persona está cambiando este grupo. Intente de nuevo.', 1;

        IF EXISTS (SELECT 1 FROM app.tbGruposMiembros WHERE Gru_Id = @Gru_Id AND Alu_Id = @Alu_Id AND Gmi_FechaBaja IS NULL)
            THROW 50099, N'Ese alumno ya está en el grupo.', 1;
        IF @Cupo IS NOT NULL AND (SELECT COUNT(*) FROM app.tbGruposMiembros WHERE Gru_Id = @Gru_Id AND Gmi_FechaBaja IS NULL) >= @Cupo
            THROW 50098, N'El grupo ya llegó a su cupo.', 1;

        INSERT INTO app.tbGruposMiembros (Gru_Id, Alu_Id, Gmi_Papel, Gmi_FechaAlta, Gmi_UsuarioRegistra)
        VALUES (@Gru_Id, @Alu_Id, @Gmi_Papel, @Gmi_FechaAlta, @UsuId);
        SET @Gmi_Id = SCOPE_IDENTITY();
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF ERROR_NUMBER() IN (2601, 2627) THROW 50099, N'Ese alumno ya está en el grupo.', 1;
        THROW;
    END CATCH;

    SELECT @Gmi_Id AS Id, CAST('agregado' AS varchar(15)) AS Estado;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Grupos_CambiarPapel
    @Gmi_Id          int,
    @Gmi_Papel       varchar(10),
    @UsuId           int = NULL,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Gru_Id int = (SELECT Gru_Id FROM app.tbGruposMiembros WHERE Gmi_Id = @Gmi_Id AND Gmi_FechaBaja IS NULL);
    IF @Gru_Id IS NULL THROW 50091, N'Ese alumno ya salió del grupo.', 1;
    IF app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) < 2
        THROW 50090, N'No tiene permiso para cambiar los miembros de este grupo.', 1;
    IF ISNULL(@Gmi_Papel, '') NOT IN ('miembro','capitan','suplente','otro') THROW 50094, N'Elija el papel del alumno en el grupo.', 1;

    UPDATE app.tbGruposMiembros
    SET Gmi_Papel = @Gmi_Papel, Gmi_UsuarioModifica = @UsuId, Gmi_FechaModifica = app.FN_AhoraHonduras()
    WHERE Gmi_Id = @Gmi_Id;

    SELECT @Gmi_Id AS Id, CAST('cambiado' AS varchar(15)) AS Estado;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Grupos_QuitarMiembro
    @Gmi_Id          int,
    @Gmi_FechaBaja   date = NULL,
    @Motivo          nvarchar(300) = NULL,
    @UsuId           int = NULL,
    @EmpId           int = NULL,
    @PuedeEditar     bit = 0,
    @PuedeMiembros   bit = 0,
    @VerRestringidos bit = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Gru_Id int, @Alta date;
    SELECT @Gru_Id = Gru_Id, @Alta = Gmi_FechaAlta FROM app.tbGruposMiembros WHERE Gmi_Id = @Gmi_Id AND Gmi_FechaBaja IS NULL;
    IF @Gru_Id IS NULL THROW 50091, N'Ese alumno ya salió del grupo.', 1;
    IF app.FN_Grupos_Alcance(@Gru_Id, @EmpId, @PuedeEditar, @PuedeMiembros, @VerRestringidos) < 2
        THROW 50090, N'No tiene permiso para cambiar los miembros de este grupo.', 1;

    DECLARE @Hoy date = CAST(app.FN_AhoraHonduras() AS date);
    SET @Gmi_FechaBaja = ISNULL(@Gmi_FechaBaja, @Hoy);
    SET @Motivo = NULLIF(LTRIM(RTRIM(ISNULL(@Motivo, N''))), N'');
    IF @Gmi_FechaBaja > @Hoy THROW 50095, N'La baja no puede ser en una fecha que todavía no llega.', 1;
    IF @Gmi_FechaBaja < @Alta THROW 50095, N'La baja no puede ser anterior a la fecha de alta.', 1;

    UPDATE app.tbGruposMiembros
    SET Gmi_FechaBaja = @Gmi_FechaBaja, Gmi_MotivoBaja = @Motivo, Gmi_UsuarioModifica = @UsuId, Gmi_FechaModifica = app.FN_AhoraHonduras()
    WHERE Gmi_Id = @Gmi_Id AND Gmi_FechaBaja IS NULL;

    SELECT @Gmi_Id AS Id, CAST('quitado' AS varchar(15)) AS Estado;
END
GO

/* ---------------------------------------------------------------- Pantallas y permisos */
--   Grupos y actividades          = la pantalla (admin, director, secretaria, Docente). Sin ninguno de los
--                                   permisos de abajo, el docente solo ve los grupos que dirige.
--   Editar grupos y actividades   = crear, editar, cerrar, borrar y copiar grupos (admin, director)
--   Gestionar miembros de grupos  = agregar y quitar alumnos de cualquier grupo (admin, director, secretaria);
--                                   el docente responsable lo hace en los suyos sin este permiso
--   Ver grupos restringidos       = leer grupos reservados (admin, director); el responsable ve los suyos
-- El encargado ve las actividades de su hijo con "Portal de padres" (sin pantalla nueva).
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Grupos y actividades',         N'|admin|director|secretaria|docente|'),
    (N'Editar grupos y actividades',  N'|admin|director|'),
    (N'Gestionar miembros de grupos', N'|admin|director|secretaria|'),
    (N'Ver grupos restringidos',      N'|admin|director|');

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
