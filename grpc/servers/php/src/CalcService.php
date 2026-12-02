<?php
namespace App;

use Bench\Grpc\AddReply;
use Bench\Grpc\AddRequest;
use Bench\Grpc\CalcInterface;
use Spiral\RoadRunner\GRPC\ContextInterface;

class CalcService implements CalcInterface
{
    public function Add(ContextInterface $ctx, AddRequest $in): AddReply
    {
        return new AddReply(['result' => $in->getA() + $in->getB()]);
    }
}
