namespace Gestion.Colegial.Entities.Entities
{
    // Resultados de los procedimientos del script 110 (correo y adjuntos) y 111 (cuentas y accesos).

    /// <summary>Id recién creado (el procedimiento llena solo el que le toca).</summary>
    public class IdNuevoResult
    {
        public int Cor_Id { get; set; }
        public int Adj_Id { get; set; }
        public int Ses_Id { get; set; }
        public int Tok_Id { get; set; }
    }

    public class CorreoSalidaResult
    {
        public int Cor_Id { get; set; }
        public string Cor_Para { get; set; } = "";
        public string Cor_Asunto { get; set; } = "";
        public string? Cor_Cuerpo { get; set; }
        public string Cor_Estado { get; set; } = "";
        public string? Cor_Error { get; set; }
        public string? Cor_Origen { get; set; }
        public bool Cor_Sensible { get; set; }
        public int Cor_Intentos { get; set; }
        public DateTime Cor_Fecha { get; set; }
        public DateTime? Cor_FechaEnvio { get; set; }
        public string? Usu_Origen { get; set; }
    }

    public class AdjuntoResult
    {
        public int Adj_Id { get; set; }
        public string Adj_Entidad { get; set; } = "";
        public int Adj_EntidadId { get; set; }
        public string Adj_Nombre { get; set; } = "";
        public string? Adj_Ruta { get; set; }
        public string Adj_Tipo { get; set; } = "";
        public int Adj_Tamano { get; set; }
        public int Usu_Id { get; set; }
        public string? Usu_Nombre { get; set; }
        public DateTime Adj_Fecha { get; set; }
    }

    /// <summary>Cuenta a la que se le puede mandar un enlace (recuperar o restablecer).</summary>
    public class CuentaEnlaceResult
    {
        public int Usu_Id { get; set; }
        public string Usu_Name { get; set; } = "";
        public string? Nombre { get; set; }
        public string? Correo { get; set; }
        public int Recientes { get; set; }
    }

    public class EmpleadoInvitarResult
    {
        public int Emp_Id { get; set; }
        public string? Nombre { get; set; }
        public string? Correo { get; set; }
        public int Cuentas { get; set; }
    }

    public class TokenCuentaResult
    {
        public int Tok_Id { get; set; }
        public string Tok_Tipo { get; set; } = "";
        public int? Usu_Id { get; set; }
        public int? Emp_Id { get; set; }
        public int? Rol_Id { get; set; }
        public int Vigente { get; set; }
        public string? Usu_Name { get; set; }
        public int CuentaHabilitada { get; set; }
    }

    public class AccesoResult
    {
        public int Acc_Id { get; set; }
        public string Acc_Usuario { get; set; } = "";
        public int? Usu_Id { get; set; }
        public string? Acc_Ip { get; set; }
        public DateTime Acc_Fecha { get; set; }
        public string Acc_Resultado { get; set; } = "";
        public string? Acc_Motivo { get; set; }
        public string? Acc_Agente { get; set; }
    }

    public class BitacoraBusquedaResult
    {
        public int Bit_Id { get; set; }
        public string Bit_Accion { get; set; } = "";
        public string? Bit_Tabla { get; set; }
        public int? Bit_RegistroId { get; set; }
        public string? Bit_Descripcion { get; set; }
        public string? Bit_Ip { get; set; }
        public DateTime Bit_Fecha { get; set; }
        public int Usu_Id { get; set; }
        public string? Usu_Name { get; set; }
    }

    public class BitacoraAccionResult
    {
        public string Bit_Accion { get; set; } = "";
        public int Total { get; set; }
    }

    public class UsuarioIdResult
    {
        public int Usu_Id { get; set; }
    }

    public class PerIdResult
    {
        public int? Per_Id { get; set; }
        public int Filas { get; set; }
    }
}
