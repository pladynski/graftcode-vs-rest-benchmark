<?php
// gRPC server (PHP on RoadRunner, spiral/roadrunner-grpc): Calc.Add. Started by `rr serve -c rr.yaml`.
require __DIR__ . '/vendor/autoload.php';

use Bench\Grpc\CalcInterface;
use Spiral\RoadRunner\GRPC\Server;
use Spiral\RoadRunner\Worker;

$server = new Server();
$server->registerService(CalcInterface::class, new App\CalcService());
$server->serve(Worker::create());
