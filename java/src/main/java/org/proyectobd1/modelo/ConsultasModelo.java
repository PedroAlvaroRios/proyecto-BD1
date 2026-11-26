package org.proyectobd1.modelo;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.Properties;
import java.util.regex.Pattern;

public final class ConsultasModelo implements AutoCloseable {
    private static final Pattern COMMENT_LINE = Pattern.compile("(?m)^\\s*--.*$");
    private final Connection connection;

    private ConsultasModelo(Connection connection) {
        this.connection = connection;
    }

    public static ConsultasModelo conectar(
            String host, String puerto, String baseDatos, String usuario, char[] clave)
            throws SQLException {
        Properties propiedades = new Properties();
        propiedades.setProperty("user", usuario);
        propiedades.setProperty("password", new String(clave));
        Connection conexion = DriverManager.getConnection(
                "jdbc:mysql://" + host + ":" + puerto + "/" + baseDatos + "?serverTimezone=UTC",
                propiedades);
        return new ConsultasModelo(conexion);
    }

    public static List<ConsultaSql> cargarConsultas(Path archivo) throws IOException {
        List<ConsultaSql> consultas = new ArrayList<>();
        String titulo = null;
        StringBuilder contenido = new StringBuilder();

        for (String linea : Files.readAllLines(archivo, StandardCharsets.UTF_8)) {
            if (linea.startsWith("-- @tab:")) {
                agregarConsulta(consultas, titulo, contenido.toString());
                titulo = linea.substring("-- @tab:".length()).trim();
                contenido.setLength(0);
            } else if (titulo != null) {
                contenido.append(linea).append(System.lineSeparator());
            }
        }
        agregarConsulta(consultas, titulo, contenido.toString());
        if (consultas.isEmpty()) {
            throw new IOException("consultas.sql no contiene secciones -- @tab:.");
        }
        return List.copyOf(consultas);
    }

    public static Path buscarArchivoConsultas() throws IOException {
        String rutaConfigurada = System.getenv("DB_QUERIES_FILE");
        if (rutaConfigurada != null && !rutaConfigurada.isBlank()) {
            Path archivo = Path.of(rutaConfigurada);
            if (Files.isRegularFile(archivo)) {
                return archivo;
            }
            throw new IOException("No existe el archivo indicado en DB_QUERIES_FILE.");
        }

        Path directorio = Path.of(System.getProperty("user.dir")).toAbsolutePath();
        while (directorio != null) {
            Path candidato = directorio.resolve("consultas.sql");
            if (Files.isRegularFile(candidato)) {
                return candidato;
            }
            directorio = directorio.getParent();
        }
        throw new IOException(
                "No se encontró consultas.sql. Inicia el programa desde la carpeta del proyecto.");
    }

    public List<ResultadoSql> ejecutar(ConsultaSql consulta) throws SQLException {
        List<ResultadoSql> resultados = new ArrayList<>();
        boolean iniciaTransaccion = consulta.sentencias().stream().anyMatch(sentencia ->
                sentencia.stripLeading().regionMatches(true, 0, "START TRANSACTION", 0, 17));

        try {
            int numero = 0;
            for (String sql : consulta.sentencias()) {
                if (sql.isBlank() || sql.stripLeading().regionMatches(true, 0, "USE ", 0, 4)) {
                    continue;
                }
                try (Statement sentencia = connection.createStatement()) {
                    if (sentencia.execute(sql)) {
                        try (ResultSet resultado = sentencia.getResultSet()) {
                            resultados.add(leerResultado("Resultado " + (++numero), resultado));
                        }
                    } else {
                        int afectadas = sentencia.getUpdateCount();
                        if (afectadas >= 0) {
                            resultados.add(new ResultadoSql(
                                    "Ejecución " + (++numero),
                                    List.of(),
                                    List.of(),
                                    afectadas));
                        }
                    }
                }
            }
            return List.copyOf(resultados);
        } catch (SQLException excepcion) {
            if (iniciaTransaccion) {
                try (Statement rollback = connection.createStatement()) {
                    rollback.execute("ROLLBACK");
                } catch (SQLException errorRollback) {
                    excepcion.addSuppressed(errorRollback);
                }
            }
            throw excepcion;
        }
    }

    @Override
    public void close() throws SQLException {
        connection.close();
    }

    private static ResultadoSql leerResultado(String titulo, ResultSet resultado)
            throws SQLException {
        ResultSetMetaData metadatos = resultado.getMetaData();
        int numeroColumnas = metadatos.getColumnCount();
        List<String> columnas = new ArrayList<>(numeroColumnas);
        for (int columna = 1; columna <= numeroColumnas; columna++) {
            columnas.add(metadatos.getColumnLabel(columna));
        }

        List<List<Object>> filas = new ArrayList<>();
        while (resultado.next()) {
            List<Object> fila = new ArrayList<>(numeroColumnas);
            for (int columna = 1; columna <= numeroColumnas; columna++) {
                fila.add(resultado.getObject(columna));
            }
            filas.add(fila);
        }
        return new ResultadoSql(titulo, columnas, filas, -1);
    }

    private static void agregarConsulta(
            List<ConsultaSql> consultas, String titulo, String sql) {
        if (titulo == null) {
            return;
        }
        List<String> sentencias = separarSentencias(sql);
        if (!sentencias.isEmpty()) {
            consultas.add(new ConsultaSql(titulo, sql.strip(), sentencias));
        }
    }

    private static List<String> separarSentencias(String sql) {
        List<String> sentencias = new ArrayList<>();
        StringBuilder actual = new StringBuilder();
        boolean comillaSimple = false;
        boolean comillaDoble = false;
        boolean acentoInvertido = false;

        for (int indice = 0; indice < sql.length(); indice++) {
            char caracter = sql.charAt(indice);
            boolean escapado = indice > 0 && sql.charAt(indice - 1) == '\\';
            if (caracter == '\'' && !comillaDoble && !acentoInvertido && !escapado) {
                comillaSimple = !comillaSimple;
            } else if (caracter == '"' && !comillaSimple && !acentoInvertido && !escapado) {
                comillaDoble = !comillaDoble;
            } else if (caracter == '`' && !comillaSimple && !comillaDoble) {
                acentoInvertido = !acentoInvertido;
            }

            if (caracter == ';' && !comillaSimple && !comillaDoble && !acentoInvertido) {
                agregarSentencia(sentencias, actual.toString());
                actual.setLength(0);
            } else {
                actual.append(caracter);
            }
        }
        agregarSentencia(sentencias, actual.toString());
        return List.copyOf(sentencias);
    }

    private static void agregarSentencia(List<String> sentencias, String sql) {
        String limpia = COMMENT_LINE.matcher(sql).replaceAll("").trim();
        if (!limpia.isEmpty()) {
            sentencias.add(limpia);
        }
    }
}
