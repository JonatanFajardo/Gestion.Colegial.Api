/* =============================================================================
   115 · Permisos de los reportes académicos   (requiere 113 y 114)

   Pantallas nuevas (las demás pestañas reutilizan el permiso de la pantalla donde viven):
     "Cumplimiento del pase de lista"  admin y director: pestaña «Docentes sin lista» del Reporte de asistencia.
     "Emitir boletines en lote"        admin, director y secretaría: emitir los boletines de toda una sección
                                       (Constancias y expediente › Emitir en lote). Cada boletín queda
                                       registrado como documento emitido, igual que uno por uno.
   Se puede ejecutar varias veces.
   ============================================================================= */
USE [DB_GestionColegial]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

DECLARE @Pantallas TABLE (Nombre nvarchar(100), Grupo varchar(50), Roles nvarchar(200));
INSERT INTO @Pantallas VALUES
    (N'Cumplimiento del pase de lista', 'Academico', N'|1|1002|'),
    (N'Emitir boletines en lote',       'Academico', N'|1|1002|1003|');

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT x.Nombre, 1, 0, x.Grupo
FROM @Pantallas x
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas p WHERE p.Pan_Descripcion = x.Nombre);

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT r.Rol_Id, p.Pan_Id
FROM seguridad.tbPantallas p
JOIN @Pantallas x ON x.Nombre = p.Pan_Descripcion
JOIN seguridad.tbRoles r ON r.Rol_EsEliminado = 0
                        AND x.Roles LIKE N'%|' + CONVERT(nvarchar(10), r.Rol_Id) + N'|%'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas y WHERE y.Rol_Id = r.Rol_Id AND y.Pan_Id = p.Pan_Id);
GO
