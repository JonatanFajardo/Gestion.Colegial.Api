namespace Gestion.Colegial.Entities.Entities
{
    public class UDP_tbUsuarios_ListResult
    {
        public int Usu_Id { get; set; }
        public string Usu_Name { get; set; }
        public string Rol_Descripcion { get; set; }
        public int Rol_Id { get; set; }
        public int Emp_Id { get; set; }
        public bool Usu_EsActivo { get; set; }
        public bool Usu_Bloqueado { get; set; }
        public DateTime? Usu_UltimoAcceso { get; set; }
        public string? Emp_Nombre { get; set; }
        public string? Emp_Correo { get; set; }
    }
}
