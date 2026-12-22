/* =============================================================================
   114 · Reportes de notas para Dirección   (requiere 065, 075, 089 y 063)
   (espejo de RosarioSIS Grades/AnomalousGrades, GPARankList, GradeBreakdown, ProgressReports y ReportCards)

   - app.PR_ReporteNotas_Raras: notas raras de un parcial (año + semestre + parcial):
       fuera_rango  nota menor que 0 o mayor que el máximo de la Escala de notas;
       cero         nota 0;
       salto        cambia 30 puntos o más contra el parcial anterior de la misma materia;
       sin_variacion toda la materia de una sección (8 alumnos o más) tiene exactamente la misma nota.
     Las notas FALTANTES ya las da app.PR_CierresParcial_Faltantes (Cierre de parciales).
   - app.PR_Ranking_Promedios: puesto por sección y por grado según el promedio de las notas del año
     (o de un semestre / parcial). Los que empatan comparten puesto. Alumnos con matrícula del año
     que no están retirados y tienen al menos una nota.
   - app.PR_Ranking_Desglose: cuántos alumnos (por promedio) y cuántas notas caen en cada rango de la Escala.
   - app.PR_Progreso_Seccion: informe de progreso a mitad de parcial: por alumno y materia, la nota
     acumulada con las actividades ya calificadas (cuaderno de notas, script 089), la nota ya guardada
     y el detalle de actividades. Indica si el parcial está publicado (si no, es provisional).
   - app.PR_Reporte_Secciones y app.PR_Reporte_AlumnosSeccion: secciones del año con su número de
     alumnos y alumnos de una sección (boletines en lote, actas).
   Solo lectura. Se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ───────────────────────── Secciones y alumnos ───────────────────────── */

CREATE OR ALTER PROCEDURE app.PR_Reporte_Secciones
    @Ani_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT s.Sea_Id, s.Seccion, s.Niv_Id, s.Nivel, s.Cun_Id, s.Grado,
           ISNULL(cn.Cun_Orden, 0) AS GradoOrden,
           (SELECT COUNT(*) FROM app.tbMatriculaAnio m
            WHERE m.Sea_Id = s.Sea_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4) AS Alumnos
    FROM app.FN_SeccionesAsistencia(@Ani_Id, NULL) s
    LEFT JOIN app.tbCursosNiveles cn ON cn.Cun_Id = s.Cun_Id
    ORDER BY s.Niv_Id, ISNULL(cn.Cun_Orden, 0), s.Cun_Id, s.Seccion;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Reporte_AlumnosSeccion
    @Sea_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT al.Alu_Id,
           CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                          NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(250)) AS Alumno,
           p.Per_Identidad AS Identidad
    FROM (SELECT DISTINCT m.Alu_Id FROM app.tbMatriculaAnio m
          WHERE m.Sea_Id = @Sea_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4) x
    JOIN app.tbAlumnos al ON al.Alu_Id = x.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = al.Per_Id
    ORDER BY p.Per_ApellidoPaterno, p.Per_ApellidoMaterno, p.Per_PrimerNombre;
END
GO

/* ───────────────────────── Notas raras ───────────────────────── */

