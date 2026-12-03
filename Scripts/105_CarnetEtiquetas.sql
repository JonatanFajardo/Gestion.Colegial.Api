SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
/* =============================================================================
   105 · Carnets y etiquetas para imprimir  (espejo de RosarioSIS "Student Labels" y Skuul "print profile")

   - Solo imprime: no guarda nada nuevo. Un procedimiento devuelve, por alumno, lo que necesitan
     el carnet, las etiquetas y la ficha imprimible: datos del alumno, su grado y sección en el
     año lectivo (matrícula del año), el encargado principal y el contacto de emergencia.
   - Sin @Ids: los alumnos matriculados (activos) en el año. Con @Ids (lista separada por comas):
     esos alumnos, estén o no matriculados (si no, se usa la ubicación que el alumno tiene).
   - Sin @Ani_Id usa el año activo (app.tbConfiguracion, clave anio_lectivo_activo_id).
   - Pantalla "Carnets y etiquetas": admin, director y secretaria.
   ============================================================================= */
CREATE OR ALTER PROCEDURE app.PR_Carnets_Alumnos
    @Ani_Id int            = NULL,
    @Ids    nvarchar(max)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @Ani_Id IS NULL
        SELECT @Ani_Id = TRY_CAST(Con_Valor AS int) FROM app.tbConfiguracion WHERE Con_Clave = N'anio_lectivo_activo_id';
    DECLARE @lista nvarchar(max) = NULLIF(LTRIM(RTRIM(@Ids)), N'');

    SELECT a.Alu_Id,
           CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N''),
                           NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS Alumno,
           CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(p.Per_SegundoNombre)), N'')) AS Nombres,
           CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(p.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(p.Per_ApellidoMaterno)), N'')) AS Apellidos,
           p.Per_Identidad AS Identidad, p.Per_Imagen AS Foto, p.Per_Sexo AS Sexo,
           p.Per_FechaNacimiento AS FechaNacimiento, p.Per_Direccion AS Direccion, p.Per_Telefono AS Telefono,
           COALESCE(sa.Niv_Id, a.Niv_Id) AS Niv_Id, n.Niv_Descripcion AS Nivel,
           COALESCE(sa.Cun_Id, a.Cun_Id) AS Cun_Id, cn.Cun_Descripcion AS Grado,
           COALESCE(sa.Sec_Id, a.Sec_Id) AS Sec_Id, s.Sec_Descripcion AS Seccion,
           NULLIF(LTRIM(RTRIM(REPLACE(REPLACE(c.Cur_Nombre, CHAR(13), N''), CHAR(10), N''))), N'') AS Curso,
           md.Mda_Descripcion AS Modalidad,
           est.Est_Descripcion AS Estado,
           CAST(CASE WHEN m.Mta_Id IS NULL THEN 0 ELSE 1 END AS bit) AS Matriculado,
           an.Ani_Id, an.Ani_Anio AS Anio, an.Ani_FechaFin AS AnioFin,
           enc.Nombre AS Encargado, enc.Parentesco AS EncargadoParentesco, enc.Telefono AS EncargadoTelefono,
           enc.Direccion AS EncargadoDireccion,
           f.Fsa_ContactoEmergenciaNombre AS ContactoNombre,
           f.Fsa_ContactoEmergenciaParentesco AS ContactoParentesco,
           f.Fsa_ContactoEmergenciaTelefono AS ContactoTelefono
    FROM app.tbAlumnos a
    JOIN app.tbPersonas p ON p.Per_Id = a.Per_Id
    LEFT JOIN app.tbAnioLectivo an ON an.Ani_Id = @Ani_Id
    LEFT JOIN app.tbMatriculaAnio m ON m.Alu_Id = a.Alu_Id AND m.Ani_Id = @Ani_Id
                                   AND ISNULL(m.Mta_EsEliminado, 0) = 0 AND m.Mta_Estado = 1
    LEFT JOIN app.tbSeccionesAnio sa ON sa.Sea_Id = m.Sea_Id
    LEFT JOIN app.tbNivelesEducativos n  ON n.Niv_Id  = COALESCE(sa.Niv_Id, a.Niv_Id)
    LEFT JOIN app.tbCursosNiveles     cn ON cn.Cun_Id = COALESCE(sa.Cun_Id, a.Cun_Id)
    LEFT JOIN app.tbSecciones         s  ON s.Sec_Id  = COALESCE(sa.Sec_Id, a.Sec_Id)
    LEFT JOIN app.tbCursos            c  ON c.Cur_Id  = a.Cur_Id
    LEFT JOIN app.tbModalidades       md ON md.Mda_Id = COALESCE(sa.Mda_Id, a.Mda_Id)
    LEFT JOIN app.tbEstados           est ON est.Est_Id = a.Est_Id
    LEFT JOIN app.tbFichasSalud       f  ON f.Alu_Id = a.Alu_Id
    OUTER APPLY (SELECT TOP 1
                        CONCAT_WS(N' ', NULLIF(LTRIM(RTRIM(pe.Per_PrimerNombre)), N''), NULLIF(LTRIM(RTRIM(pe.Per_SegundoNombre)), N''),
                                        NULLIF(LTRIM(RTRIM(pe.Per_ApellidoPaterno)), N''), NULLIF(LTRIM(RTRIM(pe.Per_ApellidoMaterno)), N'')) AS Nombre,
                        par.Par_Descripcion AS Parentesco,
                        NULLIF(LTRIM(RTRIM(pe.Per_Telefono)), '') AS Telefono,
                        NULLIF(LTRIM(RTRIM(pe.Per_Direccion)), '') AS Direccion
                 FROM app.tbEncargados_tbAlumnos ea
                 JOIN app.tbEncargados e  ON e.Enc_Id = ea.Enc_Id
                 JOIN app.tbPersonas   pe ON pe.Per_Id = e.Per_Id
                 LEFT JOIN app.tbParentescos par ON par.Par_Id = ea.Par_Id
                 WHERE ea.Alu_Id = a.Alu_Id AND ISNULL(pe.Per_EsEliminado, 0) = 0
                 ORDER BY ea.Enc_Id) enc
    WHERE ISNULL(p.Per_EsEliminado, 0) = 0
      AND ( (@lista IS NOT NULL AND a.Alu_Id IN (SELECT TRY_CAST(value AS int) FROM STRING_SPLIT(@lista, N',')))
         OR (@lista IS NULL AND m.Mta_Id IS NOT NULL AND ISNULL(a.Est_Id, 1) = 1) )
    ORDER BY COALESCE(sa.Niv_Id, a.Niv_Id), COALESCE(sa.Cun_Id, a.Cun_Id), s.Sec_Descripcion,
             p.Per_ApellidoPaterno, p.Per_ApellidoMaterno, p.Per_PrimerNombre;
END
GO

/* ---------------------------------------------------------------- Pantalla y permisos */
--   Carnets y etiquetas = imprimir carnets, etiquetas y etiquetas de correspondencia (admin, director, secretaria)
--   La ficha imprimible del alumno no necesita pantalla nueva: sale del detalle del alumno ("Listado de alumnos").
DECLARE @Pantallas TABLE (Nombre nvarchar(100), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Carnets y etiquetas', N'|admin|director|secretaria|');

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
