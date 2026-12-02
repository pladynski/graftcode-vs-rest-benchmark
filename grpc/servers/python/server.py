# gRPC server (Python, grpcio), plaintext HTTP/2 (h2c): Calc.Add
import sys
from concurrent import futures
import grpc
import bench_pb2, bench_pb2_grpc

class Calc(bench_pb2_grpc.CalcServicer):
    def Add(self, request, context):
        return bench_pb2.AddReply(result=request.a + request.b)

server = grpc.server(futures.ThreadPoolExecutor(max_workers=4))
bench_pb2_grpc.add_CalcServicer_to_server(Calc(), server)
server.add_insecure_port(f"127.0.0.1:{sys.argv[1]}")
server.start()
print(f"python gRPC on {sys.argv[1]}", flush=True)
server.wait_for_termination()