CREATE OR ALTER PROCEDURE app.PR_ReporteNotas_Raras
    @Anio   int,
    @Sem_Id int,
    @Pac_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Max int = ISNULL((SELECT MAX(Esc_NotaHasta) FROM app.tbEscalaNotas WHERE Esc_EsEliminado = 0), 100);
    IF @Max < 100 SET @Max = 100;

    -- Una nota por alumno, materia y período (si hubiera repetidas, la más alta).
    CREATE TABLE #n (Alu_Id int NOT NULL, Mat_Id int NOT NULL, Sem_Id int NOT NULL, Pac_Id int NOT NULL, Nota int NOT NULL, Orden int NOT NULL,
                     Anterior int NULL);
    INSERT INTO #n (Alu_Id, Mat_Id, Sem_Id, Pac_Id, Nota, Orden)
    SELECT n.Alu_Id, n.Mat_Id, n.Sem_Id, n.Pac_Id, MAX(n.Not_Nota), n.Sem_Id * 10 + n.Pac_Id
    FROM app.tbNotas n
    WHERE n.Not_Año >= DATEFROMPARTS(@Anio, 1, 1) AND n.Not_Año < DATEFROMPARTS(@Anio + 1, 1, 1)
      AND n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
    GROUP BY n.Alu_Id, n.Mat_Id, n.Sem_Id, n.Pac_Id;

    UPDATE a SET Anterior = x.Nota
    FROM #n a
    CROSS APPLY (SELECT TOP (1) b.Nota FROM #n b
                 WHERE b.Alu_Id = a.Alu_Id AND b.Mat_Id = a.Mat_Id AND b.Orden < a.Orden
                 ORDER BY b.Orden DESC) x
    WHERE a.Sem_Id = @Sem_Id AND a.Pac_Id = @Pac_Id;

    -- Grupo (sección + materia) con su docente para las filas.
    ;WITH al AS (
        SELECT a.Alu_Id, a.Cur_Id, a.Cun_Id, a.Sec_Id, a.Mda_Id FROM app.FN_CierresParcial_Alumnos(@Anio) a
    ), act AS (
        SELECT n.*, al.Cur_Id, al.Cun_Id, al.Sec_Id, al.Mda_Id
        FROM #n n JOIN al ON al.Alu_Id = n.Alu_Id
        WHERE n.Sem_Id = @Sem_Id AND n.Pac_Id = @Pac_Id
    ), grupos AS (
        SELECT Cur_Id, Cun_Id, Sec_Id, Mda_Id, Mat_Id, COUNT(*) AS Cuantos, MIN(Nota) AS Minimo, MAX(Nota) AS Maximo
        FROM act GROUP BY Cur_Id, Cun_Id, Sec_Id, Mda_Id, Mat_Id
    ), filas AS (
        SELECT CAST('fuera_rango' AS varchar(14)) AS Tipo, a.Alu_Id, a.Cur_Id, a.Cun_Id, a.Sec_Id, a.Mda_Id, a.Mat_Id, a.Nota, a.Anterior, CAST(1 AS int) AS Cuantos
        FROM act a WHERE a.Nota < 0 OR a.Nota > @Max
        UNION ALL
        SELECT 'cero', a.Alu_Id, a.Cur_Id, a.Cun_Id, a.Sec_Id, a.Mda_Id, a.Mat_Id, a.Nota, a.Anterior, 1
        FROM act a WHERE a.Nota = 0
        UNION ALL
        SELECT 'salto', a.Alu_Id, a.Cur_Id, a.Cun_Id, a.Sec_Id, a.Mda_Id, a.Mat_Id, a.Nota, a.Anterior, 1
        FROM act a WHERE a.Anterior IS NOT NULL AND ABS(a.Nota - a.Anterior) >= 30
        UNION ALL
        SELECT 'sin_variacion', NULL, g.Cur_Id, g.Cun_Id, g.Sec_Id, g.Mda_Id, g.Mat_Id, g.Minimo, NULL, g.Cuantos
        FROM grupos g WHERE g.Cuantos >= 8 AND g.Minimo = g.Maximo
    )
    SELECT f.Tipo,
           CAST(CASE f.Tipo
                WHEN 'fuera_rango'   THEN CONCAT(N'Nota ', f.Nota, N': fuera del rango 0 a ', @Max)
                WHEN 'cero'          THEN N'Nota 0: confirme si es real o si falta la nota'
                WHEN 'salto'         THEN CONCAT(N'Pasó de ', f.Anterior, N' a ', f.Nota, N' contra el parcial anterior')
                ELSE CONCAT(N'Los ', f.Cuantos, N' alumnos tienen ', f.Nota, N' en esta materia') END AS nvarchar(200)) AS Detalle,
           f.Alu_Id,
           CAST(CASE WHEN f.Alu_Id IS NULL THEN CONCAT(N'Toda la sección (', f.Cuantos, N' alumnos)')
                ELSE CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''),
                                     NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) END AS nvarchar(250)) AS Alumno,
           niv.Niv_Descripcion AS Nivel,
           cun.Cun_Descripcion AS Grado,
           ISNULL(cun.Cun_Orden, 0) AS GradoOrden,
           sec.Sec_Descripcion AS Seccion,
           mat.Mat_Nombre AS Materia,
           f.Nota,
           f.Anterior AS NotaAnterior,
           ISNULL(d.Docentes, N'Sin docente en el horario') AS Docentes
    FROM filas f
    LEFT JOIN app.tbAlumnos   al2 ON al2.Alu_Id = f.Alu_Id
    LEFT JOIN app.tbPersonas  p   ON p.Per_Id = al2.Per_Id
    LEFT JOIN app.tbCursos    cur ON cur.Cur_Id = f.Cur_Id
    LEFT JOIN app.tbNivelesEducativos niv ON niv.Niv_Id = cur.Niv_Id
    LEFT JOIN app.tbCursosNiveles cun ON cun.Cun_Id = f.Cun_Id
    LEFT JOIN app.tbSecciones sec ON sec.Sec_Id = f.Sec_Id
    LEFT JOIN app.tbMaterias  mat ON mat.Mat_Id = f.Mat_Id
    OUTER APPLY (
        SELECT STRING_AGG(x.Nombre, N', ') WITHIN GROUP (ORDER BY x.Nombre) AS Docentes
        FROM (SELECT DISTINCT app.FN_Sustitucion_Nombre(h.Emp_Id) AS Nombre
              FROM app.FN_CierresParcial_Horarios(@Anio, @Sem_Id) h
              WHERE h.Cur_Id = f.Cur_Id AND h.Cun_Id = f.Cun_Id AND h.Sec_Id = f.Sec_Id
                AND h.Mda_Id = f.Mda_Id AND h.Mat_Id = f.Mat_Id) x) d
    ORDER BY ISNULL(cun.Cun_Orden, 0), cun.Cun_Descripcion, sec.Sec_Descripcion, mat.Mat_Nombre, f.Tipo, Alumno;
