namespace Gestion.Colegial.Entities.DTOs
{
    /// <summary>Crear o cambiar un elemento fijo del horario (Hel_Id vacío = nuevo). Usuario lo pone el servidor.</summary>
    public class HorarioElementoGuardarDTO
    {
        public int? Hel_Id { get; set; }
        public int Ani_Id { get; set; }
        public string? Hel_Nombre { get; set; }
        public string? Hel_Tipo { get; set; }
        /// <summary>Días de la semana como en app.tbDias: "1,2,3,4,5" (1 = lunes).</summary>
        public string? Hel_Dias { get; set; }
        /// <summary>HH:mm en 24 horas.</summary>
        public string? Hel_HoraInicio { get; set; }
        public string? Hel_HoraFin { get; set; }
        /// <summary>colegio | nivel | seccion</summary>
        public string? Hel_Alcance { get; set; }
        public int? Niv_Id { get; set; }
        public int? Sea_Id { get; set; }
        public int? Mda_Id { get; set; }
        public string? Hel_Color { get; set; }
        public string? Hel_Icono { get; set; }
        public bool Hel_Activo { get; set; } = true;
        public int? Usuario { get; set; }
        /// <summary>true = guardar aunque queden clases encima (quien edita ya vio la lista).</summary>
        public bool ConfirmarClases { get; set; }
    }

    /// <summary>Quitar (borrado lógico) un elemento fijo.</summary>
    public class HorarioElementoEliminarDTO
    {
        public int Hel_Id { get; set; }
        public int? Usuario { get; set; }
    }
}
