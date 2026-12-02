# gRPC server (Ruby, grpc gem), plaintext HTTP/2 (h2c): Calc.Add
$LOAD_PATH.unshift(__dir__)
require "grpc"
require "bench_services_pb"

class CalcImpl < Bench::Calc::Service
  def add(req, _call)
    Bench::AddReply.new(result: req.a + req.b)
  end
end

port = ARGV[0]
s = GRPC::RpcServer.new(pool_size: 4)
s.add_http2_port("127.0.0.1:#{port}", :this_port_is_insecure)
s.handle(CalcImpl)
puts "ruby gRPC on #{port}"
$stdout.flush
s.run_till_terminated_or_interrupted([1, "int", "SIGTERM"])