END
GO

/* ───────────────────────── Ranking y desglose ───────────────────────── */

-- Promedio de cada alumno matriculado en el año (con los filtros de período) y su puesto.
CREATE OR ALTER FUNCTION app.FN_Ranking_Base (@Anio int, @Sem_Id int, @Pac_Id int)
RETURNS TABLE
AS
RETURN
    SELECT m.Alu_Id, sa.Sea_Id, sa.Niv_Id, sa.Cun_Id, sa.Sec_Id,
           CAST(AVG(CAST(n.Not_Nota AS decimal(6,2))) AS decimal(5,2)) AS Promedio,
           COUNT(*) AS Notas
    FROM (SELECT DISTINCT Alu_Id, Sea_Id FROM app.tbMatriculaAnio WHERE Mta_EsEliminado = 0 AND Mta_Estado <> 4) m
    JOIN app.tbSeccionesAnio sa ON sa.Sea_Id = m.Sea_Id AND sa.Sea_EsEliminado = 0
    JOIN app.tbAnioLectivo an   ON an.Ani_Id = sa.Ani_Id AND an.Ani_Anio = @Anio
    JOIN app.tbNotas n          ON n.Alu_Id = m.Alu_Id
                               AND n.Not_Año >= DATEFROMPARTS(@Anio, 1, 1) AND n.Not_Año < DATEFROMPARTS(@Anio + 1, 1, 1)
                               AND n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
                               AND (@Sem_Id IS NULL OR n.Sem_Id = @Sem_Id)
                               AND (@Pac_Id IS NULL OR n.Pac_Id = @Pac_Id)
    GROUP BY m.Alu_Id, sa.Sea_Id, sa.Niv_Id, sa.Cun_Id, sa.Sec_Id;
GO

CREATE OR ALTER PROCEDURE app.PR_Ranking_Promedios
    @Anio   int,
    @Sem_Id int = NULL,
    @Pac_Id int = NULL,
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sea_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    ;WITH r AS (
        SELECT b.*,
               CAST(RANK() OVER (PARTITION BY b.Sea_Id ORDER BY b.Promedio DESC) AS int)  AS PuestoSeccion,
               CAST(COUNT(*) OVER (PARTITION BY b.Sea_Id) AS int)                          AS TotalSeccion,
               CAST(RANK() OVER (PARTITION BY b.Cun_Id ORDER BY b.Promedio DESC) AS int)  AS PuestoGrado,
               CAST(COUNT(*) OVER (PARTITION BY b.Cun_Id) AS int)                          AS TotalGrado
        FROM app.FN_Ranking_Base(@Anio, @Sem_Id, @Pac_Id) b
    )
    SELECT r.Alu_Id,
           CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                          NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(250)) AS Alumno,
           p.Per_Identidad AS Identidad,
           r.Sea_Id, r.Niv_Id, ne.Niv_Descripcion AS Nivel,
           r.Cun_Id, cn.Cun_Descripcion AS Grado, ISNULL(cn.Cun_Orden, 0) AS GradoOrden,
           CAST(COALESCE(NULLIF(LTRIM(RTRIM(sa.Sea_Nombre)), N''), CONCAT_WS(N' ', cn.Cun_Descripcion, sec.Sec_Descripcion)) AS nvarchar(150)) AS Seccion,
           r.Promedio, r.Notas,
           app.FN_EscalaConcepto(r.Promedio) AS Concepto,
           r.PuestoSeccion, r.TotalSeccion, r.PuestoGrado, r.TotalGrado
    FROM r
    JOIN app.tbAlumnos al  ON al.Alu_Id = r.Alu_Id
    JOIN app.tbPersonas p  ON p.Per_Id = al.Per_Id
    LEFT JOIN app.tbNivelesEducativos ne ON ne.Niv_Id = r.Niv_Id
    LEFT JOIN app.tbCursosNiveles cn     ON cn.Cun_Id = r.Cun_Id
    LEFT JOIN app.tbSecciones sec        ON sec.Sec_Id = r.Sec_Id
    LEFT JOIN app.tbSeccionesAnio sa     ON sa.Sea_Id = r.Sea_Id
    WHERE (@Niv_Id IS NULL OR r.Niv_Id = @Niv_Id)
      AND (@Cun_Id IS NULL OR r.Cun_Id = @Cun_Id)
      AND (@Sea_Id IS NULL OR r.Sea_Id = @Sea_Id)
    ORDER BY r.Niv_Id, ISNULL(cn.Cun_Orden, 0), r.Cun_Id, r.Sea_Id, r.PuestoSeccion, Alumno;
