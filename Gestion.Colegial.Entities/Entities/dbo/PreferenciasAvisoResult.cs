namespace Gestion.Colegial.Entities.Entities
{
    public class PreferenciaAvisoResult
    {
        public string Tav_Codigo { get; set; }
        public string Tav_Nombre { get; set; }
        public string Tav_Descripcion { get; set; }
        public bool Pre_EnApp { get; set; }
        public bool Pre_Correo { get; set; }
    }

    public class PreferenciaAvisoResumenResult
    {
        public string Audiencia { get; set; }
        public string Tav_Codigo { get; set; }
        public string Tav_Nombre { get; set; }
        public int Total { get; set; }
        public int Silenciaron { get; set; }
    }

    public class PreferenciaAvisoGuardadoResult
    {
        public int Ok { get; set; }
    }
}
