package org.proyectobd1.modelo;

import java.util.List;
import java.util.ArrayList;
import java.util.Collections;

public record ResultadoSql(
        String titulo,
        List<String> columnas,
        List<List<Object>> filas,
        int filasAfectadas) {
    public ResultadoSql {
        columnas = List.copyOf(columnas);
        filas = filas.stream()
                .map(fila -> Collections.unmodifiableList(new ArrayList<>(fila)))
                .toList();
    }

    public boolean tieneFilas() {
        return !columnas.isEmpty();
    }
}
