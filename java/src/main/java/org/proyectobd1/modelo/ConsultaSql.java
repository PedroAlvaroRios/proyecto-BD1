package org.proyectobd1.modelo;

import java.util.List;

public record ConsultaSql(String titulo, String sql, List<String> sentencias) {
    public ConsultaSql {
        sentencias = List.copyOf(sentencias);
    }
}
