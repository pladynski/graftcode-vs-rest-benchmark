<?php
namespace BenchV;

// Same work as Bench\Calc::add(int $a, int $b), with the two ints passed as one array. Used by the .NET caller.
class Calc {
    public static function add(array $ab): int { return $ab[0] + $ab[1]; }
}
