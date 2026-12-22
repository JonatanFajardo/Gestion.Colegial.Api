/* =============================================================================
   113 · Docentes que no han pasado lista   (requiere 060, 061, 063, 073 y 080)
   (espejo de RosarioSIS Attendance/TeacherCompletion: quién ya completó el pase de lista y quién no)

   - app.PR_ReporteDocentes_PaseLista: una fila por clase y día del rango (lunes a viernes, hasta hoy):
       docente responsable, sección, materia, hora y si pasó lista o no.
       · Responsable = el suplente si la clase tiene una sustitución asignada ese día; si no, el titular.
       · Solo cuentan los días con clase: no entran fines de semana, ni feriados y cierres publicados
         del calendario escolar (los mismos que ya descuenta el Reporte de asistencia).
       · Pasó = hay al menos un registro de asistencia de esa clase ese día.
       · Estados: paso | no_paso | ausente (el docente tiene vacaciones, incapacidad o permiso y nadie lo cubre)
         | pendiente (la clase de hoy todavía no empieza).
       · Una clase de una sección sin alumnos matriculados no cuenta (no hay a quién pasarle lista).
   - app.PR_ReporteDocentes_Docentes: docentes con clases en el año (para el filtro).
   Solo lectura. Se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE app.PR_ReporteDocentes_PaseLista
    @Desde  date,
    @Hasta  date,
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sea_Id int = NULL,
    @Emp_Id int = NULL,
    @Estado varchar(10) = NULL      -- paso | no_paso | ausente | pendiente (NULL = todos)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Ahora datetime = app.FN_AhoraHonduras();
    DECLARE @Hoy date = CAST(@Ahora AS date);
    DECLARE @MinAhora int = DATEPART(HOUR, @Ahora) * 60 + DATEPART(MINUTE, @Ahora);

    IF @Hasta > @Hoy SET @Hasta = @Hoy;
    IF @Desde < DATEADD(DAY, -99, @Hasta) SET @Desde = DATEADD(DAY, -99, @Hasta);   -- tope de 100 días
    IF @Hasta < @Desde RETURN;

    CREATE TABLE #dias (Fecha date NOT NULL PRIMARY KEY);
    INSERT INTO #dias (Fecha)
    SELECT DATEADD(DAY, v.n, @Desde)
    FROM (SELECT TOP (DATEDIFF(DAY, @Desde, @Hasta) + 1) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
          FROM sys.all_objects) v
    WHERE DATEDIFF(DAY, '19000101', DATEADD(DAY, v.n, @Desde)) % 7 < 5;   -- 1900-01-01 fue lunes

    -- Clases del horario que rigen cada día.
    CREATE TABLE #cl (Fecha date NOT NULL, Hor_Id int NOT NULL, Emp_Id int NULL, MinInicio int NULL, MinFin int NULL,
                      Materia nvarchar(150) NULL, Grado nvarchar(100) NULL, Seccion nvarchar(50) NULL,
                      Cun_Id int NULL, Sea_Id int NULL, Suplente int NULL);
    INSERT INTO #cl (Fecha, Hor_Id, Emp_Id, MinInicio, MinFin, Materia, Grado, Seccion, Cun_Id, Sea_Id, Suplente)
    SELECT d.Fecha, c.Hor_Id, c.Emp_Id, c.MinInicio, c.MinFin, c.Materia, c.Grado, c.Seccion, c.Cun_Id,
           (SELECT TOP (1) sa.Sea_Id FROM app.FN_SeccionAnioDeHorario(c.Hor_Id, d.Fecha) sa),
           (SELECT TOP (1) s.Emp_IdSuplente FROM app.tbSustituciones s
            WHERE s.Hor_Id = c.Hor_Id AND s.Sus_Fecha = d.Fecha AND s.Sus_Estado = 'asignada' AND s.Sus_EsEliminado = 0)
    FROM #dias d
    CROSS APPLY app.FN_Sustitucion_ClasesDelDia(d.Fecha) c;

    -- Feriados y cierres publicados (por sección o de todo el colegio).
    DELETE c
    FROM #cl c
    WHERE EXISTS (SELECT 1 FROM app.FN_CierreDelDia(c.Fecha, c.Sea_Id) z);

    -- Docentes que no están ese día (vacaciones, incapacidad, permiso, ausencia marcada).
    CREATE TABLE #aus (Fecha date NOT NULL, Emp_Id int NOT NULL, Origen varchar(15) NULL);
    INSERT INTO #aus (Fecha, Emp_Id, Origen)
    SELECT d.Fecha, a.Emp_Id, a.Origen
    FROM #dias d
    CROSS APPLY app.FN_Sustitucion_Ausentes(d.Fecha) a;

    -- Registros de asistencia por clase y día.
    CREATE TABLE #reg (Fecha date NOT NULL, Hor_Id int NOT NULL, Registrados int NOT NULL, PRIMARY KEY (Fecha, Hor_Id));
    INSERT INTO #reg (Fecha, Hor_Id, Registrados)
    SELECT a.Asi_Fecha, a.Hor_Id, COUNT(DISTINCT a.Alu_Id)
    FROM app.tbAsistencia a
    WHERE a.Asi_EsEliminado = 0 AND a.Asi_Fecha BETWEEN @Desde AND @Hasta
    GROUP BY a.Asi_Fecha, a.Hor_Id;

    ;WITH x AS (
    SELECT c.Fecha, c.Hor_Id,
           r.Emp_Id,
           CAST(app.FN_Sustitucion_Nombre(r.Emp_Id) AS nvarchar(200)) AS Docente,
           CAST(CASE WHEN c.Suplente IS NOT NULL THEN app.FN_Sustitucion_Nombre(c.Emp_Id) END AS nvarchar(200)) AS Titular,
           CAST(CASE WHEN c.Suplente IS NOT NULL THEN 1 ELSE 0 END AS bit) AS EsSustitucion,
           c.Sea_Id,
           ne.Niv_Id,
           ne.Niv_Descripcion AS Nivel,
           c.Cun_Id,
           c.Grado,
           c.Seccion,
           c.Materia,
           CONVERT(char(5), DATEADD(MINUTE, ISNULL(c.MinInicio, 0), CAST('00:00' AS time)), 108) AS HoraInicio,
           CONVERT(char(5), DATEADD(MINUTE, ISNULL(c.MinFin, 0), CAST('00:00' AS time)), 108)    AS HoraFin,
           ISNULL(m.Esperados, 0)   AS Esperados,
           ISNULL(g.Registrados, 0) AS Registrados,
           CAST(CASE WHEN ISNULL(g.Registrados, 0) > 0 THEN 'paso'
                     WHEN au.Emp_Id IS NOT NULL THEN 'ausente'
                     WHEN c.Fecha = @Hoy AND ISNULL(c.MinInicio, 0) > @MinAhora THEN 'pendiente'
                     ELSE 'no_paso' END AS varchar(10)) AS Estado,
           CAST(CASE WHEN ISNULL(g.Registrados, 0) = 0 AND au.Emp_Id IS NOT NULL
                     THEN app.FN_Sustitucion_OrigenTexto(au.Origen) END AS nvarchar(40)) AS Motivo
    FROM #cl c
    CROSS APPLY (SELECT ISNULL(c.Suplente, c.Emp_Id) AS Emp_Id) r
    LEFT JOIN app.tbCursosNiveles cn      ON cn.Cun_Id = c.Cun_Id
    LEFT JOIN app.tbNivelesEducativos ne  ON ne.Niv_Id = cn.Niv_Id
    LEFT JOIN #reg g                      ON g.Fecha = c.Fecha AND g.Hor_Id = c.Hor_Id
    LEFT JOIN #aus au                     ON au.Fecha = c.Fecha AND au.Emp_Id = r.Emp_Id
    OUTER APPLY (SELECT COUNT(*) AS Esperados
                 FROM app.tbMatriculaAnio x
                 WHERE x.Sea_Id = c.Sea_Id AND x.Mta_EsEliminado = 0 AND x.Mta_Estado <> 4) m
    WHERE r.Emp_Id IS NOT NULL
      AND (ISNULL(m.Esperados, 0) > 0 OR ISNULL(g.Registrados, 0) > 0)
      AND (@Emp_Id IS NULL OR r.Emp_Id = @Emp_Id)
      AND (@Sea_Id IS NULL OR c.Sea_Id = @Sea_Id)
      AND (@Cun_Id IS NULL OR c.Cun_Id = @Cun_Id)
      AND (@Niv_Id IS NULL OR cn.Niv_Id = @Niv_Id)
    )
    SELECT * FROM x
    WHERE @Estado IS NULL OR x.Estado = @Estado
    ORDER BY x.Fecha DESC, x.Docente, x.HoraInicio;
END
GO

CREATE OR ALTER PROCEDURE app.PR_ReporteDocentes_Docentes
    @Anio int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT d.Emp_Id, d.Nombre
    FROM app.FN_Sustitucion_Docentes(@Anio) d
    WHERE EXISTS (SELECT 1 FROM app.tbHorarios h
                  WHERE h.Emp_Id = d.Emp_Id AND h.Hor_EsEliminado = 0 AND h.Hor_Año = @Anio)
    ORDER BY d.Nombre;
END
GO

-- Resumen por docente del mismo reporte (una fila por docente): clases, cuántas pasaron lista y cuántas no.
CREATE OR ALTER PROCEDURE app.PR_ReporteDocentes_Resumen
    @Desde  date,
    @Hasta  date,
    @Niv_Id int = NULL,
    @Cun_Id int = NULL,
    @Sea_Id int = NULL,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #x (Fecha date, Hor_Id int, Emp_Id int, Docente nvarchar(200), Titular nvarchar(200), EsSustitucion bit,
                     Sea_Id int, Niv_Id int, Nivel nvarchar(100), Cun_Id int, Grado nvarchar(100), Seccion nvarchar(50),
                     Materia nvarchar(150), HoraInicio char(5), HoraFin char(5), Esperados int, Registrados int,
                     Estado varchar(10), Motivo nvarchar(40));
    INSERT INTO #x EXEC app.PR_ReporteDocentes_PaseLista @Desde, @Hasta, @Niv_Id, @Cun_Id, @Sea_Id, @Emp_Id, NULL;

    SELECT Emp_Id, MAX(Docente) AS Docente,
           COUNT(*) AS Clases,
           SUM(CASE WHEN Estado = 'paso'      THEN 1 ELSE 0 END) AS Pasaron,
           SUM(CASE WHEN Estado = 'no_paso'   THEN 1 ELSE 0 END) AS NoPasaron,
           SUM(CASE WHEN Estado = 'ausente'   THEN 1 ELSE 0 END) AS Ausentes,
           SUM(CASE WHEN Estado = 'pendiente' THEN 1 ELSE 0 END) AS Pendientes
    FROM #x
    GROUP BY Emp_Id
    ORDER BY SUM(CASE WHEN Estado = 'no_paso' THEN 1 ELSE 0 END) DESC, MAX(Docente);
END
GO
