import com.sun.net.httpserver.HttpServer;
import java.io.*;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.regex.*;

// Minimal JDK HTTP server (HTTP/1.1 keep-alive): POST /add {"a":1,"b":2} -> {"result":3}
public class RestServer {
    static final Pattern A = Pattern.compile("\"a\"\\s*:\\s*(-?\\d+)"), B = Pattern.compile("\"b\"\\s*:\\s*(-?\\d+)");
    static int add(int a, int b) { return a + b; }
    public static void main(String[] args) throws Exception {
        HttpServer s = HttpServer.create(new InetSocketAddress(Integer.parseInt(args[0])), 128);
        s.createContext("/add", ex -> {
            String body = new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
            Matcher ma = A.matcher(body), mb = B.matcher(body); ma.find(); mb.find();
            byte[] out = ("{\"result\":" + add(Integer.parseInt(ma.group(1)), Integer.parseInt(mb.group(1))) + "}").getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().set("Content-Type", "application/json");
            ex.sendResponseHeaders(200, out.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(out); }
        });
        s.start();
        System.out.println("java REST on " + args[0]);
    }
}