END
GO

CREATE OR ALTER PROCEDURE app.PR_Ranking_Desglose
    @Anio   int,
    @Sem_Id int = NULL,
    @Pac_Id int = NULL,
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sea_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    ;WITH b AS (
        SELECT * FROM app.FN_Ranking_Base(@Anio, @Sem_Id, @Pac_Id)
        WHERE (@Niv_Id IS NULL OR Niv_Id = @Niv_Id) AND (@Cun_Id IS NULL OR Cun_Id = @Cun_Id) AND (@Sea_Id IS NULL OR Sea_Id = @Sea_Id)
    ), alu AS (
        SELECT app.FN_EscalaConcepto(b.Promedio) AS Concepto, COUNT(*) AS Alumnos FROM b GROUP BY app.FN_EscalaConcepto(b.Promedio)
    ), nts AS (
        SELECT app.FN_EscalaConcepto(CAST(n.Not_Nota AS decimal(5,2))) AS Concepto, COUNT(*) AS Notas
        FROM b
        JOIN app.tbNotas n ON n.Alu_Id = b.Alu_Id
                          AND n.Not_Año >= DATEFROMPARTS(@Anio, 1, 1) AND n.Not_Año < DATEFROMPARTS(@Anio + 1, 1, 1)
                          AND n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
                          AND (@Sem_Id IS NULL OR n.Sem_Id = @Sem_Id) AND (@Pac_Id IS NULL OR n.Pac_Id = @Pac_Id)
        GROUP BY app.FN_EscalaConcepto(CAST(n.Not_Nota AS decimal(5,2)))
    )
    SELECT e.Esc_Id, e.Esc_Concepto AS Concepto, e.Esc_Abreviatura AS Abreviatura,
           e.Esc_NotaDesde AS Desde, e.Esc_NotaHasta AS Hasta, e.Esc_Aprueba AS Aprueba,
           ISNULL(a.Alumnos, 0) AS Alumnos, ISNULL(t.Notas, 0) AS Notas
    FROM app.tbEscalaNotas e
    LEFT JOIN alu a ON a.Concepto = e.Esc_Concepto
    LEFT JOIN nts t ON t.Concepto = e.Esc_Concepto
    WHERE e.Esc_EsEliminado = 0
    ORDER BY e.Esc_NotaDesde DESC;
END
GO

/* ───────────────────────── Informe de progreso ───────────────────────── */

