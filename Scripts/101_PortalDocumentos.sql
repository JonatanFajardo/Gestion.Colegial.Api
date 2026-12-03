/* =============================================================================
   101 · Documentos en el portal de padres

   El encargado ve y descarga/imprime los documentos YA EMITIDOS de sus hijos
   (constancia de estudio, boletín, expediente; tabla app.tbDocumentosEmitidos, script 064).
   Copiado de Skuul (PortalDocumentsController): el padre solo entra si el alumno es hijo de su
   cuenta y el colegio tiene abierta el área «Documentos» del portal.

   Qué decide el colegio (app.tbConfiguracion, grupo 'Portal'):
     portal_documentos_visible = 1 / 0      -> abre o cierra el área completa (como el área de Skuul)
     portal_documentos_tipos   = ESTUDIO,BOLETIN,EXPEDIENTE -> qué tipos ve la familia
   Además nunca se muestran documentos de un año todavía en borrador o programado.

   Qué crea (solo lectura; no cambia ningún dato ni procedimiento existente):
   - Dos claves de configuración (si no existen).
   - app.PR_Portal_Documentos_List  (@Usu_Id, @Alu_Id)
   - app.PR_Portal_Documentos_Find  (@Usu_Id, @Doc_Id)  con el contenido congelado
   Sin pantallas ni permisos nuevos: se usa «Portal de padres».
   Idempotente.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF NOT EXISTS (SELECT 1 FROM app.tbConfiguracion WHERE Con_Clave = 'portal_documentos_visible')
    INSERT INTO app.tbConfiguracion (Con_Clave, Con_Valor, Con_Descripcion, Con_Grupo, Con_Tipo)
    VALUES ('portal_documentos_visible', '1', N'Portal de padres: 1 = la familia ve los documentos emitidos, 0 = oculto', 'Portal', 'texto');
IF NOT EXISTS (SELECT 1 FROM app.tbConfiguracion WHERE Con_Clave = 'portal_documentos_tipos')
    INSERT INTO app.tbConfiguracion (Con_Clave, Con_Valor, Con_Descripcion, Con_Grupo, Con_Tipo)
    VALUES ('portal_documentos_tipos', 'ESTUDIO,BOLETIN,EXPEDIENTE', N'Portal de padres: tipos de documento que ve la familia, separados por coma', 'Portal', 'texto');
GO

-- 1 si el documento puede mostrarse a la familia (área abierta, tipo permitido, año ya publicado).
CREATE OR ALTER FUNCTION app.FN_Portal_DocumentoVisible (@Doc_Tipo varchar(12), @Ani_Id int)
RETURNS bit
AS
BEGIN
    DECLARE @Visible nvarchar(500) = (SELECT TOP (1) Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = 'portal_documentos_visible');
    DECLARE @Tipos nvarchar(500) = ISNULL((SELECT TOP (1) Con_Valor FROM app.tbConfiguracion WHERE Con_Clave = 'portal_documentos_tipos'),
                                          'ESTUDIO,BOLETIN,EXPEDIENTE');
    IF ISNULL(LTRIM(RTRIM(@Visible)), '1') = '0' RETURN 0;
    IF NOT EXISTS (SELECT 1 FROM STRING_SPLIT(@Tipos, ',') WHERE LTRIM(RTRIM(value)) = @Doc_Tipo) RETURN 0;
    IF @Ani_Id IS NOT NULL AND EXISTS (SELECT 1 FROM app.tbAnioLectivo WHERE Ani_Id = @Ani_Id AND Ani_Estado IN (1, 2)) RETURN 0;
    RETURN 1;
END
GO

-- Lista de documentos de un hijo del encargado (más reciente primero).
CREATE OR ALTER PROCEDURE app.PR_Portal_Documentos_List
    @Usu_Id int,
    @Alu_Id int
AS
BEGIN
    SET NOCOUNT ON;
    IF @Usu_Id IS NULL OR @Alu_Id IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0 SET @Alu_Id = -1;
    SELECT d.Doc_Id, d.Doc_Tipo, d.Doc_Referencia, d.Doc_Revision, d.Alu_Id,
           app.FN_Portal_NombrePersona(al.Per_Id) AS Alu_Nombre, p.Per_Identidad AS Alu_Identidad,
           d.Ani_Id, an.Ani_Nombre, d.Pac_Id, pa.Pac_Descripcion, d.Doc_Promedio, d.Doc_Motivo, d.Doc_FechaEmision,
           app.FN_NombreUsuario(d.Doc_UsuarioEmite) AS Doc_EmitidoPor,
           CAST(CASE WHEN EXISTS (SELECT 1 FROM app.tbDocumentosEmitidos x
                                  WHERE x.Alu_Id = d.Alu_Id AND x.Doc_Tipo = d.Doc_Tipo
                                    AND ISNULL(x.Ani_Id, 0) = ISNULL(d.Ani_Id, 0)
                                    AND ISNULL(x.Pac_Id, 0) = ISNULL(d.Pac_Id, 0)
                                    AND x.Doc_Revision > d.Doc_Revision)
                     THEN 0 ELSE 1 END AS bit) AS Doc_EsUltima,
           CAST(NULL AS nvarchar(max)) AS Doc_Contenido
    FROM app.tbDocumentosEmitidos d
    JOIN app.tbAlumnos al          ON al.Alu_Id = d.Alu_Id
    JOIN app.tbPersonas p          ON p.Per_Id  = al.Per_Id
    LEFT JOIN app.tbAnioLectivo an ON an.Ani_Id = d.Ani_Id
    LEFT JOIN app.tbParciales pa   ON pa.Pac_Id = d.Pac_Id
    WHERE d.Alu_Id = @Alu_Id
      AND app.FN_Portal_DocumentoVisible(d.Doc_Tipo, d.Ani_Id) = 1
    ORDER BY d.Doc_FechaEmision DESC, d.Doc_Id DESC;
END
GO

-- Un documento con su contenido, solo si es de un hijo del encargado y se puede mostrar.
CREATE OR ALTER PROCEDURE app.PR_Portal_Documentos_Find
    @Usu_Id int,
    @Doc_Id int
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Alu_Id int, @Tipo varchar(12), @Ani int;
    SELECT @Alu_Id = Alu_Id, @Tipo = Doc_Tipo, @Ani = Ani_Id FROM app.tbDocumentosEmitidos WHERE Doc_Id = @Doc_Id;
    IF @Alu_Id IS NULL OR @Usu_Id IS NULL OR app.FN_Portal_PuedeVer(@Usu_Id, @Alu_Id) = 0
       OR app.FN_Portal_DocumentoVisible(@Tipo, @Ani) = 0
        SET @Doc_Id = -1;
    EXEC app.PR_tbDocumentosEmitidos_List @Doc_Id = @Doc_Id;
END
GO
