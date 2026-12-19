-- 109_Limpieza_Pantallas.sql
-- 1) "Directorio de Contacto" (fusión de Encargados + Directorio de Alumnos) no estaba registrada:
--    la pantalla exigía un permiso que ningún rol tenía. Se crea y se da a los roles que ya
--    veían alguna de las dos pantallas que reemplaza.
-- 2) Se quitan permisos de pantallas que ya no existen en el ADM:
--    Directorio de Alumnos, Rendimiento por sección (absorbida por KPIs Académicos),
--    Listado de notas y Listado de personas.
-- Idempotente.

SET NOCOUNT ON;

INSERT INTO seguridad.tbPantallas (Pan_Descripcion, Pan_Estado, Pan_EsEliminado, Pan_Grupo)
SELECT N'Directorio de Contacto', 1, 0, 'Alumnos'
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Directorio de Contacto');

INSERT INTO seguridad.tbRolesPantallas (Rol_Id, Pan_Id)
SELECT DISTINCT rp.Rol_Id, nueva.Pan_Id
FROM seguridad.tbRolesPantallas rp
JOIN seguridad.tbPantallas vieja ON vieja.Pan_Id = rp.Pan_Id
                                AND vieja.Pan_Descripcion IN (N'Directorio de Alumnos', N'Listado de encargados')
CROSS JOIN (SELECT Pan_Id FROM seguridad.tbPantallas WHERE Pan_Descripcion = N'Directorio de Contacto') nueva
WHERE NOT EXISTS (SELECT 1 FROM seguridad.tbRolesPantallas y WHERE y.Rol_Id = rp.Rol_Id AND y.Pan_Id = nueva.Pan_Id);
GO

DECLARE @Quitar TABLE (Nombre nvarchar(100));
INSERT INTO @Quitar VALUES (N'Directorio de Alumnos'), (N'Rendimiento por sección'),
                           (N'Listado de notas'), (N'Listado de personas');

DELETE rp
FROM seguridad.tbRolesPantallas rp
JOIN seguridad.tbPantallas p ON p.Pan_Id = rp.Pan_Id
JOIN @Quitar q ON q.Nombre = p.Pan_Descripcion;

DELETE p
FROM seguridad.tbPantallas p
JOIN @Quitar q ON q.Nombre = p.Pan_Descripcion;

PRINT 'Script 109 completado.';
GO