CREATE OR ALTER PROCEDURE app.PR_Progreso_Seccion
    @Anio   int,
    @Sem_Id int,
    @Pac_Id int,
    @Sea_Id int,
    @Alu_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Sec_Id int, @Cun_Id int, @Mda_Id int;
    SELECT @Sec_Id = Sec_Id, @Cun_Id = Cun_Id, @Mda_Id = Mda_Id FROM app.tbSeccionesAnio WHERE Sea_Id = @Sea_Id;

    DECLARE @Estado varchar(10) = ISNULL((SELECT Cpa_Estado FROM app.tbCierresParcial WHERE Cpa_Anio = @Anio AND Sem_Id = @Sem_Id AND Pac_Id = @Pac_Id), 'abierto');
    DECLARE @Publicado bit = ISNULL((SELECT Cpa_Publicado FROM app.tbCierresParcial WHERE Cpa_Anio = @Anio AND Sem_Id = @Sem_Id AND Pac_Id = @Pac_Id), 0);

    -- Alumnos de la sección en el año.
    SELECT DISTINCT m.Alu_Id, al.Cur_Id
    INTO #alu
    FROM app.tbMatriculaAnio m
    JOIN app.tbAlumnos al ON al.Alu_Id = m.Alu_Id
    WHERE m.Sea_Id = @Sea_Id AND m.Mta_EsEliminado = 0 AND m.Mta_Estado <> 4
      AND (@Alu_Id IS NULL OR m.Alu_Id = @Alu_Id);

    -- Materias de la sección (según el horario del año/semestre) con su cuaderno, si ya existe.
    SELECT DISTINCT h.Cur_Id, h.Mat_Id INTO #mat
    FROM app.FN_CierresParcial_Horarios(@Anio, @Sem_Id) h
    WHERE h.Cun_Id = @Cun_Id AND h.Sec_Id = @Sec_Id AND h.Mda_Id = @Mda_Id;

    SELECT mt.Cur_Id, mt.Mat_Id, cv.Cev_Id
    INTO #cev
    FROM #mat mt
    LEFT JOIN app.tbCuadernosEvaluacion cv
           ON cv.Cev_Anio = @Anio AND cv.Sem_Id = @Sem_Id AND cv.Pac_Id = @Pac_Id
          AND cv.Sec_Id = @Sec_Id AND cv.Cun_Id = @Cun_Id AND cv.Mat_Id = mt.Mat_Id AND cv.Cur_Id = mt.Cur_Id;

    CREATE TABLE #calc (Cev_Id int NOT NULL, Alu_Id int NOT NULL, Nota decimal(6,2) NULL);
    INSERT INTO #calc (Cev_Id, Alu_Id, Nota)
    SELECT c.Cev_Id, f.Alu_Id, f.Nota
    FROM (SELECT DISTINCT Cev_Id FROM #cev WHERE Cev_Id IS NOT NULL) c
    CROSS APPLY app.FN_Evaluacion_Calculo(c.Cev_Id) f;

    SELECT a.Alu_Id,
           CAST(CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                          NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS nvarchar(250)) AS Alumno,
           p.Per_Identidad AS Identidad,
           c.Mat_Id,
           mt.Mat_Nombre AS Materia,
           cc.Nota AS NotaAcumulada,
           ng.Nota AS NotaGuardada,
           ac.Act_Id,
           ac.Act_Nombre AS Actividad,
           ct.Cet_Nombre AS Tipo,
           ac.Act_Fecha AS Fecha,
           ac.Act_PuntosMax AS PuntosMax,
           ac.Act_NoCuenta AS NoCuenta,
           ISNULL(pu.Acp_Estado, CASE WHEN ac.Act_Id IS NULL THEN NULL ELSE 'vacio' END) AS Estado,
           pu.Acp_Puntos AS Puntos,
           @Estado AS EstadoParcial,
           @Publicado AS Publicado
    FROM #alu a
    JOIN app.tbAlumnos al ON al.Alu_Id = a.Alu_Id
    JOIN app.tbPersonas p ON p.Per_Id = al.Per_Id
    JOIN #cev c ON c.Cur_Id = a.Cur_Id
    JOIN app.tbMaterias mt ON mt.Mat_Id = c.Mat_Id
    LEFT JOIN #calc cc ON cc.Cev_Id = c.Cev_Id AND cc.Alu_Id = a.Alu_Id
    OUTER APPLY (SELECT TOP (1) CAST(n.Not_Nota AS decimal(6,2)) AS Nota
                 FROM app.tbNotas n
                 WHERE n.Alu_Id = a.Alu_Id AND n.Mat_Id = c.Mat_Id AND n.Sem_Id = @Sem_Id AND n.Pac_Id = @Pac_Id
                   AND n.Not_Año >= DATEFROMPARTS(@Anio, 1, 1) AND n.Not_Año < DATEFROMPARTS(@Anio + 1, 1, 1)
                   AND n.Not_EsEliminado = 0 AND n.Not_EsActivo = 1
                 ORDER BY n.Not_Id DESC) ng
    LEFT JOIN app.tbActividadesEvaluacion ac ON ac.Cev_Id = c.Cev_Id AND ac.Act_EsEliminado = 0
    LEFT JOIN app.tbCuadernosEvaluacionTipos ct ON ct.Cet_Id = ac.Cet_Id
    LEFT JOIN app.tbActividadesPuntos pu ON pu.Act_Id = ac.Act_Id AND pu.Alu_Id = a.Alu_Id
    WHERE cc.Nota IS NOT NULL OR ng.Nota IS NOT NULL OR ac.Act_Id IS NOT NULL
    ORDER BY p.Per_ApellidoPaterno, p.Per_ApellidoMaterno, p.Per_PrimerNombre, a.Alu_Id, mt.Mat_Nombre, ac.Act_Orden, ac.Act_Id;
END
GO
