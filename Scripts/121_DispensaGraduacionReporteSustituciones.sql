/* =============================================================================
   121 · Dispensas de graduación con quién y cuándo + reporte de sustituciones por docente

   Graduación (espejo de Skuul "GraduationPlan")
   - Dispensar a un alumno de un requisito ya existe (script 096: app.tbExencionesGraduacion con motivo,
     usuario y fecha; cuenta como cumplido y sale "Eximido"). Aquí el avance del alumno
     (PR_Graduacion_AvanceAlumno) agrega EximidoPor y EximidoFecha para mostrarlos junto al motivo.
     No cambia ninguna columna existente; el portal de padres no los recibe.

   Sustituciones
   - PR_Sustituciones_ReporteDocentes: por docente, clases y horas que cubrió y que le cubrieron, y
     quién cubrió a quién, en un rango de fechas (hasta 400 días). Alcance: @Emp_Id NULL = todos; un
     número = solo lo de ese docente.
   - PR_Sustituciones_HorasPorDocente: el total por docente suplente (Emp_Id, Clases, Minutos, Horas) para
     que Nómina lo use. Solo cuentan las sustituciones 'asignada' (las canceladas no).
   Respuestas en JSON. Idempotente.
   ============================================================================= */
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE app.PR_Graduacion_AvanceAlumno
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    SELECT e.*, ex.Por AS EximidoPor, ex.Cuando AS EximidoFecha
    FROM app.FN_Graduacion_Evaluar(@Alu_Id, NULL, NULL, NULL, 0, NULL) e
    OUTER APPLY (SELECT TOP (1) app.FN_NombreUsuario(x.Exg_UsuarioRegistra) AS Por, x.Exg_FechaRegistra AS Cuando
                 FROM app.tbExencionesGraduacion x
                 WHERE e.Linea = 'requisito' AND e.Estado = 'exento'
                   AND x.Rqg_Id = e.Id AND x.Alu_Id = e.Alu_Id AND x.Exg_EsEliminado = 0
                 ORDER BY x.Exg_Id DESC) ex
    WHERE e.Linea <> 'alumno'
    ORDER BY e.RaizId, e.Nivel, e.Orden;
END
GO

/* ───────────── Sustituciones ───────────── */

CREATE OR ALTER PROCEDURE app.PR_Sustituciones_HorasPorDocente
    @Desde  date,
    @Hasta  date,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde OR DATEDIFF(DAY, @Desde, @Hasta) > 400
    BEGIN
        SELECT TOP (0) CAST(NULL AS int) AS Emp_Id FOR JSON PATH;
        RETURN;
    END
    SELECT s.Emp_IdSuplente AS Emp_Id, app.FN_Sustitucion_Nombre(s.Emp_IdSuplente) AS Docente,
           COUNT(*) AS Clases, SUM(s.Sus_Minutos) AS Minutos, CAST(SUM(s.Sus_Minutos) / 60.0 AS decimal(9,2)) AS Horas
    FROM app.tbSustituciones s
    WHERE s.Sus_EsEliminado = 0 AND s.Sus_Estado = 'asignada' AND s.Sus_Fecha BETWEEN @Desde AND @Hasta
      AND (@Emp_Id IS NULL OR s.Emp_IdSuplente = @Emp_Id)
    GROUP BY s.Emp_IdSuplente
    ORDER BY SUM(s.Sus_Minutos) DESC, app.FN_Sustitucion_Nombre(s.Emp_IdSuplente)
    FOR JSON PATH;
END
GO

-- { Desde, Hasta, Total: {Clases, Minutos, Horas}, Docentes: [...], Pares: [...] }
CREATE OR ALTER PROCEDURE app.PR_Sustituciones_ReporteDocentes
    @Desde  date,
    @Hasta  date,
    @Emp_Id int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Desde IS NULL OR @Hasta IS NULL OR @Hasta < @Desde OR DATEDIFF(DAY, @Desde, @Hasta) > 400
        THROW 50121, N'Elija un rango de fechas válido (hasta 400 días).', 1;

    DECLARE @S TABLE (Sus_Id int PRIMARY KEY, Fecha date, Ausente int, Suplente int, Minutos int);
    INSERT INTO @S
    SELECT s.Sus_Id, s.Sus_Fecha, s.Emp_IdAusente, s.Emp_IdSuplente, s.Sus_Minutos
    FROM app.tbSustituciones s
    WHERE s.Sus_EsEliminado = 0 AND s.Sus_Estado = 'asignada' AND s.Sus_Fecha BETWEEN @Desde AND @Hasta
      AND (@Emp_Id IS NULL OR s.Emp_IdSuplente = @Emp_Id OR s.Emp_IdAusente = @Emp_Id);

    SELECT CONVERT(char(10), @Desde, 23) AS Desde, CONVERT(char(10), @Hasta, 23) AS Hasta,
        JSON_QUERY((SELECT COUNT(*) AS Clases, ISNULL(SUM(Minutos), 0) AS Minutos,
                           CAST(ISNULL(SUM(Minutos), 0) / 60.0 AS decimal(9,2)) AS Horas
                    FROM @S FOR JSON PATH, WITHOUT_ARRAY_WRAPPER)) AS Total,
        (SELECT d.Emp_Id, app.FN_Sustitucion_Nombre(d.Emp_Id) AS Docente,
                ISNULL(c.Clases, 0) AS ClasesCubiertas, ISNULL(c.Minutos, 0) AS MinutosCubiertos,
                CAST(ISNULL(c.Minutos, 0) / 60.0 AS decimal(9,2)) AS HorasCubiertas,
                ISNULL(a.Clases, 0) AS ClasesCedidas, ISNULL(a.Minutos, 0) AS MinutosCedidos,
                CAST(ISNULL(a.Minutos, 0) / 60.0 AS decimal(9,2)) AS HorasCedidas
         FROM (SELECT Suplente AS Emp_Id FROM @S UNION SELECT Ausente FROM @S) d
         OUTER APPLY (SELECT COUNT(*) AS Clases, SUM(Minutos) AS Minutos FROM @S WHERE Suplente = d.Emp_Id) c
         OUTER APPLY (SELECT COUNT(*) AS Clases, SUM(Minutos) AS Minutos FROM @S WHERE Ausente = d.Emp_Id) a
         WHERE @Emp_Id IS NULL OR d.Emp_Id = @Emp_Id
         ORDER BY ISNULL(c.Minutos, 0) DESC, app.FN_Sustitucion_Nombre(d.Emp_Id)
         FOR JSON PATH) AS Docentes,
        (SELECT s.Suplente AS Emp_IdSuplente, app.FN_Sustitucion_Nombre(s.Suplente) AS Suplente,
                s.Ausente AS Emp_IdAusente, app.FN_Sustitucion_Nombre(s.Ausente) AS Ausente,
                COUNT(*) AS Clases, SUM(s.Minutos) AS Minutos, CAST(SUM(s.Minutos) / 60.0 AS decimal(9,2)) AS Horas
         FROM @S s
         GROUP BY s.Suplente, s.Ausente
         ORDER BY app.FN_Sustitucion_Nombre(s.Suplente), SUM(s.Minutos) DESC
         FOR JSON PATH) AS Pares
    FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;
END
GO

PRINT 'Script 121 completado.';
GO
