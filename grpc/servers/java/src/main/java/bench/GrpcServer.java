package bench;

import bench.grpc.AddReply;
import bench.grpc.AddRequest;
import bench.grpc.CalcGrpc;
import io.grpc.Grpc;
import io.grpc.InsecureServerCredentials;
import io.grpc.Server;
import io.grpc.stub.StreamObserver;

// gRPC server (grpc-java, Netty), plaintext HTTP/2 (h2c): Calc.Add
public class GrpcServer {
    static class CalcImpl extends CalcGrpc.CalcImplBase {
        @Override
        public void add(AddRequest req, StreamObserver<AddReply> out) {
            out.onNext(AddReply.newBuilder().setResult(req.getA() + req.getB()).build());
            out.onCompleted();
        }
    }

    public static void main(String[] args) throws Exception {
        int port = Integer.parseInt(args[0]);
        Server s = Grpc.newServerBuilderForPort(port, InsecureServerCredentials.create()).addService(new CalcImpl()).build().start();
        System.out.println("java gRPC on " + port);
        s.awaitTermination();
    }
}
