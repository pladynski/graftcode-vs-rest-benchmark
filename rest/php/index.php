<?php
// POST /add {"a":1,"b":2} -> {"result":3}  (served by php-fpm behind nginx)
$req = json_decode(file_get_contents('php://input'), true);
header('Content-Type: application/json');
echo json_encode(['result' => $req['a'] + $req['b']]);
